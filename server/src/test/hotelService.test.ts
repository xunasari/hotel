import assert from 'node:assert/strict';
import test from 'node:test';
import { QueryResult, QueryResultRow } from 'pg';
import { buildPoolConfigFromEnv, DbClientLike, PoolLike } from '../db';
import { Broadcaster, HotelService } from '../services/hotelService';
import { ConflictError } from '../types';

class MockClient implements DbClientLike {
  public queries: Array<{ text: string; params?: unknown[] }> = [];
  private roomRow: Record<string, unknown>;
  public reservationRows: Array<Record<string, unknown>> = [];
  public folioRows: Array<Record<string, unknown>> = [];

  constructor(initialRoom: Record<string, unknown>) {
    this.roomRow = { ...initialRoom };
  }

  async query<R extends QueryResultRow = QueryResultRow>(
    text: string,
    params?: unknown[]
  ): Promise<QueryResult<R>> {
    this.queries.push({ text, params });
    const upper = text.trim().toUpperCase();

    if (upper === 'BEGIN' || upper === 'COMMIT' || upper === 'ROLLBACK') {
      return { rows: [], rowCount: 0 } as unknown as QueryResult<R>;
    }

    if (upper.includes('FROM ROOMS WHERE ROOM_NUMBER')) {
      return { rows: [{ ...this.roomRow }], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.includes('FROM RESERVATIONS')) {
      const roomNum = params ? String(params[0]) : '';
      const matches = this.reservationRows.filter(
        (r) => r.room_number === roomNum && r.status === 'confirmed'
      );
      return { rows: matches.map((r) => ({ ...r })), rowCount: matches.length } as unknown as QueryResult<R>;
    }

    if (upper.includes('FROM FOLIOS WHERE ROOM_NUMBER')) {
      const roomNum = params ? String(params[0]) : '';
      const matches = this.folioRows.filter(
        (f) => f.room_number === roomNum && f.is_settled === false
      );
      return { rows: matches.map((f) => ({ ...f })), rowCount: matches.length } as unknown as QueryResult<R>;
    }

    if (upper.includes('FROM GLOBAL_CAMPAIGNS')) {
      return { rows: [], rowCount: 0 } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('INSERT INTO GUESTS')) {
      return {
        rows: [{ guest_id: '00000000-0000-0000-0000-000000000001' }],
        rowCount: 1,
      } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('INSERT INTO RESERVATIONS')) {
      this.reservationRows.push({
        reservation_id: `res_${this.reservationRows.length + 1}`,
        room_number: params?.[0],
        guest_name: params?.[1],
        phone: params?.[2],
        eta: params?.[3],
        deposit_amount: params?.[4] ?? 0,
        special_requests: params?.[5] ?? null,
        status: 'confirmed',
      });
      return { rows: [], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('UPDATE RESERVATIONS')) {
      const roomNum = params ? String(params[0]) : '';
      for (const r of this.reservationRows) {
        if (r.room_number === roomNum && r.status === 'confirmed') {
          r.status = upper.includes("'CHECKED_IN'") ? 'checked_in' : 'cancelled';
        }
      }
      return { rows: [], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('INSERT INTO FOLIOS')) {
      const row = {
        folio_id: `folio_uuid_${this.folioRows.length + 1}`,
        client_id: params?.[0],
        room_number: params?.[1],
        guest_id: params?.[2],
        guest_external_id: params?.[3],
        guest_name: params?.[4],
        guest_phone: params?.[5],
        check_in_date: params?.[6],
        expected_checkout_date: null,
        actual_checkout_date: null,
        nightly_rate: params?.[7],
        season: params?.[8],
        total_stay_charge: params?.[9],
        total_services_charge: 0,
        discount_amount: 0,
        discount_percentage: 0,
        extra_charge_percentage: 0,
        extra_charge_reason: null,
        campaign_discount_amount: params?.[10] ?? 0,
        campaign_surcharge_amount: params?.[11] ?? 0,
        applied_campaign_title: params?.[12] ?? null,
        tax_rate: 0.05,
        service_charge_rate: 0.05,
        tax_amount: params?.[13] ?? 0,
        service_charge_amount: params?.[14] ?? 0,
        paid_amount: params?.[15] ?? 0,
        payment_method: params?.[16] ?? null,
        invoice_number: params?.[17],
        transactions_json: params?.[18] ? JSON.parse(String(params[18])) : [],
        is_settled: false,
        paid_status: params?.[19] ?? 'unpaid',
        created_at: new Date().toISOString(),
        closed_at: null,
      };
      this.folioRows.push(row);
      return { rows: [row], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('UPDATE FOLIOS')) {
      if (this.folioRows.length > 0 && upper.includes('SET IS_SETTLED = TRUE')) {
        const f = this.folioRows[0];
        f.is_settled = true;
        f.paid_status = 'paid';
        f.paid_amount = params?.[0];
        f.payment_method = params?.[1];
        f.actual_checkout_date = params?.[2];
        f.closed_at = params?.[2];
        f.transactions_json = params?.[7] ? JSON.parse(String(params[7])) : f.transactions_json;
      }
      return { rows: [], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('UPDATE ROOMS')) {
      if (upper.includes("SET STATUS = 'OCCUPIED'")) {
        this.roomRow.status = 'occupied';
        this.roomRow.guest_json = params ? JSON.parse(String(params[0])) : null;
      } else if (upper.includes("SET STATUS = 'RESERVED'")) {
        this.roomRow.status = 'reserved';
        this.roomRow.guest_json = params ? JSON.parse(String(params[0])) : null;
      } else if (upper.includes("SET STATUS = 'CLEANING'")) {
        this.roomRow.status = 'cleaning';
        this.roomRow.guest_json = null;
      }
      return { rows: [{ ...this.roomRow }], rowCount: 1 } as unknown as QueryResult<R>;
    }

    return { rows: [], rowCount: 1 } as unknown as QueryResult<R>;
  }

  release(): void {}
}

class MockPool implements PoolLike {
  public client: MockClient;

  constructor(initialRoom: Record<string, unknown>) {
    this.client = new MockClient(initialRoom);
  }

  async connect(): Promise<DbClientLike> {
    return this.client;
  }

  async query<R extends QueryResultRow = QueryResultRow>(
    text: string,
    params?: unknown[]
  ): Promise<QueryResult<R>> {
    return this.client.query(text, params);
  }

  async end(): Promise<void> {}
}

test('checkInRoom uses BEGIN/COMMIT + FOR UPDATE and prevents double-booking occupied rooms', async () => {
  const pool = new MockPool({
    client_id: 'room_101',
    room_number: '101',
    floor: 1,
    bed_count: 1,
    room_type: 'single',
    nightly_rate: 85,
    status: 'available',
    guest_json: null,
    orders_json: [],
  });

  const events: Array<{ type: string; entityId?: string }> = [];
  const broadcaster: Broadcaster = {
    broadcast(type, _payload, options) {
      events.push({ type, entityId: options?.entityId });
    },
  };

  const service = new HotelService(pool, broadcaster);

  // First desktop checks in successfully
  const firstResult = await service.checkInRoom(
    '101',
    {
      name: 'Hussain Al-Musawi',
      phone: '+964 780 555 1234',
      checkInDate: new Date().toISOString(),
      adultCount: 2,
    },
    'arbaeenPeak',
    'desktop-1'
  );

  assert.equal(firstResult.room.status, 'occupied');
  assert.equal(firstResult.folio.roomNumber, '101');
  assert.equal(firstResult.folio.season, 'arbaeenPeak');
  assert.ok(pool.client.queries.some((q) => q.text.includes('FOR UPDATE')));
  assert.ok(pool.client.queries.some((q) => q.text.trim() === 'BEGIN'));
  assert.ok(pool.client.queries.some((q) => q.text.trim() === 'COMMIT'));
  assert.deepEqual(
    events.map((e) => e.type),
    ['room_updated', 'folio_updated']
  );

  // Second desktop tries to check into the same room concurrently -> rejected with 409 ConflictError + ROLLBACK
  await assert.rejects(
    () =>
      service.checkInRoom(
        '101',
        {
          name: 'Second Terminal Guest',
          checkInDate: new Date().toISOString(),
          adultCount: 1,
        },
        'standard',
        'desktop-2'
      ),
    (err: unknown) => err instanceof ConflictError && err.statusCode === 409
  );
  assert.ok(pool.client.queries.some((q) => q.text.trim() === 'ROLLBACK'));
});

test('deleteRoom rejects occupied rooms with ConflictError inside transaction', async () => {
  const pool = new MockPool({
    client_id: 'room_104',
    room_number: '104',
    floor: 1,
    bed_count: 2,
    room_type: 'double_room',
    nightly_rate: 110,
    status: 'occupied',
  });

  const service = new HotelService(pool);

  await assert.rejects(
    () => service.deleteRoom('104'),
    (err: unknown) => err instanceof ConflictError && err.statusCode === 409
  );
  assert.ok(pool.client.queries.some((q) => q.text.trim() === 'ROLLBACK'));
});

test('checkInRoom records initialDeposit and sets partially_paid / paid status', async () => {
  const pool = new MockPool({
    client_id: 'room_201',
    room_number: '201',
    floor: 2,
    bed_count: 1,
    room_type: 'single',
    nightly_rate: 85,
    status: 'available',
    guest_json: null,
    orders_json: [],
  });
  const service = new HotelService(pool);

  const res = await service.checkInRoom(
    '201',
    {
      name: 'Ali Al-Sadiq',
      checkInDate: new Date().toISOString(),
      adultCount: 1,
    },
    'standard',
    'desktop-1',
    { initialDeposit: 85, paymentMethod: 'POS / Visa / Mastercard' }
  );

  assert.equal(res.folio.paidAmount, 85);
  assert.equal(res.folio.isSettled, false);
  assert.equal(res.folio.transactions.length, 1);
  assert.equal(res.folio.transactions[0].category, 'payment');
  assert.equal(res.folio.transactions[0].amount, 85);
  assert.equal(pool.client.folioRows[0].paid_status, 'partially_paid');
  assert.equal(pool.client.folioRows[0].paid_amount, 85);

  // Also test full upfront payment marks paid_status = 'paid' while keeping folio open during stay
  const poolFull = new MockPool({
    client_id: 'room_202',
    room_number: '202',
    floor: 2,
    bed_count: 1,
    room_type: 'single',
    nightly_rate: 85,
    status: 'available',
    guest_json: null,
    orders_json: [],
  });
  const serviceFull = new HotelService(poolFull);
  const fullRes = await serviceFull.checkInRoom(
    '202',
    { name: 'Zainab', checkInDate: new Date().toISOString(), adultCount: 1 },
    'standard',
    'desktop-1',
    { initialDeposit: 93.5, paymentMethod: 'Cash USD' }
  );
  assert.equal(fullRes.folio.paidAmount, 93.5);
  assert.equal(fullRes.folio.isSettled, false);
  assert.equal(poolFull.client.folioRows[0].paid_status, 'paid');
});

test('reserveRoom deposit carries over to checkInRoom once without double-counting and checkOutRoom settles remaining balance', async () => {
  const pool = new MockPool({
    client_id: 'room_301',
    room_number: '301',
    floor: 3,
    bed_count: 1,
    room_type: 'single',
    nightly_rate: 85,
    status: 'available',
    guest_json: null,
    orders_json: [],
  });
  const service = new HotelService(pool);

  const reservedRoom = await service.reserveRoom(
    '301',
    {
      name: 'Karrar Najim',
      phone: '+964 770 111 2222',
      checkInDate: new Date().toISOString(),
      adultCount: 2,
      depositAmount: 50,
    },
    'desktop-1',
    { depositAmount: 50 }
  );
  assert.equal(reservedRoom.status, 'reserved');
  assert.equal(pool.client.reservationRows[0].deposit_amount, 50);

  // Even if client passes guest.depositAmount: 50 too, server must carry over 50 ONCE (not 100), plus 35 at check-in = 85
  const checkInRes = await service.checkInRoom(
    '301',
    {
      name: 'Karrar Najim',
      phone: '+964 770 111 2222',
      checkInDate: new Date().toISOString(),
      adultCount: 2,
      depositAmount: 50,
    },
    'standard',
    'desktop-1',
    { initialDeposit: 35, paymentMethod: 'Cash USD' }
  );

  assert.equal(checkInRes.folio.paidAmount, 85);
  assert.equal(checkInRes.folio.transactions.length, 2);
  assert.equal(pool.client.reservationRows[0].status, 'checked_in');

  // Add $124.00 extra charge to folio directly in mock (85 stay + 124 services = 209 * 1.10 = 229.90)
  pool.client.folioRows[0].transactions_json = [
    ...(pool.client.folioRows[0].transactions_json as Array<Record<string, unknown>>),
    {
      id: 'tx_food_1',
      folioId: checkInRes.folio.id,
      title: 'Banquet Dinner',
      category: 'foodBeverage',
      amount: 124,
      timestamp: new Date().toISOString(),
    },
  ];

  const checkoutRes = await service.checkOutRoom('301', 'desktop-1', 'Cash USD');
  assert.ok(checkoutRes.folio);
  assert.equal(checkoutRes.room.status, 'cleaning');
  assert.equal(checkoutRes.folio!.isSettled, true);
  assert.ok(Math.abs(checkoutRes.folio!.paidAmount - 229.9) < 0.01);
  // Prior 2 deposit transactions preserved + 1 food + 1 final checkout settlement (144.90)
  const paymentTxs = checkoutRes.folio!.transactions.filter((t) => t.category === 'payment');
  assert.equal(paymentTxs.length, 3);
  assert.equal(paymentTxs[0].amount, 50);
  assert.equal(paymentTxs[1].amount, 35);
  assert.ok(Math.abs(paymentTxs[2].amount - 144.9) < 0.01);
});

test('buildPoolConfigFromEnv supports Supabase DATABASE_URL with SSL and preserves local LAN fallback', () => {
  const cloudConfig = buildPoolConfigFromEnv({
    DATABASE_URL:
      'postgresql://postgres.xetwdxvoisypyzgylkeb:secret@aws-0-eu-central-1.pooler.supabase.com:6543/postgres?sslmode=require',
  });
  assert.ok(cloudConfig.connectionString?.includes('pooler.supabase.com'));
  assert.deepEqual(cloudConfig.ssl, { rejectUnauthorized: false });

  const lanConfig = buildPoolConfigFromEnv({
    PGHOST: '127.0.0.1',
    PGPORT: '5433',
    PGDATABASE: 'grand_oasis_hotel',
    PGUSER: 'postgres',
    PGPASSWORD: 'lan_password',
  });
  assert.equal(lanConfig.connectionString, undefined);
  assert.equal(lanConfig.host, '127.0.0.1');
  assert.equal(lanConfig.port, 5433);
  assert.equal(lanConfig.ssl, undefined);
});
