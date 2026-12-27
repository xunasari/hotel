import assert from 'node:assert/strict';
import test from 'node:test';
import { QueryResult, QueryResultRow } from 'pg';
import { buildPoolConfigFromEnv, DbClientLike, PoolLike } from '../db';
import { Broadcaster, HotelService } from '../services/hotelService';
import { ConflictError } from '../types';

class MockClient implements DbClientLike {
  public queries: Array<{ text: string; params?: unknown[] }> = [];
  private roomRow: Record<string, unknown>;
  public extraRooms: Array<Record<string, unknown>> = [];
  public reservationRows: Array<Record<string, unknown>> = [];
  public folioRows: Array<Record<string, unknown>> = [];
  public floorRows: Array<Record<string, unknown>> = [];
  public pricingRows: Array<Record<string, unknown>> = [
    { room_type: 'single', default_rate: 85, default_bed_count: 1, has_override: false },
  ];
  public serviceRows: Array<Record<string, unknown>> = [];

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

    if (upper.includes('FROM HOTEL_FLOORS')) {
      return { rows: this.floorRows.map((f) => ({ ...f })), rowCount: this.floorRows.length } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('INSERT INTO HOTEL_FLOORS')) {
      const fNum = Number(params?.[0]);
      if (!this.floorRows.some((f) => Number(f.floor_number) === fNum)) {
        this.floorRows.push({
          floor_number: fNum,
          label: params?.[1] ?? `Floor ${fNum}`,
          label_ar: params?.[2] ?? `الطابق ${fNum}`,
          is_active: true,
          total_rooms: 0,
          empty_rooms: 0,
          occupied_rooms: 0,
          reserved_rooms: 0,
          cleaning_rooms: 0,
        });
      }
      return { rows: [], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.includes('FROM ROOM_TYPE_PRICING')) {
      if (params && params[0]) {
        const match = this.pricingRows.find((p) => p.room_type === params[0]);
        return { rows: match ? [{ ...match }] : [], rowCount: match ? 1 : 0 } as unknown as QueryResult<R>;
      }
      return { rows: this.pricingRows.map((p) => ({ ...p })), rowCount: this.pricingRows.length } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('INSERT INTO ROOM_TYPE_PRICING')) {
      const rType = String(params?.[0]);
      const nextRate = Number(params?.[1]);
      let existing = this.pricingRows.find((p) => p.room_type === rType);
      if (!existing) {
        existing = {
          room_type: rType,
          default_rate: nextRate,
          default_bed_count: Number(params?.[2] ?? 1),
          has_override: true,
          updated_by: params?.[3] ?? null,
          updated_at: new Date().toISOString(),
        };
        this.pricingRows.push(existing);
      } else {
        existing.default_rate = nextRate;
        existing.has_override = true;
        existing.updated_by = params?.[3] ?? null;
        existing.updated_at = new Date().toISOString();
      }
      return { rows: [{ ...existing }], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('INSERT INTO SERVICE_PRICING_CATALOG')) {
      const row = {
        service_id: params?.[0],
        title: params?.[1],
        title_ar: params?.[2] ?? null,
        category: params?.[3] ?? 'amenity',
        default_price: Number(params?.[4] ?? 0),
        icon_code: params?.[5] ?? 'service',
        is_active: params?.[6] !== false,
        updated_by: params?.[7] ?? null,
        updated_at: new Date().toISOString(),
      };
      this.serviceRows = this.serviceRows.filter((s) => s.service_id !== row.service_id);
      this.serviceRows.push(row);
      return { rows: [row], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.includes('FROM SERVICE_PRICING_CATALOG')) {
      return { rows: [...this.serviceRows], rowCount: this.serviceRows.length } as unknown as QueryResult<R>;
    }

    if (upper.includes('FROM ROOMS WHERE ROOM_NUMBER = ANY')) {
      const list = Array.isArray(params?.[0]) ? (params[0] as string[]) : [];
      const matches = this.extraRooms
        .concat(this.roomRow.room_number ? [this.roomRow] : [])
        .filter((r) => list.includes(String(r.room_number)));
      return { rows: matches.map((r) => ({ ...r })), rowCount: matches.length } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('SELECT') && upper.includes('FROM ROOMS WHERE STATUS =')) {
      const targetStatus = String(params?.[0] ?? 'occupied');
      const matches = [this.roomRow, ...this.extraRooms].filter((r) => r.status === targetStatus);
      return { rows: matches.map((r) => ({ ...r })), rowCount: matches.length } as unknown as QueryResult<R>;
    }

    if (upper.includes('FROM ROOMS WHERE ROOM_NUMBER')) {
      const targetNum = params ? String(params[0]) : '';
      const found =
        this.extraRooms.find((r) => String(r.room_number) === targetNum) ?? this.roomRow;
      return { rows: [{ ...found }], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.includes('FROM ROOMS') && upper.includes('UNBOOKED_COUNT')) {
      const pgType = String(params?.[0]);
      const all = [this.roomRow, ...this.extraRooms].filter((r) => r.room_type === pgType);
      const unbooked = all.filter((r) => r.status === 'available' || r.status === 'cleaning').length;
      const occupied = all.filter((r) => r.status === 'occupied').length;
      const reserved = all.filter((r) => r.status === 'reserved').length;
      return {
        rows: [{ unbooked_count: unbooked, occupied_count: occupied, reserved_count: reserved, total_count: all.length }],
        rowCount: 1,
      } as unknown as QueryResult<R>;
    }

    if (upper.includes('FROM ROOMS R') && upper.includes("R.STATUS IN ('OCCUPIED', 'RESERVED')")) {
      const pgType = String(params?.[0]);
      const all = [this.roomRow, ...this.extraRooms].filter(
        (r) => r.room_type === pgType && (r.status === 'occupied' || r.status === 'reserved')
      );
      return { rows: [{ count: String(all.length) }], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('INSERT INTO ROOMS')) {
      const inserted = {
        client_id: params?.[0],
        room_number: params?.[1],
        floor: params?.[2],
        bed_count: params?.[3],
        room_type: params?.[4],
        nightly_rate: params?.[5],
        status: 'available',
        guest_json: null,
        orders_json: [],
      };
      this.extraRooms.push(inserted);
      return { rows: [inserted], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('SELECT') && upper.includes('FROM RESERVATIONS')) {
      if (Array.isArray(params?.[0])) {
        const list = params[0] as string[];
        const matches = this.reservationRows.filter(
          (r) => list.includes(String(r.room_number)) && r.status === 'confirmed'
        );
        return { rows: matches.map((r) => ({ ...r })), rowCount: matches.length } as unknown as QueryResult<R>;
      }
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
      } else if (this.folioRows.length > 0 && upper.includes('SET TRANSACTIONS_JSON = $1')) {
        const f = this.folioRows[0];
        f.transactions_json = params?.[0] ? JSON.parse(String(params[0])) : f.transactions_json;
        f.total_services_charge = params?.[2];
        f.tax_amount = params?.[6];
        f.service_charge_amount = params?.[7];
        if (params?.[8]) f.paid_status = params[8];
      }
      return { rows: [], rowCount: 1 } as unknown as QueryResult<R>;
    }

    if (upper.startsWith('UPDATE ROOMS')) {
      if (upper.includes('SET ORDERS_JSON = $1')) {
        this.roomRow.orders_json = params?.[0] ? JSON.parse(String(params[0])) : [];
        return { rows: [{ ...this.roomRow }], rowCount: 1 } as unknown as QueryResult<R>;
      }
      if (upper.includes('SET NIGHTLY_RATE = $1')) {
        const rate = Number(params?.[0]);
        const pgType = String(params?.[1]);
        const updated: Array<Record<string, unknown>> = [];
        for (const r of [this.roomRow, ...this.extraRooms]) {
          if (
            r.room_type === pgType &&
            (r.status === 'available' || r.status === 'cleaning' || r.status === 'maintenance')
          ) {
            r.nightly_rate = rate;
            updated.push({ ...r });
          }
        }
        return { rows: updated, rowCount: updated.length } as unknown as QueryResult<R>;
      }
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

test('createOrExpandFloors supports 20+ floors and bulkCreateRooms validates duplicates & protects reserved rooms', async () => {
  const pool = new MockPool({
    client_id: 'room_2001',
    room_number: '2001',
    floor: 20,
    bed_count: 1,
    room_type: 'single',
    nightly_rate: 85,
    status: 'reserved',
    guest_json: null,
    orders_json: [],
  });
  const service = new HotelService(pool);

  const floors = await service.createOrExpandFloors({ expandToFloor: 22 }, 'desktop-1');
  assert.equal(floors.length, 22);
  assert.equal(floors[21].floorNumber, 22);

  // Strict duplicate rejection when 2001 already exists in range 2001..2003
  await assert.rejects(
    () =>
      service.bulkCreateRooms({
        floor: 20,
        startNumber: 2001,
        endNumber: 2003,
        roomType: 'single',
        bedCount: 1,
        nightlyRate: 85,
        skipDuplicates: false,
      }),
    (err: unknown) => err instanceof ConflictError && err.statusCode === 409
  );

  // With skipDuplicates: true -> skips reserved 2001 safely and creates 2002, 2003
  const bulkRes = await service.bulkCreateRooms(
    {
      floor: 20,
      startNumber: 2001,
      endNumber: 2003,
      roomType: 'single',
      bedCount: 1,
      nightlyRate: 85,
      skipDuplicates: true,
    },
    'desktop-1'
  );
  assert.equal(bulkRes.createdRooms.length, 2);
  assert.deepEqual(bulkRes.skippedRoomNumbers, ['2001']);
  assert.deepEqual(bulkRes.protectedRoomNumbers, ['2001']);
});

test('centralized room type pricing updates future bookings by default and updates unbooked rooms only when opted in', async () => {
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
  pool.client.extraRooms.push({
    client_id: 'room_103',
    room_number: '103',
    floor: 1,
    bed_count: 1,
    room_type: 'single',
    nightly_rate: 85,
    status: 'occupied',
    guest_json: { name: 'Existing Stay', checkInDate: new Date().toISOString(), adultCount: 1 },
    orders_json: [],
  });
  const service = new HotelService(pool);

  const preview = await service.previewRoomTypePriceUpdate('single');
  assert.equal(preview.unbookedCount, 1);
  assert.equal(preview.protectedOccupiedCount, 1);

  // 1. Default mode (applyToUnbookedRooms = false): future check-in gets $60 while existing room rate stays $85
  const defaultRes = await service.updateRoomTypePrice('single', {
    defaultRate: 60,
    applyToUnbookedRooms: false,
    updatedBy: 'GM',
  });
  assert.equal(defaultRes.pricing.defaultRate, 60);
  assert.equal(defaultRes.updatedRoomCount, 0);
  assert.equal(defaultRes.skippedProtectedCount, 1);

  // New check-in on 101 snaps the new $60 rate onto its created Folio
  const checkInRes = await service.checkInRoom('101', {
    name: 'New Pilgrim',
    checkInDate: new Date().toISOString(),
    adultCount: 1,
  });
  assert.equal(checkInRes.folio.nightlyRate, 60);

  // 2. Opt-in mode on an unbooked room (reset 101 to available) updates unbooked rooms ONLY (skips occupied 103)
  pool.client.extraRooms[0].status = 'occupied'; // keep 103 occupied
  pool.client.extraRooms.push({
    client_id: 'room_105',
    room_number: '105',
    floor: 1,
    bed_count: 1,
    room_type: 'single',
    nightly_rate: 85,
    status: 'available',
    guest_json: null,
    orders_json: [],
  });
  const optInRes = await service.updateRoomTypePrice('single', {
    defaultRate: 55,
    applyToUnbookedRooms: true,
    updatedBy: 'GM',
  });
  assert.equal(optInRes.updatedRoomCount, 1);
  assert.equal(optInRes.updatedRooms[0].roomNumber, '105');
  assert.equal(optInRes.updatedRooms[0].nightlyRate, 55);
  assert.equal(pool.client.extraRooms[0].nightly_rate, 85); // occupied room untouched

  const savedService = await service.upsertServicePrice({
    id: 'srv_vip_shuttle',
    title: 'Airport VIP Transfer',
    category: 'service',
    defaultPrice: 40,
    isActive: true,
  });
  assert.equal(savedService.defaultPrice, 40);
});

test('POS bridge lists active occupied rooms and applies idempotent room charges via FOR UPDATE transaction', async () => {
  const pool = new MockPool({
    client_id: 'room_104',
    room_number: '104',
    floor: 1,
    bed_count: 2,
    room_type: 'double_room',
    nightly_rate: 110,
    status: 'occupied',
    guest_json: {
      name: 'Abbas Al-Kadhimi',
      phone: '+964 780 111 2222',
      checkInDate: new Date().toISOString(),
      adultCount: 2,
    },
    orders_json: [],
  });
  pool.client.folioRows.push({
    folio_id: 'folio_uuid_104',
    client_id: 'fol_104_1',
    room_number: '104',
    guest_name: 'Abbas Al-Kadhimi',
    check_in_date: new Date().toISOString(),
    nightly_rate: 110,
    season: 'standard',
    total_stay_charge: 110,
    total_services_charge: 0,
    discount_amount: 0,
    discount_percentage: 0,
    extra_charge_percentage: 0,
    campaign_discount_amount: 0,
    campaign_surcharge_amount: 0,
    tax_rate: 0.05,
    service_charge_rate: 0.05,
    tax_amount: 5.5,
    service_charge_amount: 5.5,
    paid_amount: 0,
    is_settled: false,
    invoice_number: 'INV-104-1',
    transactions_json: [],
    created_at: new Date().toISOString(),
  });

  const events: Array<{ type: string; entityId?: string }> = [];
  const broadcaster: Broadcaster = {
    broadcast(type, _payload, options) {
      events.push({ type, entityId: options?.entityId });
    },
  };
  const service = new HotelService(pool, broadcaster);

  const activeRooms = await service.getRoomsForPosBridge('occupied');
  assert.equal(activeRooms.length, 1);
  assert.equal(activeRooms[0].roomNumber, '104');
  assert.equal(activeRooms[0].guestName, 'Abbas Al-Kadhimi');

  const firstCharge = await service.applyPosRoomCharge(
    '104',
    {
      chargeRef: 'ord_pos_777',
      orderId: '777',
      tableNumber: 5,
      totalAmount: 45,
      branchCode: 'karbala-hotel',
    },
    'pos-karbala-hotel'
  );
  assert.equal(firstCharge.alreadyCharged, false);
  assert.equal(firstCharge.folio.transactions.length, 1);
  assert.equal(firstCharge.folio.transactions[0].amount, 45);
  assert.deepEqual(events.map((e) => e.type), ['room_updated', 'folio_updated']);

  // Duplicate retry with same chargeRef -> idempotent, zero duplicate transactions or broadcasts
  const repeatCharge = await service.applyPosRoomCharge('104', {
    chargeRef: 'ord_pos_777',
    totalAmount: 45,
  });
  assert.equal(repeatCharge.alreadyCharged, true);
  assert.equal(repeatCharge.folio.transactions.length, 1);
  assert.equal(events.length, 2);
});
