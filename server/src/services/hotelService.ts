import { DbClientLike, PoolLike, withTransaction } from '../db';
import {
  AccountingAuditDto,
  BulkCreateRoomsInput,
  BulkCreateRoomsResult,
  ConflictError,
  ExpenseItemDto,
  FolioDto,
  FolioTransactionDto,
  GlobalCampaignDto,
  GuestDto,
  HotelFloorDto,
  KitchenOrderDto,
  NotFoundError,
  OrderItemDto,
  RoomDto,
  RoomTypePricingDto,
  RoomTypePricingPreviewDto,
  ServicePricingItemDto,
  SyncEventDto,
  TransportationTripDto,
  ValidationError,
} from '../types';

export interface BootstrapSnapshot {
  rooms: RoomDto[];
  folios: FolioDto[];
  kitchenOrders: KitchenOrderDto[];
  transportationTrips: TransportationTripDto[];
  accountingAudits: AccountingAuditDto[];
  expenses: ExpenseItemDto[];
  campaigns: GlobalCampaignDto[];
  floors?: HotelFloorDto[];
  roomTypePricing?: RoomTypePricingDto[];
  serviceCatalog?: ServicePricingItemDto[];
}

export interface Broadcaster {
  broadcast<T>(
    type:
      | 'room_updated'
      | 'folio_updated'
      | 'kds_order_updated'
      | 'expense_updated'
      | 'campaign_updated'
      | 'audit_updated'
      | 'floors_updated'
      | 'pricing_updated'
      | 'bootstrap_synced',
    payload: T,
    options?: { entityId?: string; originTerminalId?: string }
  ): void;
}

const SEASON_MULTIPLIERS: Record<string, number> = {
  standard: 1.0,
  arbaeenPeak: 1.5,
  ashuraPeak: 1.35,
  ramadan: 1.25,
  lowSeason: 0.85,
};

export function toPgRoomStatus(status: string): string {
  return status === 'empty' ? 'available' : status;
}

export function toDartRoomStatus(pgStatus: string): string {
  return pgStatus === 'available' ? 'empty' : pgStatus;
}

export function toPgRoomType(type: string): string {
  switch (type) {
    case 'doubleRoom':
      return 'double_room';
    case 'familySuite':
      return 'family_suite';
    case 'executiveSuite':
      return 'royal_suite';
    default:
      return type;
  }
}

export function toDartRoomType(pgType: string): string {
  switch (pgType) {
    case 'double_room':
      return 'doubleRoom';
    case 'family_suite':
      return 'familySuite';
    case 'royal_suite':
      return 'executiveSuite';
    default:
      return pgType;
  }
}

export function toPgOrderCategory(cat: string): string {
  switch (cat) {
    case 'drink':
      return 'beverage';
    case 'service':
      return 'amenity';
    default:
      return cat;
  }
}

export function toDartOrderCategory(pgCat: string): string {
  switch (pgCat) {
    case 'beverage':
      return 'drink';
    case 'amenity':
      return 'service';
    default:
      return pgCat;
  }
}

export function toPgExpenseCategory(cat: string): string {
  switch (cat) {
    case 'foodInventory':
      return 'food_inventory';
    case 'utilitiesMaintenance':
      return 'utilities_maintenance';
    case 'staffSalaries':
      return 'staff_salaries';
    case 'pettyCashMisc':
      return 'petty_cash_misc';
    case 'transportationFuel':
      return 'transportation_fuel';
    default:
      return cat;
  }
}

export function toDartExpenseCategory(pgCat: string): string {
  switch (pgCat) {
    case 'food_inventory':
      return 'foodInventory';
    case 'utilities_maintenance':
      return 'utilitiesMaintenance';
    case 'staff_salaries':
      return 'staffSalaries';
    case 'petty_cash_misc':
      return 'pettyCashMisc';
    case 'transportation_fuel':
      return 'transportationFuel';
    default:
      return pgCat;
  }
}

export function toPgExpenseMethod(method: string): string {
  switch (method) {
    case 'bankTransfer':
      return 'bank_transfer';
    case 'companyCard':
      return 'company_card';
    default:
      return method;
  }
}

export function toDartExpenseMethod(pgMethod: string): string {
  switch (pgMethod) {
    case 'bank_transfer':
      return 'bankTransfer';
    case 'company_card':
      return 'companyCard';
    default:
      return pgMethod;
  }
}

export function toPgCampaignScope(scope: string): string {
  switch (scope) {
    case 'entireHotel':
      return 'entire_hotel';
    case 'roomsOnly':
      return 'rooms_only';
    case 'restaurantOnly':
      return 'restaurant_only';
    default:
      return scope;
  }
}

export function toDartCampaignScope(pgScope: string): string {
  switch (pgScope) {
    case 'entire_hotel':
      return 'entireHotel';
    case 'rooms_only':
      return 'roomsOnly';
    case 'restaurant_only':
      return 'restaurantOnly';
    default:
      return pgScope;
  }
}

export function toPgPaymentMethod(method?: string | null): string | null {
  if (!method) return null;
  const lower = method.toLowerCase();
  if (lower.includes('cash')) return 'cash_usd';
  if (lower.includes('card') || lower.includes('pos')) return 'credit_card';
  if (lower.includes('bank')) return 'bank_transfer';
  if (lower.includes('comp')) return 'complimentary';
  return 'cash_usd';
}

function calculateStayNights(checkInIso: string, actualCheckOutIso?: string | null): number {
  const start = new Date(checkInIso).getTime();
  const end = actualCheckOutIso ? new Date(actualCheckOutIso).getTime() : Date.now();
  const diffHours = Math.floor((end - start) / (1000 * 60 * 60));
  if (diffHours <= 0) return 1;
  return Math.max(1, Math.ceil(diffHours / 24));
}

function computeFolioTotals(folio: FolioDto): {
  stayTotal: number;
  servicesTotal: number;
  discountTotal: number;
  taxAmount: number;
  serviceChargeAmount: number;
  grandTotal: number;
  balanceDue: number;
} {
  const nights = calculateStayNights(folio.checkInDate, folio.actualCheckOutDate);
  const seasonMult = SEASON_MULTIPLIERS[folio.season] ?? 1.0;
  const stayTotal = nights * folio.nightlyRate * seasonMult;

  const fbTotal = folio.transactions
    .filter((t) => t.category === 'foodBeverage')
    .reduce((s, t) => s + t.amount, 0);
  const transTotal = folio.transactions
    .filter((t) => t.category === 'transportation')
    .reduce((s, t) => s + t.amount, 0);
  const laundryTotal = folio.transactions
    .filter((t) => t.category === 'laundry')
    .reduce((s, t) => s + t.amount, 0);
  const extraFeesTotal = folio.transactions
    .filter((t) => t.category === 'extraFee')
    .reduce((s, t) => s + t.amount, 0);

  const servicesTotal = fbTotal + transTotal + laundryTotal + extraFeesTotal;
  const baseCharges = stayTotal + servicesTotal;
  const manualExtra =
    folio.extraChargePercentage > 0 ? baseCharges * (folio.extraChargePercentage / 100) : 0;
  const totalExtra = manualExtra + folio.campaignSurchargeAmount;
  const subtotal = baseCharges + totalExtra;

  const manualDiscount =
    folio.discountPercentage > 0
      ? (baseCharges + manualExtra) * (folio.discountPercentage / 100)
      : folio.discountAmount;
  const discountTotal = manualDiscount + folio.campaignDiscountAmount;

  const taxable = Math.max(0, subtotal - discountTotal);
  const taxAmount = taxable * (folio.taxRate ?? 0.05);
  const serviceChargeAmount = taxable * (folio.serviceChargeRate ?? 0.05);
  const grandTotal = taxable + taxAmount + serviceChargeAmount;
  const balanceDue = Math.max(0, grandTotal - (folio.paidAmount ?? 0));

  return {
    stayTotal,
    servicesTotal,
    discountTotal,
    taxAmount,
    serviceChargeAmount,
    grandTotal,
    balanceDue,
  };
}

function isCampaignActiveAt(campaign: GlobalCampaignDto, at = new Date()): boolean {
  if (!campaign.isActive) return false;
  const s = new Date(campaign.startDate);
  const e = new Date(campaign.endDate);
  const startDay = new Date(s.getFullYear(), s.getMonth(), s.getDate(), 0, 0, 0, 0);
  const endDay = new Date(e.getFullYear(), e.getMonth(), e.getDate(), 23, 59, 59, 999);
  return at >= startDay && at <= endDay;
}

function applyCampaignsToFolioDto(
  folio: FolioDto,
  campaigns: GlobalCampaignDto[]
): FolioDto {
  const active = campaigns.filter(
    (c) => isCampaignActiveAt(c, new Date(folio.checkInDate)) || isCampaignActiveAt(c)
  );
  if (active.length === 0) {
    return {
      ...folio,
      campaignDiscountAmount: 0,
      campaignSurchargeAmount: 0,
      appliedCampaignTitle: null,
    };
  }

  const nights = calculateStayNights(folio.checkInDate, folio.actualCheckOutDate);
  const seasonMult = SEASON_MULTIPLIERS[folio.season] ?? 1.0;
  const roomStayTotal = nights * folio.nightlyRate * seasonMult;
  const diningTotal = folio.transactions
    .filter((t) => t.category === 'foodBeverage')
    .reduce((s, t) => s + t.amount, 0);
  const transportTotal = folio.transactions
    .filter((t) => t.category === 'transportation')
    .reduce((s, t) => s + t.amount, 0);

  let discountSum = 0;
  let surchargeSum = 0;
  const titles: string[] = [];

  for (const camp of active) {
    let base = 0;
    if (camp.appliesToRooms) base += roomStayTotal;
    if (camp.appliesToDining) base += diningTotal;
    if (camp.appliesToTransportation) base += transportTotal;
    if (base > 0) {
      const adj = base * (camp.percentage / 100);
      if (camp.type === 'discount') discountSum += adj;
      else surchargeSum += adj;
      titles.push(`${camp.title} (${camp.type === 'discount' ? '-' : '+'}${Math.round(camp.percentage)}%)`);
    }
  }

  return {
    ...folio,
    campaignDiscountAmount: discountSum,
    campaignSurchargeAmount: surchargeSum,
    appliedCampaignTitle: titles.length > 0 ? titles.join(', ') : null,
  };
}

export class HotelService {
  constructor(
    private readonly pool: PoolLike,
    private readonly broadcaster?: Broadcaster
  ) {}

  private mapRoomRow(row: Record<string, unknown>): RoomDto {
    return {
      id: (row.client_id as string) || `room_${row.room_number}`,
      roomNumber: row.room_number as string,
      floor: Number(row.floor),
      bedCount: Number(row.bed_count),
      type: toDartRoomType(row.room_type as string),
      status: toDartRoomStatus(row.status as string),
      nightlyRate: Number(row.nightly_rate),
      guest: (row.guest_json as GuestDto | null) ?? null,
      orders: Array.isArray(row.orders_json) ? (row.orders_json as OrderItemDto[]) : [],
    };
  }

  private mapFolioRow(row: Record<string, unknown>): FolioDto {
    const paidStatus = row.paid_status as string;
    const isSettled = Boolean(row.is_settled ?? paidStatus === 'paid');
    return {
      id: (row.client_id as string) || (row.folio_id as string),
      roomNumber: row.room_number as string,
      guestId: (row.guest_external_id as string | null) ?? null,
      guestName: (row.guest_name as string) || 'Guest',
      guestPhone: (row.guest_phone as string | null) ?? null,
      checkInDate: row.check_in_date
        ? new Date(row.check_in_date as string).toISOString()
        : new Date(row.created_at as string).toISOString(),
      expectedCheckOutDate: row.expected_checkout_date
        ? new Date(row.expected_checkout_date as string).toISOString()
        : null,
      actualCheckOutDate: row.actual_checkout_date
        ? new Date(row.actual_checkout_date as string).toISOString()
        : null,
      nightlyRate: Number(row.nightly_rate ?? 100),
      season: (row.season as string) || 'standard',
      discountAmount: Number(row.discount_amount ?? 0),
      discountPercentage: Number(row.discount_percentage ?? 0),
      extraChargePercentage: Number(row.extra_charge_percentage ?? 0),
      extraChargeReason: (row.extra_charge_reason as string | null) ?? null,
      campaignDiscountAmount: Number(row.campaign_discount_amount ?? 0),
      campaignSurchargeAmount: Number(row.campaign_surcharge_amount ?? 0),
      appliedCampaignTitle: (row.applied_campaign_title as string | null) ?? null,
      taxRate: Number(row.tax_rate ?? 0.05),
      serviceChargeRate: Number(row.service_charge_rate ?? 0.05),
      paidAmount: Number(row.paid_amount ?? 0),
      isSettled,
      paymentMethod: (row.payment_method as string | null) ?? null,
      invoiceNumber: (row.invoice_number as string) || `INV-${row.room_number}`,
      transactions: Array.isArray(row.transactions_json)
        ? (row.transactions_json as FolioTransactionDto[])
        : [],
      createdAt: new Date(row.created_at as string).toISOString(),
      settledAt: row.closed_at ? new Date(row.closed_at as string).toISOString() : null,
    };
  }

  private mapCampaignRow(row: Record<string, unknown>): GlobalCampaignDto {
    return {
      id: (row.client_id as string) || (row.campaign_id as string),
      title: row.title as string,
      titleAr: (row.title_ar as string | null) ?? null,
      type: row.type as 'discount' | 'surcharge',
      percentage: Number(row.percentage),
      scope: toDartCampaignScope(row.scope as string),
      appliesToRooms: Boolean(row.applies_to_rooms),
      appliesToDining: Boolean(row.applies_to_dining),
      appliesToTransportation: Boolean(row.applies_to_transportation),
      startDate: new Date(row.start_date as string).toISOString(),
      endDate: new Date(row.end_date as string).toISOString(),
      isActive: Boolean(row.is_active),
      createdBy: row.created_by as string,
      description: (row.description as string | null) ?? null,
      descriptionAr: (row.description_ar as string | null) ?? null,
      createdAt: new Date(row.created_at as string).toISOString(),
    };
  }

  private async getCampaignsWithClient(client: DbClientLike): Promise<GlobalCampaignDto[]> {
    const res = await client.query(`SELECT * FROM global_campaigns ORDER BY created_at DESC`);
    return res.rows.map((r) => this.mapCampaignRow(r));
  }

  private async recalculateActiveFolios(
    client: DbClientLike,
    campaigns: GlobalCampaignDto[]
  ): Promise<FolioDto[]> {
    const activeRes = await client.query(
      `SELECT * FROM folios WHERE is_settled = FALSE FOR UPDATE`
    );
    const updatedFolios: FolioDto[] = [];

    for (const row of activeRes.rows) {
      const dto = this.mapFolioRow(row);
      const updated = applyCampaignsToFolioDto(dto, campaigns);
      const totals = computeFolioTotals(updated);

      await client.query(
        `UPDATE folios
         SET campaign_discount_amount = $1,
             campaign_surcharge_amount = $2,
             applied_campaign_title = $3,
             total_stay_charge = $4,
             total_services_charge = $5,
             tax_amount = $6,
             service_charge_amount = $7
         WHERE folio_id = $8`,
        [
          updated.campaignDiscountAmount,
          updated.campaignSurchargeAmount,
          updated.appliedCampaignTitle,
          totals.stayTotal,
          totals.servicesTotal,
          totals.taxAmount,
          totals.serviceChargeAmount,
          row.folio_id,
        ]
      );
      updatedFolios.push(updated);
    }

    return updatedFolios;
  }

  private async logSyncAudit(
    client: DbClientLike,
    tableName: string,
    recordId: string,
    operation: 'INSERT' | 'UPDATE' | 'DELETE',
    payload: unknown
  ): Promise<void> {
    await client.query(
      `INSERT INTO sync_queue (table_name, record_id, operation, payload, synced_to_cloud)
       VALUES ($1, $2, $3, $4::jsonb, TRUE)`,
      [tableName, recordId, operation, JSON.stringify(payload)]
    );
  }

  // =========================================================================
  // BOOTSTRAP & FULL SNAPSHOT
  // =========================================================================
  async getBootstrapState(): Promise<BootstrapSnapshot> {
    const [
      roomsRes,
      foliosRes,
      kdsRes,
      tripsRes,
      auditsRes,
      expensesRes,
      campsRes,
      floorsRes,
      roomPricingRes,
      serviceCatalogRes,
    ] = await Promise.all([
      this.pool.query(
        `SELECT * FROM rooms ORDER BY (NULLIF(regexp_replace(room_number, '[^0-9]', '', 'g'), '')::int), room_number`
      ),
      this.pool.query(`SELECT * FROM folios ORDER BY created_at DESC`),
      this.pool.query(`SELECT * FROM service_orders ORDER BY ordered_at DESC`),
      this.pool.query(`SELECT * FROM transportation_logs ORDER BY scheduled_time DESC`),
      this.pool.query(`SELECT * FROM accounting_audit ORDER BY created_at DESC`),
      this.pool.query(`SELECT * FROM expenses ORDER BY recorded_at DESC`),
      this.pool.query(`SELECT * FROM global_campaigns ORDER BY created_at DESC`),
      this.pool.query(`SELECT * FROM hotel_floors ORDER BY floor_number ASC`),
      this.pool.query(`SELECT * FROM room_type_pricing ORDER BY default_rate ASC`),
      this.pool.query(`SELECT * FROM service_pricing_catalog ORDER BY category ASC, title ASC`),
    ]);

    return {
      rooms: roomsRes.rows.map((r) => this.mapRoomRow(r)),
      folios: foliosRes.rows.map((r) => this.mapFolioRow(r)),
      kitchenOrders: kdsRes.rows.map((r) => ({
        id: (r.client_id as string) || (r.order_id as string),
        roomNumber: r.room_number as string,
        itemName: r.item_name as string,
        itemNameAr: (r.item_name_ar as string | null) ?? null,
        category: toDartOrderCategory(r.category as string),
        unitPrice: Number(r.unit_price),
        quantity: Number(r.quantity),
        status: r.order_status as string,
        timestamp: new Date(r.ordered_at as string).toISOString(),
        notes: (r.kitchen_notes as string | null) ?? null,
      })),
      transportationTrips: tripsRes.rows.map((r) => ({
        id: (r.client_id as string) || (r.trip_id as string),
        roomNumber: r.room_number as string,
        guestName: (r.guest_name as string | null) ?? null,
        driverName: r.driver_name as string,
        driverPhone: (r.driver_phone as string | null) ?? null,
        vehiclePlate: r.vehicle_plate as string,
        route: r.route as string,
        routeAr: (r.route_ar as string | null) ?? null,
        cost: Number(r.cost),
        paidByRoom: Boolean(r.paid_by_room),
        timestamp: new Date(r.scheduled_time as string).toISOString(),
        notes: (r.notes as string | null) ?? null,
      })),
      accountingAudits: auditsRes.rows.map((r) => ({
        id: (r.client_id as string) || (r.audit_id as string),
        shiftId: r.shift_id as string,
        shiftType: r.shift_type as string,
        cashierId: r.cashier_id as string,
        cashierName: r.cashier_name as string,
        openingCash: Number(r.opening_cash),
        roomRevenue: Number(r.room_revenue),
        restaurantRevenue: Number(r.restaurant_revenue),
        transportRevenue: Number(r.transport_revenue),
        laundryRevenue: Number(r.laundry_revenue),
        expenses: Number(r.expenses),
        cashCollected: Number(r.cash_collected),
        cardCollected: Number(r.card_collected),
        actualCashCount:
          r.actual_cash_count !== null && r.actual_cash_count !== undefined
            ? Number(r.actual_cash_count)
            : null,
        isNightAudit: Boolean(r.is_night_audit),
        status: (r.status as string) || 'open',
        timestamp: new Date(r.created_at as string).toISOString(),
        notes: (r.notes as string | null) ?? null,
      })),
      expenses: expensesRes.rows.map((r) => ({
        id: (r.client_id as string) || (r.expense_id as string),
        amount: Number(r.amount),
        category: toDartExpenseCategory(r.category as string),
        paymentMethod: toDartExpenseMethod(r.payment_method as string),
        recordedBy: r.recorded_by as string,
        title: r.title as string,
        titleAr: (r.title_ar as string | null) ?? null,
        description: (r.description as string | null) ?? null,
        timestamp: new Date(r.recorded_at as string).toISOString(),
        shiftId: (r.shift_id as string | null) ?? null,
        receiptNumber: (r.receipt_number as string | null) ?? null,
      })),
      campaigns: campsRes.rows.map((r) => this.mapCampaignRow(r)),
      floors: floorsRes.rows.map((r) => ({
        floorNumber: Number(r.floor_number),
        label: (r.label as string) || `Floor ${r.floor_number}`,
        labelAr: (r.label_ar as string | null) ?? `الطابق ${r.floor_number}`,
        isActive: r.is_active !== false,
      })),
      roomTypePricing: roomPricingRes.rows.map((r) => ({
        roomType: toDartRoomType(r.room_type as string),
        defaultRate: Number(r.default_rate),
        defaultBedCount: Number(r.default_bed_count ?? 1),
        hasOverride: Boolean(r.has_override),
        updatedBy: (r.updated_by as string | null) ?? null,
        updatedAt: r.updated_at ? new Date(r.updated_at as string).toISOString() : null,
      })),
      serviceCatalog: serviceCatalogRes.rows.map((r) => ({
        id: r.service_id as string,
        title: r.title as string,
        titleAr: (r.title_ar as string | null) ?? null,
        category: toDartOrderCategory(r.category as string),
        defaultPrice: Number(r.default_price),
        iconCode: (r.icon_code as string) || 'service',
        isActive: r.is_active !== false,
        updatedBy: (r.updated_by as string | null) ?? null,
        updatedAt: r.updated_at ? new Date(r.updated_at as string).toISOString() : null,
      })),
    };
  }

  /**
   * Seeds PostgreSQL from client snapshot only when PostgreSQL has fewer than 10 rooms
   * (or when `force: true` is passed for explicit master reset).
   */
  async seedSnapshot(
    snapshot: BootstrapSnapshot,
    options?: { force?: boolean; originTerminalId?: string }
  ): Promise<{ seeded: boolean; roomCount: number }> {
    const res = await withTransaction(this.pool, async (client) => {
      const existingRooms = await client.query<{ count: string }>(
        `SELECT COUNT(*)::text AS count FROM rooms`
      );
      const count = Number(existingRooms.rows[0]?.count ?? '0');

      if (count > 8 && !options?.force) {
        return { seeded: false, roomCount: count };
      }

      if (options?.force) {
        await client.query(
          `TRUNCATE TABLE service_orders, transportation_logs, folios, guests, accounting_audit, expenses, global_campaigns, rooms RESTART IDENTITY CASCADE`
        );
      }

      for (const r of snapshot.rooms) {
        await client.query(
          `INSERT INTO hotel_floors (floor_number, label, label_ar)
           VALUES ($1, $2, $3)
           ON CONFLICT (floor_number) DO NOTHING`,
          [r.floor, `Floor ${r.floor}`, `الطابق ${r.floor}`]
        );
        await client.query(
          `INSERT INTO rooms (client_id, room_number, floor, bed_count, room_type, nightly_rate, status, guest_json, orders_json)
           VALUES ($1, $2, $3, $4, $5::room_category_type, $6, $7::room_status_type, $8::jsonb, $9::jsonb)
           ON CONFLICT (room_number) DO UPDATE SET
             client_id = EXCLUDED.client_id,
             floor = EXCLUDED.floor,
             bed_count = EXCLUDED.bed_count,
             room_type = EXCLUDED.room_type,
             nightly_rate = EXCLUDED.nightly_rate,
             status = EXCLUDED.status,
             guest_json = EXCLUDED.guest_json,
             orders_json = EXCLUDED.orders_json,
             updated_at = NOW()`,
          [
            r.id,
            r.roomNumber,
            r.floor,
            r.bedCount,
            toPgRoomType(r.type),
            r.nightlyRate,
            toPgRoomStatus(r.status),
            r.guest ? JSON.stringify(r.guest) : null,
            JSON.stringify(r.orders ?? []),
          ]
        );
      }

      for (const c of snapshot.campaigns) {
        await client.query(
          `INSERT INTO global_campaigns (client_id, title, title_ar, type, percentage, scope, applies_to_rooms, applies_to_dining, applies_to_transportation, start_date, end_date, is_active, created_by, description, description_ar, created_at)
           VALUES ($1, $2, $3, $4::campaign_type, $5, $6::campaign_scope_type, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16)
           ON CONFLICT (client_id) DO NOTHING`,
          [
            c.id,
            c.title,
            c.titleAr ?? null,
            c.type,
            c.percentage,
            toPgCampaignScope(c.scope),
            c.appliesToRooms,
            c.appliesToDining,
            c.appliesToTransportation,
            c.startDate,
            c.endDate,
            c.isActive,
            c.createdBy,
            c.description ?? null,
            c.descriptionAr ?? null,
            c.createdAt,
          ]
        );
      }

      for (const f of snapshot.folios) {
        const totals = computeFolioTotals(f);
        await client.query(
          `INSERT INTO folios (
             client_id, room_number, guest_external_id, guest_name, guest_phone,
             check_in_date, expected_checkout_date, actual_checkout_date, nightly_rate, season,
             total_stay_charge, total_services_charge, discount_amount, discount_percentage,
             extra_charge_percentage, extra_charge_reason, campaign_discount_amount,
             campaign_surcharge_amount, applied_campaign_title, tax_amount, service_charge_amount,
             tax_rate, service_charge_rate, paid_amount, paid_status, is_settled,
             payment_method, invoice_number, transactions_json, created_at, closed_at
           ) VALUES (
             $1, $2, $3, $4, $5, $6, $7, $8, $9, $10,
             $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21,
             $22, $23, $24, $25::payment_status_type, $26, $27::payment_method_type, $28, $29::jsonb, $30, $31
           )
           ON CONFLICT (invoice_number) DO NOTHING`,
          [
            f.id,
            f.roomNumber,
            f.guestId ?? null,
            f.guestName,
            f.guestPhone ?? null,
            f.checkInDate,
            f.expectedCheckOutDate ?? null,
            f.actualCheckOutDate ?? null,
            f.nightlyRate,
            f.season,
            totals.stayTotal,
            totals.servicesTotal,
            f.discountAmount,
            f.discountPercentage,
            f.extraChargePercentage,
            f.extraChargeReason ?? null,
            f.campaignDiscountAmount,
            f.campaignSurchargeAmount,
            f.appliedCampaignTitle ?? null,
            totals.taxAmount,
            totals.serviceChargeAmount,
            f.taxRate,
            f.serviceChargeRate,
            f.paidAmount,
            f.isSettled ? 'paid' : f.paidAmount > 0 ? 'partially_paid' : 'unpaid',
            f.isSettled,
            toPgPaymentMethod(f.paymentMethod),
            f.invoiceNumber,
            JSON.stringify(f.transactions ?? []),
            f.createdAt,
            f.settledAt ?? null,
          ]
        );
      }

      for (const o of snapshot.kitchenOrders) {
        await client.query(
          `INSERT INTO service_orders (client_id, room_number, category, item_name, item_name_ar, unit_price, quantity, order_status, kitchen_notes, ordered_at)
           VALUES ($1, $2, $3::order_category_type, $4, $5, $6, $7, $8::order_status_type, $9, $10)
           ON CONFLICT (client_id) DO NOTHING`,
          [
            o.id,
            o.roomNumber,
            toPgOrderCategory(o.category),
            o.itemName,
            o.itemNameAr ?? null,
            o.unitPrice,
            o.quantity,
            o.status,
            o.notes ?? null,
            o.timestamp,
          ]
        );
      }

      for (const t of snapshot.transportationTrips) {
        await client.query(
          `INSERT INTO transportation_logs (client_id, room_number, guest_name, driver_name, driver_phone, vehicle_plate, route, route_ar, cost, paid_by_room, scheduled_time, notes)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
           ON CONFLICT (client_id) DO NOTHING`,
          [
            t.id,
            t.roomNumber,
            t.guestName ?? null,
            t.driverName,
            t.driverPhone ?? null,
            t.vehiclePlate,
            t.route,
            t.routeAr ?? null,
            t.cost,
            t.paidByRoom,
            t.timestamp,
            t.notes ?? null,
          ]
        );
      }

      for (const a of snapshot.accountingAudits) {
        await client.query(
          `INSERT INTO accounting_audit (client_id, shift_id, shift_type, cashier_id, cashier_name, opening_cash, room_revenue, restaurant_revenue, transport_revenue, laundry_revenue, expenses, cash_collected, card_collected, actual_cash_count, is_night_audit, status, created_at, notes)
           VALUES ($1, $2, $3::shift_type, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18)
           ON CONFLICT (client_id) DO NOTHING`,
          [
            a.id,
            a.shiftId,
            a.shiftType,
            a.cashierId,
            a.cashierName,
            a.openingCash,
            a.roomRevenue,
            a.restaurantRevenue,
            a.transportRevenue,
            a.laundryRevenue,
            a.expenses,
            a.cashCollected,
            a.cardCollected,
            a.actualCashCount ?? null,
            a.isNightAudit,
            a.status,
            a.timestamp,
            a.notes ?? null,
          ]
        );
      }

      for (const e of snapshot.expenses) {
        await client.query(
          `INSERT INTO expenses (client_id, amount, category, payment_method, recorded_by, title, title_ar, description, shift_id, receipt_number, recorded_at)
           VALUES ($1, $2, $3::expense_category_type, $4::expense_payment_method_type, $5, $6, $7, $8, $9, $10, $11)
           ON CONFLICT (client_id) DO NOTHING`,
          [
            e.id,
            e.amount,
            toPgExpenseCategory(e.category),
            toPgExpenseMethod(e.paymentMethod),
            e.recordedBy,
            e.title,
            e.titleAr ?? null,
            e.description ?? null,
            e.shiftId ?? null,
            e.receiptNumber ?? null,
            e.timestamp,
          ]
        );
      }

      return { seeded: true, roomCount: snapshot.rooms.length };
    });

    if (res.seeded) {
      this.broadcaster?.broadcast('bootstrap_synced', { roomCount: res.roomCount }, {
        originTerminalId: options?.originTerminalId,
      });
    }
    return res;
  }

  // =========================================================================
  // ATOMIC ROOM & CHECK-IN / CHECK-OUT OPERATIONS (SELECT ... FOR UPDATE)
  // =========================================================================
  async createRoom(
    room: RoomDto,
    originTerminalId?: string
  ): Promise<RoomDto> {
      if (!room.roomNumber?.trim()) {
      throw new ValidationError('roomNumber is required');
    }

    const created = await withTransaction(this.pool, async (client) => {
      const existing = await client.query(
        `SELECT room_number FROM rooms WHERE room_number = $1 FOR UPDATE`,
        [room.roomNumber.trim()]
      );
      if (existing.rows.length > 0) {
        throw new ConflictError(`Room ${room.roomNumber} already exists`);
      }

      const floorNum = Math.max(1, Number(room.floor || 1));
      await client.query(
        `INSERT INTO hotel_floors (floor_number, label, label_ar)
         VALUES ($1, $2, $3)
         ON CONFLICT (floor_number) DO NOTHING`,
        [floorNum, `Floor ${floorNum}`, `الطابق ${floorNum}`]
      );

      const res = await client.query(
        `INSERT INTO rooms (client_id, room_number, floor, bed_count, room_type, nightly_rate, status, guest_json, orders_json)
         VALUES ($1, $2, $3, $4, $5::room_category_type, $6, $7::room_status_type, NULL, '[]'::jsonb)
         RETURNING *`,
        [
          room.id,
          room.roomNumber.trim(),
          floorNum,
          room.bedCount,
          toPgRoomType(room.type),
          room.nightlyRate,
          toPgRoomStatus(room.status || 'empty'),
        ]
      );
      const mapped = this.mapRoomRow(res.rows[0]);
      await this.logSyncAudit(client, 'rooms', mapped.roomNumber, 'INSERT', mapped);
      return mapped;
    });

    this.broadcaster?.broadcast('room_updated', created, {
      entityId: created.roomNumber,
      originTerminalId,
    });
    return created;
  }

  async updateRoom(room: RoomDto, originTerminalId?: string): Promise<RoomDto> {
    const updated = await withTransaction(this.pool, async (client) => {
      const lockRes = await client.query(
        `SELECT * FROM rooms WHERE client_id = $1 OR room_number = $2 FOR UPDATE`,
        [room.id, room.roomNumber.trim()]
      );
      if (lockRes.rows.length === 0) {
        throw new NotFoundError(`Room ${room.roomNumber} not found`);
      }

      const res = await client.query(
        `UPDATE rooms
         SET room_number = $1, floor = $2, bed_count = $3, room_type = $4::room_category_type,
             nightly_rate = $5, updated_at = NOW()
         WHERE room_number = $6
         RETURNING *`,
        [
          room.roomNumber.trim(),
          room.floor,
          room.bedCount,
          toPgRoomType(room.type),
          room.nightlyRate,
          lockRes.rows[0].room_number,
        ]
      );
      const mapped = this.mapRoomRow(res.rows[0]);
      await this.logSyncAudit(client, 'rooms', mapped.roomNumber, 'UPDATE', mapped);
      return mapped;
    });

    this.broadcaster?.broadcast('room_updated', updated, {
      entityId: updated.roomNumber,
      originTerminalId,
    });
    return updated;
  }

  async deleteRoom(roomNumberOrId: string, originTerminalId?: string): Promise<{ deleted: string }> {
    const removedRoomNum = await withTransaction(this.pool, async (client) => {
      const roomRes = await client.query(
        `SELECT * FROM rooms WHERE room_number = $1 OR client_id = $1 FOR UPDATE`,
        [roomNumberOrId]
      );
      if (roomRes.rows.length === 0) {
        throw new NotFoundError(`Room ${roomNumberOrId} not found`);
      }
      const row = roomRes.rows[0];
      if (row.status === 'occupied') {
        throw new ConflictError(`Cannot delete occupied room ${row.room_number}`);
      }

      const folioCheck = await client.query(
        `SELECT folio_id FROM folios WHERE room_number = $1 AND is_settled = FALSE FOR UPDATE`,
        [row.room_number]
      );
      if (folioCheck.rows.length > 0) {
        throw new ConflictError(`Cannot delete room ${row.room_number} with an unsettled folio`);
      }

      await client.query(`DELETE FROM rooms WHERE room_number = $1`, [row.room_number]);
      await this.logSyncAudit(client, 'rooms', row.room_number as string, 'DELETE', {
        roomNumber: row.room_number,
      });
      return row.room_number as string;
    });

    this.broadcaster?.broadcast(
      'room_updated',
      { action: 'deleted', roomNumber: removedRoomNum },
      { entityId: removedRoomNum, originTerminalId }
    );
    return { deleted: removedRoomNum };
  }

  async checkInRoom(
    roomNumber: string,
    guest: GuestDto,
    season = 'standard',
    originTerminalId?: string,
    options?: { initialDeposit?: number; paymentMethod?: string }
  ): Promise<{ room: RoomDto; folio: FolioDto }> {
    if (!guest?.name?.trim()) {
      throw new ValidationError('Guest name is required for check-in');
    }

    const result = await withTransaction(this.pool, async (client) => {
      const roomRes = await client.query(
        `SELECT * FROM rooms WHERE room_number = $1 FOR UPDATE`,
        [roomNumber.trim()]
      );
      if (roomRes.rows.length === 0) {
        throw new NotFoundError(`Room ${roomNumber} not found`);
      }

      const roomRow = roomRes.rows[0];
      if (roomRow.status === 'occupied') {
        throw new ConflictError(
          `Room ${roomNumber} is already occupied by another terminal. Double-booking prevented.`
        );
      }

      // Check for a confirmed reservation on this room BEFORE inserting folio to carry over its deposit without double-counting
      const reservationRes = await client.query<{
        reservation_id: string;
        deposit_amount: string | number | null;
        quoted_nightly_rate: string | number | null;
      }>(
        `SELECT reservation_id, deposit_amount, quoted_nightly_rate
         FROM reservations
         WHERE room_number = $1 AND status = 'confirmed'
         ORDER BY created_at DESC
         LIMIT 1
         FOR UPDATE`,
        [roomNumber.trim()]
      );
      const dbReservationRow = reservationRes.rows[0];
      const dbReservationDeposit = dbReservationRow
        ? Math.max(0, Number(dbReservationRow.deposit_amount ?? 0))
        : 0;
      const fallbackGuestDeposit = Math.max(0, Number(guest.depositAmount ?? 0));
      const carriedReservationDeposit =
        dbReservationDeposit > 0
          ? dbReservationDeposit
          : roomRow.status === 'reserved'
            ? fallbackGuestDeposit
            : fallbackGuestDeposit;

      // Resolve effective booking nightly rate: preserve reservation quote first, else centralized override, else room rate
      const pricingRes = await client.query<{
        default_rate: string | number;
        has_override: boolean;
      }>(
        `SELECT default_rate, has_override FROM room_type_pricing WHERE room_type = $1::room_category_type`,
        [roomRow.room_type]
      );
      const pricingRow = pricingRes.rows[0];
      const resQuotedRate = dbReservationRow?.quoted_nightly_rate
        ? Number(dbReservationRow.quoted_nightly_rate)
        : Number(guest.quotedNightlyRate ?? 0);
      const effectiveBookingNightlyRate =
        resQuotedRate > 0
          ? resQuotedRate
          : pricingRow?.has_override
            ? Number(pricingRow.default_rate)
            : Number(roomRow.nightly_rate);

      const rawInitialDeposit = Number(options?.initialDeposit ?? 0);
      const initialDeposit =
        Number.isFinite(rawInitialDeposit) && rawInitialDeposit > 0 ? rawInitialDeposit : 0;
      const depositMethod = options?.paymentMethod?.trim() || 'Cash USD';

      // Insert guest record
      const guestInsert = await client.query<{ guest_id: string }>(
        `INSERT INTO guests (full_name, phone, passport_id, check_in_time, notes)
         VALUES ($1, $2, $3, $4, $5)
         RETURNING guest_id`,
        [
          guest.name.trim(),
          guest.phone ?? null,
          guest.idNumber ?? null,
          guest.checkInDate || new Date().toISOString(),
          guest.notes ?? null,
        ]
      );

      // Update room atomically
      const normalizedGuest: GuestDto = {
        ...guest,
        depositAmount: carriedReservationDeposit + initialDeposit,
      };
      const updatedRoomRes = await client.query(
        `UPDATE rooms
         SET status = 'occupied', guest_json = $1::jsonb, orders_json = '[]'::jsonb, updated_at = NOW()
         WHERE room_number = $2
         RETURNING *`,
        [JSON.stringify(normalizedGuest), roomNumber.trim()]
      );

      // Build and save synchronized Folio with active campaigns & upfront deposits
      const nowIso = new Date().toISOString();
      const folioId = `fol_${roomNumber.trim()}_${Date.now()}`;
      const invoiceNumber = `INV-${roomNumber.trim()}-${Date.now().toString().slice(-6)}`;
      const campaigns = await this.getCampaignsWithClient(client);

      const initialTransactions: FolioTransactionDto[] = [];
      if (carriedReservationDeposit > 0) {
        initialTransactions.push({
          id: `tx_res_dep_${Date.now()}`,
          folioId,
          title: 'Reservation Advance Deposit Carried Over',
          titleAr: 'ترحيل عربون الحجز المسبق',
          category: 'payment',
          amount: carriedReservationDeposit,
          paymentMethod: 'Advance Deposit',
          timestamp: nowIso,
          notes: dbReservationRow
            ? `Carried over from reservation ${dbReservationRow.reservation_id}`
            : 'Carried over from reservation',
        });
      }
      if (initialDeposit > 0) {
        initialTransactions.push({
          id: `tx_checkin_dep_${Date.now() + 1}`,
          folioId,
          title: `Check-In Advance Deposit (${depositMethod})`,
          titleAr: `عربون / دفعة مقدمة عند تسجيل الدخول (${depositMethod})`,
          category: 'payment',
          amount: initialDeposit,
          paymentMethod: depositMethod,
          timestamp: nowIso,
          notes: 'Collected at check-in',
        });
      }

      const totalPaidAtCheckIn = carriedReservationDeposit + initialDeposit;
      const resolvedPaymentMethod =
        initialDeposit > 0
          ? depositMethod
          : carriedReservationDeposit > 0
            ? 'Cash USD'
            : null;

      const rawFolio: FolioDto = {
        id: folioId,
        roomNumber: roomNumber.trim(),
        guestId: guest.idNumber ?? null,
        guestName: guest.name.trim(),
        guestPhone: guest.phone ?? null,
        checkInDate: guest.checkInDate || nowIso,
        expectedCheckOutDate: null,
        actualCheckOutDate: null,
        nightlyRate: effectiveBookingNightlyRate,
        season,
        discountAmount: 0,
        discountPercentage: 0,
        extraChargePercentage: 0,
        extraChargeReason: null,
        campaignDiscountAmount: 0,
        campaignSurchargeAmount: 0,
        appliedCampaignTitle: null,
        taxRate: 0.05,
        serviceChargeRate: 0.05,
        paidAmount: totalPaidAtCheckIn,
        isSettled: false,
        paymentMethod: resolvedPaymentMethod,
        invoiceNumber,
        transactions: initialTransactions,
        createdAt: nowIso,
        settledAt: null,
      };

      const syncedFolio = applyCampaignsToFolioDto(rawFolio, campaigns);
      const totals = computeFolioTotals(syncedFolio);
      const paidStatus =
        totalPaidAtCheckIn <= 0
          ? 'unpaid'
          : totals.balanceDue <= 0.01
            ? 'paid'
            : 'partially_paid';

      await client.query(
        `INSERT INTO folios (
           client_id, room_number, guest_id, guest_external_id, guest_name, guest_phone,
           check_in_date, nightly_rate, season, total_stay_charge, total_services_charge,
           campaign_discount_amount, campaign_surcharge_amount, applied_campaign_title,
           tax_amount, service_charge_amount, paid_amount, payment_method, invoice_number,
           transactions_json, is_settled, paid_status
         ) VALUES (
           $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, 0,
           $11, $12, $13, $14, $15, $16, $17::payment_method_type, $18,
           $19::jsonb, FALSE, $20::payment_status_type
         )`,
        [
          syncedFolio.id,
          syncedFolio.roomNumber,
          guestInsert.rows[0]?.guest_id ?? null,
          syncedFolio.guestId,
          syncedFolio.guestName,
          syncedFolio.guestPhone,
          syncedFolio.checkInDate,
          syncedFolio.nightlyRate,
          syncedFolio.season,
          totals.stayTotal,
          syncedFolio.campaignDiscountAmount,
          syncedFolio.campaignSurchargeAmount,
          syncedFolio.appliedCampaignTitle,
          totals.taxAmount,
          totals.serviceChargeAmount,
          syncedFolio.paidAmount,
          resolvedPaymentMethod ? toPgPaymentMethod(resolvedPaymentMethod) : null,
          syncedFolio.invoiceNumber,
          JSON.stringify(syncedFolio.transactions),
          paidStatus,
        ]
      );

      // Mark matching confirmed reservation checked_in if any
      await client.query(
        `UPDATE reservations SET status = 'checked_in', updated_at = NOW()
         WHERE room_number = $1 AND status = 'confirmed'`,
        [roomNumber.trim()]
      );

      const mappedRoom = this.mapRoomRow(updatedRoomRes.rows[0]);
      await this.logSyncAudit(client, 'rooms', mappedRoom.roomNumber, 'UPDATE', {
        action: 'check_in',
        folioId: syncedFolio.id,
        initialDeposit,
        carriedReservationDeposit,
      });

      return { room: mappedRoom, folio: syncedFolio };
    });

    this.broadcaster?.broadcast('room_updated', result.room, {
      entityId: result.room.roomNumber,
      originTerminalId,
    });
    this.broadcaster?.broadcast('folio_updated', result.folio, {
      entityId: result.folio.roomNumber,
      originTerminalId,
    });
    return result;
  }

  async reserveRoom(
    roomNumber: string,
    guest: GuestDto,
    originTerminalId?: string,
    options?: { depositAmount?: number }
  ): Promise<RoomDto> {
    if (!guest?.name?.trim()) {
      throw new ValidationError('Guest name is required to reserve room');
    }

    const updatedRoom = await withTransaction(this.pool, async (client) => {
      const roomRes = await client.query(
        `SELECT * FROM rooms WHERE room_number = $1 FOR UPDATE`,
        [roomNumber.trim()]
      );
      if (roomRes.rows.length === 0) {
        throw new NotFoundError(`Room ${roomNumber} not found`);
      }

      const currentStatus = roomRes.rows[0].status;
      if (currentStatus === 'occupied' || currentStatus === 'reserved') {
        throw new ConflictError(
          `Room ${roomNumber} is currently ${toDartRoomStatus(currentStatus)} and cannot be reserved`
        );
      }

      const pricingRes = await client.query<{
        default_rate: string | number;
        has_override: boolean;
      }>(
        `SELECT default_rate, has_override FROM room_type_pricing WHERE room_type = $1::room_category_type`,
        [roomRes.rows[0].room_type]
      );
      const pricingRow = pricingRes.rows[0];
      const quotedRate =
        guest.quotedNightlyRate && Number(guest.quotedNightlyRate) > 0
          ? Number(guest.quotedNightlyRate)
          : pricingRow?.has_override
            ? Number(pricingRow.default_rate)
            : Number(roomRes.rows[0].nightly_rate);

      const rawDeposit = Number(options?.depositAmount ?? guest.depositAmount ?? 0);
      const depositAmount = Number.isFinite(rawDeposit) && rawDeposit > 0 ? rawDeposit : 0;
      const normalizedGuest: GuestDto = {
        ...guest,
        depositAmount,
        quotedNightlyRate: quotedRate,
      };

      await client.query(
        `INSERT INTO reservations (room_number, guest_name, phone, eta, deposit_amount, quoted_nightly_rate, special_requests)
         VALUES ($1, $2, $3, $4, $5, $6, $7)`,
        [
          roomNumber.trim(),
          guest.name.trim(),
          guest.phone || 'N/A',
          guest.checkInDate || new Date().toISOString(),
          depositAmount,
          quotedRate,
          guest.notes ?? null,
        ]
      );

      const res = await client.query(
        `UPDATE rooms
         SET status = 'reserved', guest_json = $1::jsonb, orders_json = '[]'::jsonb, updated_at = NOW()
         WHERE room_number = $2
         RETURNING *`,
        [JSON.stringify(normalizedGuest), roomNumber.trim()]
      );

      const mapped = this.mapRoomRow(res.rows[0]);
      await this.logSyncAudit(client, 'reservations', mapped.roomNumber, 'INSERT', mapped);
      return mapped;
    });

    this.broadcaster?.broadcast('room_updated', updatedRoom, {
      entityId: updatedRoom.roomNumber,
      originTerminalId,
    });
    return updatedRoom;
  }

  async cancelReservation(roomNumber: string, originTerminalId?: string): Promise<RoomDto> {
    const updatedRoom = await withTransaction(this.pool, async (client) => {
      const roomRes = await client.query(
        `SELECT * FROM rooms WHERE room_number = $1 FOR UPDATE`,
        [roomNumber.trim()]
      );
      if (roomRes.rows.length === 0) {
        throw new NotFoundError(`Room ${roomNumber} not found`);
      }

      await client.query(
        `UPDATE reservations SET status = 'cancelled', updated_at = NOW()
         WHERE room_number = $1 AND status = 'confirmed'`,
        [roomNumber.trim()]
      );

      const res = await client.query(
        `UPDATE rooms
         SET status = 'available', guest_json = NULL, orders_json = '[]'::jsonb, updated_at = NOW()
         WHERE room_number = $1
         RETURNING *`,
        [roomNumber.trim()]
      );

      const mapped = this.mapRoomRow(res.rows[0]);
      await this.logSyncAudit(client, 'rooms', mapped.roomNumber, 'UPDATE', {
        action: 'cancel_reservation',
      });
      return mapped;
    });

    this.broadcaster?.broadcast('room_updated', updatedRoom, {
      entityId: updatedRoom.roomNumber,
      originTerminalId,
    });
    return updatedRoom;
  }

  async checkOutRoom(
    roomNumber: string,
    originTerminalId?: string,
    paymentMethod?: string
  ): Promise<{ room: RoomDto; folio: FolioDto | null }> {
    const result = await withTransaction(this.pool, async (client) => {
      const roomRes = await client.query(
        `SELECT * FROM rooms WHERE room_number = $1 FOR UPDATE`,
        [roomNumber.trim()]
      );
      if (roomRes.rows.length === 0) {
        throw new NotFoundError(`Room ${roomNumber} not found`);
      }

      const folioRes = await client.query(
        `SELECT * FROM folios WHERE room_number = $1 AND is_settled = FALSE FOR UPDATE`,
        [roomNumber.trim()]
      );

      let settledFolio: FolioDto | null = null;
      if (folioRes.rows.length > 0) {
        const fRow = folioRes.rows[0];
        const nowIso = new Date().toISOString();
        const existingDto = this.mapFolioRow(fRow);
        const dto: FolioDto = {
          ...existingDto,
          actualCheckOutDate: nowIso,
          isSettled: true,
          settledAt: nowIso,
        };
        const totals = computeFolioTotals(dto);
        const remainingBalance = Math.max(0, totals.grandTotal - existingDto.paidAmount);
        const settlementMethod = paymentMethod?.trim() || existingDto.paymentMethod || 'Cash USD';
        const updatedTransactions = [...existingDto.transactions];

        if (remainingBalance > 0.01) {
          updatedTransactions.push({
            id: `tx_checkout_${Date.now()}`,
            folioId: dto.id,
            title: `Checkout Final Settlement (${settlementMethod})`,
            titleAr: `تسوية الرصيد النهائي عند المغادرة (${settlementMethod})`,
            category: 'payment',
            amount: remainingBalance,
            paymentMethod: settlementMethod,
            timestamp: nowIso,
            notes:
              existingDto.paidAmount > 0
                ? 'Remaining balance settled at checkout'
                : 'Full balance settled at checkout',
          });
          dto.paidAmount = existingDto.paidAmount + remainingBalance;
        }
        dto.transactions = updatedTransactions;
        dto.paymentMethod = settlementMethod;

        await client.query(
          `UPDATE folios
           SET is_settled = TRUE, paid_status = 'paid', paid_amount = $1,
               payment_method = $2::payment_method_type,
               actual_checkout_date = $3, closed_at = $3,
               total_stay_charge = $4, total_services_charge = $5,
               tax_amount = $6, service_charge_amount = $7,
               transactions_json = $8::jsonb
           WHERE folio_id = $9`,
          [
            dto.paidAmount,
            toPgPaymentMethod(settlementMethod),
            nowIso,
            totals.stayTotal,
            totals.servicesTotal,
            totals.taxAmount,
            totals.serviceChargeAmount,
            JSON.stringify(dto.transactions),
            fRow.folio_id,
          ]
        );
        settledFolio = dto;
      }

      const updatedRoomRes = await client.query(
        `UPDATE rooms
         SET status = 'cleaning', guest_json = NULL, orders_json = '[]'::jsonb, updated_at = NOW()
         WHERE room_number = $1
         RETURNING *`,
        [roomNumber.trim()]
      );

      const mappedRoom = this.mapRoomRow(updatedRoomRes.rows[0]);
      await this.logSyncAudit(client, 'rooms', mappedRoom.roomNumber, 'UPDATE', {
        action: 'check_out',
        folioId: settledFolio?.id ?? null,
      });

      return { room: mappedRoom, folio: settledFolio };
    });

    this.broadcaster?.broadcast('room_updated', result.room, {
      entityId: result.room.roomNumber,
      originTerminalId,
    });
    if (result.folio) {
      this.broadcaster?.broadcast('folio_updated', result.folio, {
        entityId: result.folio.roomNumber,
        originTerminalId,
      });
    }
    return result;
  }

  async markRoomClean(roomNumber: string, originTerminalId?: string): Promise<RoomDto> {
    const updatedRoom = await withTransaction(this.pool, async (client) => {
      const lock = await client.query(
        `SELECT * FROM rooms WHERE room_number = $1 FOR UPDATE`,
        [roomNumber.trim()]
      );
      if (lock.rows.length === 0) {
        throw new NotFoundError(`Room ${roomNumber} not found`);
      }

      const res = await client.query(
        `UPDATE rooms
         SET status = 'available', guest_json = NULL, orders_json = '[]'::jsonb, updated_at = NOW()
         WHERE room_number = $1
         RETURNING *`,
        [roomNumber.trim()]
      );
      return this.mapRoomRow(res.rows[0]);
    });

    this.broadcaster?.broadcast('room_updated', updatedRoom, {
      entityId: updatedRoom.roomNumber,
      originTerminalId,
    });
    return updatedRoom;
  }

  // =========================================================================
  // KDS & ROOM ORDER ATOMIC SYNCHRONIZATION
  // =========================================================================
  async placeKdsOrder(
    params: {
      id?: string;
      roomNumber: string;
      item: OrderItemDto;
      notes?: string | null;
    },
    originTerminalId?: string
  ): Promise<{ kitchenOrder: KitchenOrderDto; room: RoomDto | null; folio: FolioDto | null }> {
    const result = await withTransaction(this.pool, async (client) => {
      const roomNum = params.roomNumber.trim();
      const kdsId = params.id || `kds_${Date.now()}`;
      const nowIso = params.item.timestamp || new Date().toISOString();

      await client.query(
        `INSERT INTO service_orders (client_id, room_number, category, item_name, item_name_ar, unit_price, quantity, order_status, kitchen_notes, ordered_at)
         VALUES ($1, $2, $3::order_category_type, $4, $5, $6, $7, 'pending', $8, $9)
         ON CONFLICT (client_id) DO NOTHING`,
        [
          kdsId,
          roomNum,
          toPgOrderCategory(params.item.category),
          params.item.title,
          params.item.titleAr ?? null,
          params.item.unitPrice,
          params.item.quantity,
          params.notes ?? params.item.notes ?? null,
          nowIso,
        ]
      );

      const kitchenOrder: KitchenOrderDto = {
        id: kdsId,
        roomNumber: roomNum,
        itemName: params.item.title,
        itemNameAr: params.item.titleAr ?? null,
        category: params.item.category,
        unitPrice: params.item.unitPrice,
        quantity: params.item.quantity,
        status: 'pending',
        timestamp: nowIso,
        notes: params.notes ?? params.item.notes ?? null,
      };

      const { room, folio } = await this.appendOrderToRoomAndFolioTx(client, roomNum, params.item);
      await this.logSyncAudit(client, 'service_orders', kdsId, 'INSERT', kitchenOrder);

      return { kitchenOrder, room, folio };
    });

    this.broadcaster?.broadcast('kds_order_updated', result.kitchenOrder, {
      entityId: result.kitchenOrder.id,
      originTerminalId,
    });
    if (result.room) {
      this.broadcaster?.broadcast('room_updated', result.room, {
        entityId: result.room.roomNumber,
        originTerminalId,
      });
    }
    if (result.folio) {
      this.broadcaster?.broadcast('folio_updated', result.folio, {
        entityId: result.folio.roomNumber,
        originTerminalId,
      });
    }

    return result;
  }

  async addRoomOrder(
    roomNumber: string,
    item: OrderItemDto,
    originTerminalId?: string
  ): Promise<{ room: RoomDto | null; folio: FolioDto | null }> {
    const result = await withTransaction(this.pool, async (client) => {
      return this.appendOrderToRoomAndFolioTx(client, roomNumber.trim(), item);
    });

    if (result.room) {
      this.broadcaster?.broadcast('room_updated', result.room, {
        entityId: result.room.roomNumber,
        originTerminalId,
      });
    }
    if (result.folio) {
      this.broadcaster?.broadcast('folio_updated', result.folio, {
        entityId: result.folio.roomNumber,
        originTerminalId,
      });
    }
    return result;
  }

  private async appendOrderToRoomAndFolioTx(
    client: DbClientLike,
    roomNumber: string,
    item: OrderItemDto
  ): Promise<{ room: RoomDto | null; folio: FolioDto | null }> {
    const roomRes = await client.query(
      `SELECT * FROM rooms WHERE room_number = $1 FOR UPDATE`,
      [roomNumber]
    );
    if (roomRes.rows.length === 0) {
      return { room: null, folio: null };
    }

    const room = this.mapRoomRow(roomRes.rows[0]);
    const orders = [...room.orders, item];
    const updatedRoomRes = await client.query(
      `UPDATE rooms SET orders_json = $1::jsonb, updated_at = NOW() WHERE room_number = $2 RETURNING *`,
      [JSON.stringify(orders), roomNumber]
    );
    const updatedRoom = this.mapRoomRow(updatedRoomRes.rows[0]);

    const folioRes = await client.query(
      `SELECT * FROM folios WHERE room_number = $1 AND is_settled = FALSE FOR UPDATE`,
      [roomNumber]
    );

    let updatedFolio: FolioDto | null = null;
    if (folioRes.rows.length > 0) {
      const fRow = folioRes.rows[0];
      const folioDto = this.mapFolioRow(fRow);
      const txCat =
        item.category === 'food' || item.category === 'drink' ? 'foodBeverage' : 'extraFee';
      const newTx: FolioTransactionDto = {
        id: `tx_order_${item.id}`,
        folioId: folioDto.id,
        title: item.title,
        titleAr: item.titleAr ?? null,
        category: txCat,
        amount: item.unitPrice * item.quantity,
        timestamp: item.timestamp,
        notes: item.notes ?? null,
      };
      const campaigns = await this.getCampaignsWithClient(client);
      const synced = applyCampaignsToFolioDto(
        { ...folioDto, transactions: [...folioDto.transactions, newTx] },
        campaigns
      );
      const totals = computeFolioTotals(synced);

      await client.query(
        `UPDATE folios
         SET transactions_json = $1::jsonb,
             total_stay_charge = $2,
             total_services_charge = $3,
             campaign_discount_amount = $4,
             campaign_surcharge_amount = $5,
             applied_campaign_title = $6,
             tax_amount = $7,
             service_charge_amount = $8
         WHERE folio_id = $9`,
        [
          JSON.stringify(synced.transactions),
          totals.stayTotal,
          totals.servicesTotal,
          synced.campaignDiscountAmount,
          synced.campaignSurchargeAmount,
          synced.appliedCampaignTitle,
          totals.taxAmount,
          totals.serviceChargeAmount,
          fRow.folio_id,
        ]
      );
      updatedFolio = synced;
    }

      return { room: updatedRoom, folio: updatedFolio };
  }

  // =========================================================================
  // POS BRIDGE (IN-HOTEL RESTAURANT ROOM LOOKUP & IDEMPOTENT FOLIO CHARGE)
  // =========================================================================
  async getRoomsForPosBridge(statusFilter = 'occupied'): Promise<
    Array<{
      roomNumber: string;
      floor: number;
      bedCount: number;
      roomType: string;
      status: string;
      nightlyRate: number;
      guestName: string | null;
      guestPhone: string | null;
    }>
  > {
    const normalized = statusFilter.trim().toLowerCase();
    const res =
      normalized === 'all'
        ? await this.pool.query(
            `SELECT * FROM rooms ORDER BY (NULLIF(regexp_replace(room_number, '[^0-9]', '', 'g'), '')::int), room_number`
          )
        : await this.pool.query(
            `SELECT * FROM rooms WHERE status = $1::room_status_type ORDER BY (NULLIF(regexp_replace(room_number, '[^0-9]', '', 'g'), '')::int), room_number`,
            [toPgRoomStatus(normalized)]
          );

    return res.rows.map((r) => {
      const mapped = this.mapRoomRow(r);
      return {
        roomNumber: mapped.roomNumber,
        floor: mapped.floor,
        bedCount: mapped.bedCount,
        roomType: mapped.type,
        status: mapped.status,
        nightlyRate: mapped.nightlyRate,
        guestName: mapped.guest?.name ?? null,
        guestPhone: mapped.guest?.phone ?? null,
      };
    });
  }

  async applyPosRoomCharge(
    roomNumber: string,
    params: {
      chargeRef: string;
      orderId?: string | null;
      tableNumber?: number | null;
      totalAmount: number;
      title?: string | null;
      titleAr?: string | null;
      notes?: string | null;
      branchCode?: string | null;
    },
    originTerminalId?: string
  ): Promise<{
    alreadyCharged: boolean;
    room: RoomDto;
    folio: FolioDto;
  }> {
    const cleanRoomNumber = roomNumber.trim();
    const chargeRef = params.chargeRef?.trim();
    const totalAmount = Number(params.totalAmount);

    if (!cleanRoomNumber) {
      throw new ValidationError('roomNumber is required');
    }
    if (!chargeRef) {
      throw new ValidationError('chargeRef is required for idempotent room charging');
    }
    if (!Number.isFinite(totalAmount) || totalAmount <= 0) {
      throw new ValidationError('totalAmount must be greater than zero');
    }

    const txId = `tx_pos_${chargeRef}`;
    const orderItemId = `pos_${chargeRef}`;

    const result = await withTransaction(this.pool, async (client) => {
      const roomRes = await client.query(
        `SELECT * FROM rooms WHERE room_number = $1 FOR UPDATE`,
        [cleanRoomNumber]
      );
      if (roomRes.rows.length === 0) {
        throw new NotFoundError(`Room ${cleanRoomNumber} not found`);
      }

      const roomRow = roomRes.rows[0];
      if (roomRow.status !== 'occupied') {
        throw new ConflictError(
          `Room ${cleanRoomNumber} is currently ${toDartRoomStatus(roomRow.status)} and cannot accept POS room charges.`
        );
      }

      const folioRes = await client.query(
        `SELECT * FROM folios WHERE room_number = $1 AND is_settled = FALSE FOR UPDATE`,
        [cleanRoomNumber]
      );
      if (folioRes.rows.length === 0) {
        throw new ConflictError(
          `No active unsettled folio found for Room ${cleanRoomNumber}.`
        );
      }

      const existingRoom = this.mapRoomRow(roomRow);
      const existingFolio = this.mapFolioRow(folioRes.rows[0]);

      // Idempotency guard: if chargeRef was already posted, return existing state cleanly
      if (
        existingFolio.transactions.some((t) => t.id === txId) ||
        existingRoom.orders.some((o) => o.id === orderItemId)
      ) {
        return {
          alreadyCharged: true,
          room: existingRoom,
          folio: existingFolio,
        };
      }

      const nowIso = new Date().toISOString();
      const tableSuffix = params.tableNumber ? ` (Table ${params.tableNumber})` : '';
      const tableSuffixAr = params.tableNumber ? ` (طاولة ${params.tableNumber})` : '';
      const title =
        params.title?.trim() || `Hotel Restaurant Charge${tableSuffix}`;
      const titleAr =
        params.titleAr?.trim() || `فاتورة مطعم الفندق${tableSuffixAr}`;

      const posOrderItem: OrderItemDto = {
        id: orderItemId,
        title,
        titleAr,
        category: 'food',
        unitPrice: totalAmount,
        quantity: 1,
        timestamp: nowIso,
        notes: params.notes ?? `POS Charge Ref: ${chargeRef}`,
      };

      const nextOrders = [...existingRoom.orders, posOrderItem];
      const updatedRoomRes = await client.query(
        `UPDATE rooms SET orders_json = $1::jsonb, updated_at = NOW() WHERE room_number = $2 RETURNING *`,
        [JSON.stringify(nextOrders), cleanRoomNumber]
      );
      const updatedRoom = this.mapRoomRow(updatedRoomRes.rows[0]);

      const newTx: FolioTransactionDto = {
        id: txId,
        folioId: existingFolio.id,
        title,
        titleAr,
        category: 'foodBeverage',
        amount: totalAmount,
        timestamp: nowIso,
        notes: params.notes ?? `POS Order ${params.orderId ?? chargeRef}`,
      };

      const campaigns = await this.getCampaignsWithClient(client);
      const syncedFolio = applyCampaignsToFolioDto(
        {
          ...existingFolio,
          transactions: [...existingFolio.transactions, newTx],
        },
        campaigns
      );
      const totals = computeFolioTotals(syncedFolio);
      const nextPaidStatus =
        syncedFolio.paidAmount <= 0
          ? 'unpaid'
          : totals.balanceDue <= 0.01
            ? 'paid'
            : 'partially_paid';

      await client.query(
        `UPDATE folios
         SET transactions_json = $1::jsonb,
             total_stay_charge = $2,
             total_services_charge = $3,
             campaign_discount_amount = $4,
             campaign_surcharge_amount = $5,
             applied_campaign_title = $6,
             tax_amount = $7,
             service_charge_amount = $8,
             paid_status = $9::payment_status_type
         WHERE folio_id = $10`,
        [
          JSON.stringify(syncedFolio.transactions),
          totals.stayTotal,
          totals.servicesTotal,
          syncedFolio.campaignDiscountAmount,
          syncedFolio.campaignSurchargeAmount,
          syncedFolio.appliedCampaignTitle,
          totals.taxAmount,
          totals.serviceChargeAmount,
          nextPaidStatus,
          folioRes.rows[0].folio_id,
        ]
      );

      await this.logSyncAudit(client, 'folios', syncedFolio.id, 'UPDATE', {
        action: 'pos_room_charge',
        chargeRef,
        roomNumber: cleanRoomNumber,
        amount: totalAmount,
        branchCode: params.branchCode ?? null,
      });

      return {
        alreadyCharged: false,
        room: updatedRoom,
        folio: syncedFolio,
      };
    });

    if (!result.alreadyCharged) {
      this.broadcaster?.broadcast('room_updated', result.room, {
        entityId: result.room.roomNumber,
        originTerminalId,
      });
      this.broadcaster?.broadcast('folio_updated', result.folio, {
        entityId: result.folio.roomNumber,
        originTerminalId,
      });
    }

    return result;
  }

  async updateRoomOrderQuantity(
    roomNumber: string,
    orderId: string,
    quantity: number,
    originTerminalId?: string
  ): Promise<{ room: RoomDto; folio: FolioDto | null }> {
    if (quantity <= 0) {
      return this.removeRoomOrder(roomNumber, orderId, originTerminalId);
    }

    const result = await withTransaction(this.pool, async (client) => {
      const roomRes = await client.query(
        `SELECT * FROM rooms WHERE room_number = $1 FOR UPDATE`,
        [roomNumber.trim()]
      );
      if (roomRes.rows.length === 0) {
        throw new NotFoundError(`Room ${roomNumber} not found`);
      }

      const room = this.mapRoomRow(roomRes.rows[0]);
      let updatedOrder: OrderItemDto | null = null;
      const updatedOrders = room.orders.map((o) => {
        if (o.id === orderId) {
          updatedOrder = { ...o, quantity };
          return updatedOrder;
        }
        return o;
      });
      if (!updatedOrder) {
        throw new NotFoundError(`Order ${orderId} not found in room ${roomNumber}`);
      }

      const savedRoomRes = await client.query(
        `UPDATE rooms SET orders_json = $1::jsonb, updated_at = NOW() WHERE room_number = $2 RETURNING *`,
        [JSON.stringify(updatedOrders), roomNumber.trim()]
      );
      const savedRoom = this.mapRoomRow(savedRoomRes.rows[0]);

      const folioRes = await client.query(
        `SELECT * FROM folios WHERE room_number = $1 AND is_settled = FALSE FOR UPDATE`,
        [roomNumber.trim()]
      );
      let savedFolio: FolioDto | null = null;
      if (folioRes.rows.length > 0) {
        const fRow = folioRes.rows[0];
        const folio = this.mapFolioRow(fRow);
        const orderRef = updatedOrder as OrderItemDto;
        const nextTotal = orderRef.unitPrice * quantity;
        const updatedTx = folio.transactions.map((t) =>
          t.id === `tx_order_${orderId}` || t.id === `tx_${orderId}` ? { ...t, amount: nextTotal } : t
        );
        const campaigns = await this.getCampaignsWithClient(client);
        savedFolio = applyCampaignsToFolioDto({ ...folio, transactions: updatedTx }, campaigns);
        const totals = computeFolioTotals(savedFolio);

        await client.query(
          `UPDATE folios
           SET transactions_json = $1::jsonb,
               total_stay_charge = $2,
               total_services_charge = $3,
               campaign_discount_amount = $4,
               campaign_surcharge_amount = $5,
               applied_campaign_title = $6,
               tax_amount = $7,
               service_charge_amount = $8
           WHERE folio_id = $9`,
          [
            JSON.stringify(savedFolio.transactions),
            totals.stayTotal,
            totals.servicesTotal,
            savedFolio.campaignDiscountAmount,
            savedFolio.campaignSurchargeAmount,
            savedFolio.appliedCampaignTitle,
            totals.taxAmount,
            totals.serviceChargeAmount,
            fRow.folio_id,
          ]
        );
      }

      return { room: savedRoom, folio: savedFolio };
    });

    this.broadcaster?.broadcast('room_updated', result.room, {
      entityId: result.room.roomNumber,
      originTerminalId,
    });
    if (result.folio) {
      this.broadcaster?.broadcast('folio_updated', result.folio, {
        entityId: result.folio.roomNumber,
        originTerminalId,
      });
    }
    return result;
  }

  async removeRoomOrder(
    roomNumber: string,
    orderId: string,
    originTerminalId?: string
  ): Promise<{ room: RoomDto; folio: FolioDto | null }> {
    const result = await withTransaction(this.pool, async (client) => {
      const roomRes = await client.query(
        `SELECT * FROM rooms WHERE room_number = $1 FOR UPDATE`,
        [roomNumber.trim()]
      );
      if (roomRes.rows.length === 0) {
        throw new NotFoundError(`Room ${roomNumber} not found`);
      }

      const room = this.mapRoomRow(roomRes.rows[0]);
      const updatedOrders = room.orders.filter((o) => o.id !== orderId);
      const savedRoomRes = await client.query(
        `UPDATE rooms SET orders_json = $1::jsonb, updated_at = NOW() WHERE room_number = $2 RETURNING *`,
        [JSON.stringify(updatedOrders), roomNumber.trim()]
      );
      const savedRoom = this.mapRoomRow(savedRoomRes.rows[0]);

      const folioRes = await client.query(
        `SELECT * FROM folios WHERE room_number = $1 AND is_settled = FALSE FOR UPDATE`,
        [roomNumber.trim()]
      );
      let savedFolio: FolioDto | null = null;
      if (folioRes.rows.length > 0) {
        const fRow = folioRes.rows[0];
        const folio = this.mapFolioRow(fRow);
        const updatedTx = folio.transactions.filter(
          (t) => t.id !== `tx_order_${orderId}` && t.id !== `tx_${orderId}`
        );
        const campaigns = await this.getCampaignsWithClient(client);
        savedFolio = applyCampaignsToFolioDto({ ...folio, transactions: updatedTx }, campaigns);
        const totals = computeFolioTotals(savedFolio);

        await client.query(
          `UPDATE folios
           SET transactions_json = $1::jsonb,
               total_stay_charge = $2,
               total_services_charge = $3,
               campaign_discount_amount = $4,
               campaign_surcharge_amount = $5,
               applied_campaign_title = $6,
               tax_amount = $7,
               service_charge_amount = $8
           WHERE folio_id = $9`,
          [
            JSON.stringify(savedFolio.transactions),
            totals.stayTotal,
            totals.servicesTotal,
            savedFolio.campaignDiscountAmount,
            savedFolio.campaignSurchargeAmount,
            savedFolio.appliedCampaignTitle,
            totals.taxAmount,
            totals.serviceChargeAmount,
            fRow.folio_id,
          ]
        );
      }

      return { room: savedRoom, folio: savedFolio };
    });

    this.broadcaster?.broadcast('room_updated', result.room, {
      entityId: result.room.roomNumber,
      originTerminalId,
    });
    if (result.folio) {
      this.broadcaster?.broadcast('folio_updated', result.folio, {
        entityId: result.folio.roomNumber,
        originTerminalId,
      });
    }
    return result;
  }

  async updateKdsOrderStatus(
    orderId: string,
    status: string,
    originTerminalId?: string
  ): Promise<{ id: string; status: string; roomNumber: string }> {
    const updated = await withTransaction(this.pool, async (client) => {
      const res = await client.query(
        `UPDATE service_orders
         SET order_status = $1::order_status_type,
             delivered_at = CASE WHEN $1 = 'delivered' THEN NOW() ELSE delivered_at END
         WHERE client_id = $2 OR order_id::text = $2
         RETURNING client_id, order_id, order_status, room_number`,
        [status, orderId]
      );
      if (res.rows.length === 0) {
        throw new NotFoundError(`Kitchen order ${orderId} not found`);
      }
      const r = res.rows[0];
      return {
        id: (r.client_id as string) || (r.order_id as string),
        status: r.order_status as string,
        roomNumber: r.room_number as string,
      };
    });

    this.broadcaster?.broadcast('kds_order_updated', updated, {
      entityId: updated.id,
      originTerminalId,
    });
    return updated;
  }

  // =========================================================================
  // TRANSPORTATION BOOKING
  // =========================================================================
  async bookTransportation(
    trip: TransportationTripDto,
    originTerminalId?: string
  ): Promise<{ trip: TransportationTripDto; folio: FolioDto | null }> {
    const result = await withTransaction(this.pool, async (client) => {
      await client.query(
        `INSERT INTO transportation_logs (client_id, room_number, guest_name, driver_name, driver_phone, vehicle_plate, route, route_ar, cost, paid_by_room, scheduled_time, notes)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
         ON CONFLICT (client_id) DO NOTHING`,
        [
          trip.id,
          trip.roomNumber,
          trip.guestName ?? null,
          trip.driverName,
          trip.driverPhone ?? null,
          trip.vehiclePlate,
          trip.route,
          trip.routeAr ?? null,
          trip.cost,
          trip.paidByRoom,
          trip.timestamp,
          trip.notes ?? null,
        ]
      );

      let updatedFolio: FolioDto | null = null;
      if (trip.paidByRoom && trip.roomNumber) {
        const roomRes = await client.query(
          `SELECT * FROM rooms WHERE room_number = $1 FOR UPDATE`,
          [trip.roomNumber.trim()]
        );
        if (roomRes.rows.length > 0 && roomRes.rows[0].status === 'occupied') {
          const room = this.mapRoomRow(roomRes.rows[0]);
          const orderItem: OrderItemDto = {
            id: `trans_${trip.id}`,
            title: `Transportation: ${trip.route}`,
            titleAr: trip.routeAr ? `خدمة نقل: ${trip.routeAr}` : null,
            category: 'service',
            unitPrice: trip.cost,
            quantity: 1,
            timestamp: trip.timestamp,
          };
          await client.query(
            `UPDATE rooms SET orders_json = $1::jsonb, updated_at = NOW() WHERE room_number = $2`,
            [JSON.stringify([...room.orders, orderItem]), trip.roomNumber.trim()]
          );

          const folioRes = await client.query(
            `SELECT * FROM folios WHERE room_number = $1 AND is_settled = FALSE FOR UPDATE`,
            [trip.roomNumber.trim()]
          );
          if (folioRes.rows.length > 0) {
            const fRow = folioRes.rows[0];
            const folio = this.mapFolioRow(fRow);
            const tx: FolioTransactionDto = {
              id: `tx_trans_${trip.id}`,
              folioId: folio.id,
              title: `Transportation: ${trip.route}`,
              titleAr: trip.routeAr ? `خدمة نقل: ${trip.routeAr}` : null,
              category: 'transportation',
              amount: trip.cost,
              timestamp: trip.timestamp,
              notes: trip.notes ?? null,
            };
            const campaigns = await this.getCampaignsWithClient(client);
            updatedFolio = applyCampaignsToFolioDto(
              { ...folio, transactions: [...folio.transactions, tx] },
              campaigns
            );
            const totals = computeFolioTotals(updatedFolio);
            await client.query(
              `UPDATE folios
               SET transactions_json = $1::jsonb,
                   total_stay_charge = $2,
                   total_services_charge = $3,
                   campaign_discount_amount = $4,
                   campaign_surcharge_amount = $5,
                   applied_campaign_title = $6,
                   tax_amount = $7,
                   service_charge_amount = $8
               WHERE folio_id = $9`,
              [
                JSON.stringify(updatedFolio.transactions),
                totals.stayTotal,
                totals.servicesTotal,
                updatedFolio.campaignDiscountAmount,
                updatedFolio.campaignSurchargeAmount,
                updatedFolio.appliedCampaignTitle,
                totals.taxAmount,
                totals.serviceChargeAmount,
                fRow.folio_id,
              ]
            );
          }
        }
      }

      return { trip, folio: updatedFolio };
    });

    if (result.folio) {
      this.broadcaster?.broadcast('folio_updated', result.folio, {
        entityId: result.folio.roomNumber,
        originTerminalId,
      });
    }
    return result;
  }

  // =========================================================================
  // FOLIO PAYMENTS, MANAGER 5%-STEP ADJUSTMENTS & SEASON OVERRIDES
  // =========================================================================
  async recordFolioPayment(
    folioId: string,
    params: { amount: number; paymentMethod: string; notes?: string | null },
    originTerminalId?: string
  ): Promise<FolioDto> {
    if (params.amount <= 0) {
      throw new ValidationError('Payment amount must be greater than zero');
    }

    const updated = await withTransaction(this.pool, async (client) => {
      const fRes = await client.query(
        `SELECT * FROM folios WHERE client_id = $1 OR folio_id::text = $1 FOR UPDATE`,
        [folioId]
      );
      if (fRes.rows.length === 0) {
        throw new NotFoundError(`Folio ${folioId} not found`);
      }

      const fRow = fRes.rows[0];
      const folio = this.mapFolioRow(fRow);
      const totals = computeFolioTotals(folio);
      const nextPaid = folio.paidAmount + params.amount;
      const isSettled = totals.grandTotal - nextPaid <= 0.01;
      const nowIso = new Date().toISOString();

      const payTx: FolioTransactionDto = {
        id: `tx_pay_${Date.now()}`,
        folioId: folio.id,
        title: `Payment Received (${params.paymentMethod})`,
        titleAr: `سداد دفعة مالية (${params.paymentMethod})`,
        category: 'payment',
        amount: params.amount,
        paymentMethod: params.paymentMethod,
        timestamp: nowIso,
        notes: params.notes ?? null,
      };
      const updatedTx = [...folio.transactions, payTx];

      const saveRes = await client.query(
        `UPDATE folios
         SET paid_amount = $1,
             is_settled = $2,
             paid_status = $3::payment_status_type,
             payment_method = $4::payment_method_type,
             closed_at = CASE WHEN $2 THEN NOW() ELSE closed_at END,
             transactions_json = $5::jsonb
         WHERE folio_id = $6
         RETURNING *`,
        [
          nextPaid,
          isSettled,
          isSettled ? 'paid' : 'partially_paid',
          toPgPaymentMethod(params.paymentMethod),
          JSON.stringify(updatedTx),
          fRow.folio_id,
        ]
      );
      return this.mapFolioRow(saveRes.rows[0]);
    });

    this.broadcaster?.broadcast('folio_updated', updated, {
      entityId: updated.roomNumber,
      originTerminalId,
    });
    return updated;
  }

  async updateFolioAdjustments(
    folioId: string,
    params: {
      discountPercentage: number;
      extraChargePercentage: number;
      extraChargeReason?: string | null;
      season?: string;
    },
    originTerminalId?: string
  ): Promise<FolioDto> {
    const updated = await withTransaction(this.pool, async (client) => {
      const fRes = await client.query(
        `SELECT * FROM folios WHERE client_id = $1 OR folio_id::text = $1 FOR UPDATE`,
        [folioId]
      );
      if (fRes.rows.length === 0) {
        throw new NotFoundError(`Folio ${folioId} not found`);
      }

      const fRow = fRes.rows[0];
      const dto: FolioDto = {
        ...this.mapFolioRow(fRow),
        discountPercentage: params.discountPercentage,
        extraChargePercentage: params.extraChargePercentage,
        extraChargeReason: params.extraChargeReason ?? null,
        season: params.season ?? (fRow.season as string) ?? 'standard',
      };
      const totals = computeFolioTotals(dto);

      const saveRes = await client.query(
        `UPDATE folios
         SET discount_percentage = $1,
             extra_charge_percentage = $2,
             extra_charge_reason = $3,
             season = $4,
             total_stay_charge = $5,
             total_services_charge = $6,
             tax_amount = $7,
             service_charge_amount = $8
         WHERE folio_id = $9
         RETURNING *`,
        [
          dto.discountPercentage,
          dto.extraChargePercentage,
          dto.extraChargeReason,
          dto.season,
          totals.stayTotal,
          totals.servicesTotal,
          totals.taxAmount,
          totals.serviceChargeAmount,
          fRow.folio_id,
        ]
      );
      return this.mapFolioRow(saveRes.rows[0]);
    });

    this.broadcaster?.broadcast('folio_updated', updated, {
      entityId: updated.roomNumber,
      originTerminalId,
    });
    return updated;
  }

  // =========================================================================
  // GLOBAL CAMPAIGNS (ATOMIC FOLIO RECALCULATION)
  // =========================================================================
  async upsertCampaign(
    campaign: GlobalCampaignDto,
    isNew: boolean,
    originTerminalId?: string
  ): Promise<{ campaign: GlobalCampaignDto; updatedFolios: FolioDto[] }> {
    const result = await withTransaction(this.pool, async (client) => {
      if (isNew) {
        await client.query(
          `INSERT INTO global_campaigns (client_id, title, title_ar, type, percentage, scope, applies_to_rooms, applies_to_dining, applies_to_transportation, start_date, end_date, is_active, created_by, description, description_ar, created_at)
           VALUES ($1, $2, $3, $4::campaign_type, $5, $6::campaign_scope_type, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16)
           ON CONFLICT (client_id) DO UPDATE SET
             title = EXCLUDED.title, title_ar = EXCLUDED.title_ar, type = EXCLUDED.type,
             percentage = EXCLUDED.percentage, scope = EXCLUDED.scope,
             applies_to_rooms = EXCLUDED.applies_to_rooms, applies_to_dining = EXCLUDED.applies_to_dining,
             applies_to_transportation = EXCLUDED.applies_to_transportation,
             start_date = EXCLUDED.start_date, end_date = EXCLUDED.end_date,
             is_active = EXCLUDED.is_active, description = EXCLUDED.description`,
          [
            campaign.id,
            campaign.title,
            campaign.titleAr ?? null,
            campaign.type,
            campaign.percentage,
            toPgCampaignScope(campaign.scope),
            campaign.appliesToRooms,
            campaign.appliesToDining,
            campaign.appliesToTransportation,
            campaign.startDate,
            campaign.endDate,
            campaign.isActive,
            campaign.createdBy,
            campaign.description ?? null,
            campaign.descriptionAr ?? null,
            campaign.createdAt,
          ]
        );
      } else {
        const upRes = await client.query(
          `UPDATE global_campaigns
           SET title = $1, title_ar = $2, type = $3::campaign_type, percentage = $4,
               scope = $5::campaign_scope_type, applies_to_rooms = $6,
               applies_to_dining = $7, applies_to_transportation = $8,
               start_date = $9, end_date = $10, is_active = $11,
               description = $12, description_ar = $13
           WHERE client_id = $14 OR campaign_id::text = $14`,
          [
            campaign.title,
            campaign.titleAr ?? null,
            campaign.type,
            campaign.percentage,
            toPgCampaignScope(campaign.scope),
            campaign.appliesToRooms,
            campaign.appliesToDining,
            campaign.appliesToTransportation,
            campaign.startDate,
            campaign.endDate,
            campaign.isActive,
            campaign.description ?? null,
            campaign.descriptionAr ?? null,
            campaign.id,
          ]
        );
        if (upRes.rowCount === 0) {
          throw new NotFoundError(`Campaign ${campaign.id} not found`);
        }
      }

      const campaigns = await this.getCampaignsWithClient(client);
      const updatedFolios = await this.recalculateActiveFolios(client, campaigns);
      return { campaign, updatedFolios };
    });

    this.broadcaster?.broadcast('campaign_updated', result.campaign, {
      entityId: result.campaign.id,
      originTerminalId,
    });
    for (const f of result.updatedFolios) {
      this.broadcaster?.broadcast('folio_updated', f, {
        entityId: f.roomNumber,
        originTerminalId,
      });
    }
    return result;
  }

  async toggleCampaign(
    campaignId: string,
    isActive: boolean,
    originTerminalId?: string
  ): Promise<{ campaign: GlobalCampaignDto; updatedFolios: FolioDto[] }> {
    const result = await withTransaction(this.pool, async (client) => {
      const res = await client.query(
        `UPDATE global_campaigns SET is_active = $1
         WHERE client_id = $2 OR campaign_id::text = $2
         RETURNING *`,
        [isActive, campaignId]
      );
      if (res.rows.length === 0) {
        throw new NotFoundError(`Campaign ${campaignId} not found`);
      }
      const campaign = this.mapCampaignRow(res.rows[0]);
      const campaigns = await this.getCampaignsWithClient(client);
      const updatedFolios = await this.recalculateActiveFolios(client, campaigns);
      return { campaign, updatedFolios };
    });

    this.broadcaster?.broadcast('campaign_updated', result.campaign, {
      entityId: campaignId,
      originTerminalId,
    });
    for (const f of result.updatedFolios) {
      this.broadcaster?.broadcast('folio_updated', f, {
        entityId: f.roomNumber,
        originTerminalId,
      });
    }
    return result;
  }

  async deleteCampaign(
    campaignId: string,
    originTerminalId?: string
  ): Promise<{ deleted: string; updatedFolios: FolioDto[] }> {
    const result = await withTransaction(this.pool, async (client) => {
      const res = await client.query(
        `DELETE FROM global_campaigns WHERE client_id = $1 OR campaign_id::text = $1`,
        [campaignId]
      );
      if (res.rowCount === 0) {
        throw new NotFoundError(`Campaign ${campaignId} not found`);
      }
      const campaigns = await this.getCampaignsWithClient(client);
      const updatedFolios = await this.recalculateActiveFolios(client, campaigns);
      return { deleted: campaignId, updatedFolios };
    });

    this.broadcaster?.broadcast(
      'campaign_updated',
      { action: 'deleted', id: campaignId },
      { entityId: campaignId, originTerminalId }
    );
    for (const f of result.updatedFolios) {
      this.broadcaster?.broadcast('folio_updated', f, {
        entityId: f.roomNumber,
        originTerminalId,
      });
    }
    return result;
  }

  // =========================================================================
  // OPERATING EXPENSES, PETTY CASH & SHIFT AUDITS
  // =========================================================================
  async recordExpense(
    expense: ExpenseItemDto,
    originTerminalId?: string
  ): Promise<ExpenseItemDto> {
    if (expense.amount <= 0) {
      throw new ValidationError('Expense amount must be positive');
    }

    await withTransaction(this.pool, async (client) => {
      await client.query(
        `INSERT INTO expenses (client_id, amount, category, payment_method, recorded_by, title, title_ar, description, shift_id, receipt_number, recorded_at)
         VALUES ($1, $2, $3::expense_category_type, $4::expense_payment_method_type, $5, $6, $7, $8, $9, $10, $11)
         ON CONFLICT (client_id) DO NOTHING`,
        [
          expense.id,
          expense.amount,
          toPgExpenseCategory(expense.category),
          toPgExpenseMethod(expense.paymentMethod),
          expense.recordedBy,
          expense.title,
          expense.titleAr ?? null,
          expense.description ?? null,
          expense.shiftId ?? null,
          expense.receiptNumber ?? null,
          expense.timestamp,
        ]
      );

      if (expense.paymentMethod === 'cash') {
        const shiftRes = await client.query(
          `SELECT * FROM accounting_audit
           WHERE ($1::varchar IS NOT NULL AND shift_id = $1) OR status = 'open'
           ORDER BY created_at DESC LIMIT 1
           FOR UPDATE`,
          [expense.shiftId ?? null]
        );
        if (shiftRes.rows.length > 0) {
          const shift = shiftRes.rows[0];
          await client.query(
            `UPDATE accounting_audit
             SET expenses = expenses + $1,
                 actual_cash_count = CASE
                   WHEN actual_cash_count IS NOT NULL THEN actual_cash_count - $1
                   ELSE NULL
                 END
             WHERE audit_id = $2`,
            [expense.amount, shift.audit_id]
          );
        }
      }
    });

    this.broadcaster?.broadcast('expense_updated', expense, {
      entityId: expense.id,
      originTerminalId,
    });
    return expense;
  }

  async deleteExpense(expenseId: string, originTerminalId?: string): Promise<{ deleted: string }> {
    await withTransaction(this.pool, async (client) => {
      const expRes = await client.query(
        `SELECT * FROM expenses WHERE client_id = $1 OR expense_id::text = $1 FOR UPDATE`,
        [expenseId]
      );
      if (expRes.rows.length === 0) {
        throw new NotFoundError(`Expense ${expenseId} not found`);
      }
      const exp = expRes.rows[0];
      await client.query(`DELETE FROM expenses WHERE expense_id = $1`, [exp.expense_id]);

      if (exp.payment_method === 'cash') {
        const shiftRes = await client.query(
          `SELECT * FROM accounting_audit
           WHERE ($1::varchar IS NOT NULL AND shift_id = $1) OR status = 'open'
           ORDER BY created_at DESC LIMIT 1
           FOR UPDATE`,
          [exp.shift_id ?? null]
        );
        if (shiftRes.rows.length > 0) {
          const shift = shiftRes.rows[0];
          await client.query(
            `UPDATE accounting_audit
             SET expenses = GREATEST(0, expenses - $1),
                 actual_cash_count = CASE
                   WHEN actual_cash_count IS NOT NULL THEN actual_cash_count + $1
                   ELSE NULL
                 END
             WHERE audit_id = $2`,
            [Number(exp.amount), shift.audit_id]
          );
        }
      }
    });

    this.broadcaster?.broadcast(
      'expense_updated',
      { action: 'deleted', id: expenseId },
      { entityId: expenseId, originTerminalId }
    );
    return { deleted: expenseId };
  }

  async recordShiftAudit(
    audit: AccountingAuditDto,
    originTerminalId?: string
  ): Promise<AccountingAuditDto> {
    await withTransaction(this.pool, async (client) => {
      await client.query(
        `INSERT INTO accounting_audit (client_id, shift_id, shift_type, cashier_id, cashier_name, opening_cash, room_revenue, restaurant_revenue, transport_revenue, laundry_revenue, expenses, cash_collected, card_collected, actual_cash_count, is_night_audit, status, created_at, notes)
         VALUES ($1, $2, $3::shift_type, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18)
         ON CONFLICT (client_id) DO NOTHING`,
        [
          audit.id,
          audit.shiftId,
          audit.shiftType,
          audit.cashierId,
          audit.cashierName,
          audit.openingCash,
          audit.roomRevenue,
          audit.restaurantRevenue,
          audit.transportRevenue,
          audit.laundryRevenue,
          audit.expenses,
          audit.cashCollected,
          audit.cardCollected,
          audit.actualCashCount ?? null,
          audit.isNightAudit,
          audit.status,
          audit.timestamp,
          audit.notes ?? null,
        ]
      );
    });

    this.broadcaster?.broadcast('audit_updated', audit, {
      entityId: audit.id,
      originTerminalId,
    });
    return audit;
  }

  async closeShiftReconciliation(
    auditId: string,
    params: { actualCashCount: number; notes?: string | null },
    originTerminalId?: string
  ): Promise<{ id: string; actualCashCount: number; status: string }> {
    const result = await withTransaction(this.pool, async (client) => {
      const res = await client.query(
        `SELECT * FROM accounting_audit WHERE client_id = $1 OR audit_id::text = $1 FOR UPDATE`,
        [auditId]
      );
      if (res.rows.length === 0) {
        throw new NotFoundError(`Shift audit ${auditId} not found`);
      }
      const row = res.rows[0];
      const expectedCash =
        Number(row.opening_cash) + Number(row.cash_collected) - Number(row.expenses);
      const discrepancy = Math.abs(params.actualCashCount - expectedCash);
      const nextStatus = discrepancy <= 0.01 ? 'reconciled' : 'closed';

      await client.query(
        `UPDATE accounting_audit
         SET actual_cash_count = $1,
             status = $2,
             notes = CASE WHEN $3::text IS NOT NULL AND $3 <> '' THEN COALESCE(notes || E'\\n', '') || $3 ELSE notes END
         WHERE audit_id = $4`,
        [params.actualCashCount, nextStatus, params.notes ?? null, row.audit_id]
      );
      return { id: auditId, actualCashCount: params.actualCashCount, status: nextStatus };
    });

    this.broadcaster?.broadcast('audit_updated', result, {
      entityId: auditId,
      originTerminalId,
    });
    return result;
  }

  // =========================================================================
  // OFFLINE QUEUE BATCH REPLAY (WHEN CLIENT RECONNECTS TO LAN)
  // =========================================================================
  async replayOfflineSyncEvents(
    events: SyncEventDto[],
    originTerminalId?: string
  ): Promise<{ processed: number; failed: Array<{ id: string; error: string }> }> {
    let processed = 0;
    const failed: Array<{ id: string; error: string }> = [];

    for (const ev of events) {
      try {
        await withTransaction(this.pool, async (client) => {
          await this.logSyncAudit(client, 'sync_replay', ev.entityId, 'INSERT', ev);
        });
        processed++;
      } catch (err) {
        failed.push({
          id: ev.id,
          error: err instanceof Error ? err.message : 'Unknown error',
        });
      }
    }

    if (processed > 0) {
      this.broadcaster?.broadcast('bootstrap_synced', { replayedCount: processed }, {
        originTerminalId,
      });
    }
    return { processed, failed };
  }

  // =========================================================================
  // DYNAMIC FLOORS & BULK ROOM CREATION
  // =========================================================================
  async listFloors(): Promise<HotelFloorDto[]> {
    const res = await this.pool.query(
      `SELECT f.floor_number,
              f.label,
              f.label_ar,
              f.is_active,
              COUNT(r.room_number)::int AS total_rooms,
              COUNT(*) FILTER (WHERE r.status = 'available')::int AS empty_rooms,
              COUNT(*) FILTER (WHERE r.status = 'occupied')::int AS occupied_rooms,
              COUNT(*) FILTER (WHERE r.status = 'reserved')::int AS reserved_rooms,
              COUNT(*) FILTER (WHERE r.status IN ('cleaning', 'maintenance'))::int AS cleaning_rooms
       FROM hotel_floors f
       LEFT JOIN rooms r ON r.floor = f.floor_number
       GROUP BY f.floor_number, f.label, f.label_ar, f.is_active
       ORDER BY f.floor_number ASC`
    );

    return res.rows.map((row) => ({
      floorNumber: Number(row.floor_number),
      label: (row.label as string) || `Floor ${row.floor_number}`,
      labelAr: (row.label_ar as string | null) ?? `الطابق ${row.floor_number}`,
      isActive: row.is_active !== false,
      totalRooms: Number(row.total_rooms ?? 0),
      emptyRooms: Number(row.empty_rooms ?? 0),
      occupiedRooms: Number(row.occupied_rooms ?? 0),
      reservedRooms: Number(row.reserved_rooms ?? 0),
      cleaningRooms: Number(row.cleaning_rooms ?? 0),
    }));
  }

  async createOrExpandFloors(
    params: {
      floorNumber?: number;
      expandToFloor?: number;
      label?: string | null;
      labelAr?: string | null;
    },
    originTerminalId?: string
  ): Promise<HotelFloorDto[]> {
    const expandTo = params.expandToFloor !== undefined ? Number(params.expandToFloor) : undefined;
    const singleFloor = params.floorNumber !== undefined ? Number(params.floorNumber) : undefined;

    if (
      (expandTo === undefined || !Number.isInteger(expandTo) || expandTo < 1 || expandTo > 100) &&
      (singleFloor === undefined || !Number.isInteger(singleFloor) || singleFloor < 1 || singleFloor > 100)
    ) {
      throw new ValidationError('floorNumber or expandToFloor must be an integer between 1 and 100');
    }

    await withTransaction(this.pool, async (client) => {
      if (expandTo !== undefined && Number.isInteger(expandTo)) {
        for (let f = 1; f <= expandTo; f++) {
          await client.query(
            `INSERT INTO hotel_floors (floor_number, label, label_ar)
             VALUES ($1, $2, $3)
             ON CONFLICT (floor_number) DO NOTHING`,
            [f, `Floor ${f}`, `الطابق ${f}`]
          );
        }
      }
      if (singleFloor !== undefined && Number.isInteger(singleFloor)) {
        const label = params.label?.trim() || `Floor ${singleFloor}`;
        const labelAr = params.labelAr?.trim() || `الطابق ${singleFloor}`;
        await client.query(
          `INSERT INTO hotel_floors (floor_number, label, label_ar)
           VALUES ($1, $2, $3)
           ON CONFLICT (floor_number) DO UPDATE SET
             label = EXCLUDED.label,
             label_ar = EXCLUDED.label_ar`,
          [singleFloor, label, labelAr]
        );
      }
    });

    const floors = await this.listFloors();
    this.broadcaster?.broadcast('floors_updated', floors, { originTerminalId });
    return floors;
  }

  async deleteFloor(floorNumber: number, originTerminalId?: string): Promise<{ deletedFloor: number }> {
    const num = Number(floorNumber);
    if (!Number.isInteger(num) || num < 1) {
      throw new ValidationError('Invalid floorNumber');
    }

    await withTransaction(this.pool, async (client) => {
      const roomsOnFloor = await client.query<{ count: string }>(
        `SELECT COUNT(*)::text AS count FROM rooms WHERE floor = $1`,
        [num]
      );
      const count = Number(roomsOnFloor.rows[0]?.count ?? '0');
      if (count > 0) {
        throw new ConflictError(
          `Floor ${num} still has ${count} room(s). Move or delete those rooms first.`
        );
      }
      const del = await client.query(
        `DELETE FROM hotel_floors WHERE floor_number = $1 RETURNING floor_number`,
        [num]
      );
      if (del.rows.length === 0) {
        throw new NotFoundError(`Floor ${num} not found`);
      }
    });

    const floors = await this.listFloors();
    this.broadcaster?.broadcast('floors_updated', floors, { originTerminalId });
    return { deletedFloor: num };
  }

  async bulkCreateRooms(
    input: BulkCreateRoomsInput,
    originTerminalId?: string
  ): Promise<BulkCreateRoomsResult> {
    const floorNum = Number(input.floor);
    const start = Number(input.startNumber);
    const end = Number(input.endNumber);
    const bedCount = Number(input.bedCount || 1);
    const prefix = (input.prefix ?? '').trim();
    const padding = Math.max(0, Math.min(6, Number(input.padding ?? 0)));
    const skipDuplicates = Boolean(input.skipDuplicates);

    if (!Number.isInteger(floorNum) || floorNum < 1 || floorNum > 100) {
      throw new ValidationError('Floor must be an integer between 1 and 100');
    }
    if (!Number.isInteger(start) || !Number.isInteger(end) || start < 0 || end < start) {
      throw new ValidationError('Invalid room number range: startNumber must be <= endNumber');
    }
    if (end - start + 1 > 200) {
      throw new ValidationError('Bulk room batch cannot exceed 200 rooms per request');
    }
    if (!Number.isInteger(bedCount) || bedCount < 1 || bedCount > 20) {
      throw new ValidationError('Bed capacity must be between 1 and 20');
    }

    const candidates: string[] = [];
    const seen = new Set<string>();
    for (let n = start; n <= end; n++) {
      const formattedNum = padding > 0 ? String(n).padStart(padding, '0') : String(n);
      const roomNum = `${prefix}${formattedNum}`.trim();
      if (roomNum.length > 10) {
        throw new ValidationError(`Generated room number "${roomNum}" exceeds 10 characters`);
      }
      if (!seen.has(roomNum)) {
        seen.add(roomNum);
        candidates.push(roomNum);
      }
    }

    const result = await withTransaction(this.pool, async (client) => {
      // Ensure target floor exists
      await client.query(
        `INSERT INTO hotel_floors (floor_number, label, label_ar)
         VALUES ($1, $2, $3)
         ON CONFLICT (floor_number) DO NOTHING`,
        [floorNum, `Floor ${floorNum}`, `الطابق ${floorNum}`]
      );

      // Resolve nightly rate: explicit input or centralized room_type_pricing rate
      let nightlyRate = Number(input.nightlyRate ?? 0);
      if (!Number.isFinite(nightlyRate) || nightlyRate <= 0) {
        const pricingRes = await client.query<{ default_rate: string | number }>(
          `SELECT default_rate FROM room_type_pricing WHERE room_type = $1::room_category_type`,
          [toPgRoomType(input.roomType)]
        );
        nightlyRate = pricingRes.rows.length > 0 ? Number(pricingRes.rows[0].default_rate) : 100;
      }

      // Lock existing rooms matching candidate numbers
      const existingRoomsRes = await client.query<{ room_number: string; status: string }>(
        `SELECT room_number, status FROM rooms WHERE room_number = ANY($1::text[]) FOR UPDATE`,
        [candidates]
      );
      const confirmedResRes = await client.query<{ room_number: string }>(
        `SELECT DISTINCT room_number FROM reservations WHERE room_number = ANY($1::text[]) AND status = 'confirmed' FOR UPDATE`,
        [candidates]
      );

      const existingMap = new Map<string, string>();
      for (const r of existingRoomsRes.rows) {
        existingMap.set(r.room_number, r.status);
      }
      const reservedSet = new Set<string>(confirmedResRes.rows.map((r) => r.room_number));

      const duplicates: string[] = [];
      const protectedRoomNumbers: string[] = [];
      const toCreate: string[] = [];

      for (const num of candidates) {
        const existingStatus = existingMap.get(num);
        const hasRes = reservedSet.has(num);
        if (existingStatus !== undefined || hasRes) {
          duplicates.push(num);
          if (existingStatus === 'occupied' || existingStatus === 'reserved' || hasRes) {
            protectedRoomNumbers.push(num);
          }
        } else {
          toCreate.push(num);
        }
      }

      if (duplicates.length > 0 && !skipDuplicates) {
        throw new ConflictError(
          `Duplicate room numbers detected (${duplicates.slice(0, 8).join(', ')}${
            duplicates.length > 8 ? '...' : ''
          }). Enable "Skip Duplicates" or choose a different range.`
        );
      }

      const createdRooms: RoomDto[] = [];
      const baseTs = Date.now();
      for (let i = 0; i < toCreate.length; i++) {
        const num = toCreate[i];
        const clientId = `room_${num}_${baseTs + i}`;
        const insertRes = await client.query(
          `INSERT INTO rooms (client_id, room_number, floor, bed_count, room_type, nightly_rate, status, guest_json, orders_json)
           VALUES ($1, $2, $3, $4, $5::room_category_type, $6, 'available', NULL, '[]'::jsonb)
           RETURNING *`,
          [clientId, num, floorNum, bedCount, toPgRoomType(input.roomType), nightlyRate]
        );
        const mapped = this.mapRoomRow(insertRes.rows[0]);
        createdRooms.push(mapped);
        await this.logSyncAudit(client, 'rooms', mapped.roomNumber, 'INSERT', mapped);
      }

      const floorRowRes = await client.query(
        `SELECT * FROM hotel_floors WHERE floor_number = $1`,
        [floorNum]
      );
      const floorDto: HotelFloorDto = {
        floorNumber: floorNum,
        label: (floorRowRes.rows[0]?.label as string) || `Floor ${floorNum}`,
        labelAr: (floorRowRes.rows[0]?.label_ar as string | null) ?? `الطابق ${floorNum}`,
        isActive: true,
      };

      return {
        floor: floorDto,
        createdRooms,
        skippedRoomNumbers: duplicates,
        protectedRoomNumbers,
      };
    });

    if (result.createdRooms.length > 0) {
      this.broadcaster?.broadcast('floors_updated', await this.listFloors(), { originTerminalId });
      this.broadcaster?.broadcast('bootstrap_synced', { bulkCreatedCount: result.createdRooms.length }, {
        originTerminalId,
      });
    }
    return result;
  }

  // =========================================================================
  // CENTRALIZED PRICING CONTROL (ROOM TYPES & ADD-ON SERVICES)
  // =========================================================================
  async getPricingCatalog(): Promise<{
    roomTypes: RoomTypePricingDto[];
    services: ServicePricingItemDto[];
  }> {
    const [rtRes, srvRes] = await Promise.all([
      this.pool.query(`SELECT * FROM room_type_pricing ORDER BY default_rate ASC`),
      this.pool.query(`SELECT * FROM service_pricing_catalog ORDER BY category ASC, title ASC`),
    ]);

    return {
      roomTypes: rtRes.rows.map((r) => ({
        roomType: toDartRoomType(r.room_type as string),
        defaultRate: Number(r.default_rate),
        defaultBedCount: Number(r.default_bed_count ?? 1),
        hasOverride: Boolean(r.has_override),
        updatedBy: (r.updated_by as string | null) ?? null,
        updatedAt: r.updated_at ? new Date(r.updated_at as string).toISOString() : null,
      })),
      services: srvRes.rows.map((r) => ({
        id: r.service_id as string,
        title: r.title as string,
        titleAr: (r.title_ar as string | null) ?? null,
        category: toDartOrderCategory(r.category as string),
        defaultPrice: Number(r.default_price),
        iconCode: (r.icon_code as string) || 'service',
        isActive: r.is_active !== false,
        updatedBy: (r.updated_by as string | null) ?? null,
        updatedAt: r.updated_at ? new Date(r.updated_at as string).toISOString() : null,
      })),
    };
  }

  async previewRoomTypePriceUpdate(roomType: string): Promise<RoomTypePricingPreviewDto> {
    const pgType = toPgRoomType(roomType);
    const res = await this.pool.query<{
      unbooked_count: number;
      occupied_count: number;
      reserved_count: number;
      total_count: number;
    }>(
      `SELECT
         COUNT(*) FILTER (
           WHERE r.status IN ('available', 'cleaning', 'maintenance')
             AND NOT EXISTS (
               SELECT 1 FROM reservations res
               WHERE res.room_number = r.room_number AND res.status = 'confirmed'
             )
         )::int AS unbooked_count,
         COUNT(*) FILTER (WHERE r.status = 'occupied')::int AS occupied_count,
         COUNT(*) FILTER (
           WHERE r.status = 'reserved'
             OR EXISTS (
               SELECT 1 FROM reservations res
               WHERE res.room_number = r.room_number AND res.status = 'confirmed'
             )
         )::int AS reserved_count,
         COUNT(*)::int AS total_count
       FROM rooms r
       WHERE r.room_type = $1::room_category_type`,
      [pgType]
    );

    const row = res.rows[0];
    return {
      roomType: toDartRoomType(pgType),
      unbookedCount: Number(row?.unbooked_count ?? 0),
      protectedOccupiedCount: Number(row?.occupied_count ?? 0),
      protectedReservedCount: Number(row?.reserved_count ?? 0),
      totalCount: Number(row?.total_count ?? 0),
    };
  }

  async updateRoomTypePrice(
    roomType: string,
    params: {
      defaultRate: number;
      defaultBedCount?: number;
      applyToUnbookedRooms?: boolean;
      updatedBy?: string | null;
    },
    originTerminalId?: string
  ): Promise<{
    pricing: RoomTypePricingDto;
    updatedRoomCount: number;
    skippedProtectedCount: number;
    updatedRooms: RoomDto[];
  }> {
    const nextRate = Number(params.defaultRate);
    if (!Number.isFinite(nextRate) || nextRate <= 0) {
      throw new ValidationError('defaultRate must be greater than 0');
    }

    const pgType = toPgRoomType(roomType);
    const applyToUnbooked = Boolean(params.applyToUnbookedRooms);

    const result = await withTransaction(this.pool, async (client) => {
      const upsertRes = await client.query(
        `INSERT INTO room_type_pricing (room_type, default_rate, default_bed_count, has_override, updated_by, updated_at)
         VALUES ($1::room_category_type, $2, $3, TRUE, $4, NOW())
         ON CONFLICT (room_type) DO UPDATE SET
           default_rate = EXCLUDED.default_rate,
           default_bed_count = COALESCE($3, room_type_pricing.default_bed_count),
           has_override = TRUE,
           updated_by = EXCLUDED.updated_by,
           updated_at = NOW()
         RETURNING *`,
        [
          pgType,
          nextRate,
          params.defaultBedCount ? Number(params.defaultBedCount) : 1,
          params.updatedBy ?? null,
        ]
      );

      let updatedRooms: RoomDto[] = [];
      let skippedProtectedCount = 0;

      const protectedRes = await client.query<{ count: string }>(
        `SELECT COUNT(*)::text AS count FROM rooms r
         WHERE r.room_type = $1::room_category_type
           AND (
             r.status IN ('occupied', 'reserved')
             OR EXISTS (
               SELECT 1 FROM reservations res
               WHERE res.room_number = r.room_number AND res.status = 'confirmed'
             )
           )`,
        [pgType]
      );
      skippedProtectedCount = Number(protectedRes.rows[0]?.count ?? '0');

      if (applyToUnbooked) {
        const updateRes = await client.query(
          `UPDATE rooms r
           SET nightly_rate = $1, updated_at = NOW()
           WHERE r.room_type = $2::room_category_type
             AND r.status IN ('available', 'cleaning', 'maintenance')
             AND NOT EXISTS (
               SELECT 1 FROM reservations res
               WHERE res.room_number = r.room_number AND res.status = 'confirmed'
             )
           RETURNING *`,
          [nextRate, pgType]
        );
        updatedRooms = updateRes.rows.map((r) => this.mapRoomRow(r));
      }

      const pRow = upsertRes.rows[0];
      const pricing: RoomTypePricingDto = {
        roomType: toDartRoomType(pRow.room_type as string),
        defaultRate: Number(pRow.default_rate),
        defaultBedCount: Number(pRow.default_bed_count ?? 1),
        hasOverride: Boolean(pRow.has_override),
        updatedBy: (pRow.updated_by as string | null) ?? null,
        updatedAt: pRow.updated_at ? new Date(pRow.updated_at as string).toISOString() : null,
      };

      await this.logSyncAudit(client, 'room_type_pricing', pgType, 'UPDATE', {
        defaultRate: nextRate,
        applyToUnbooked,
        updatedRoomCount: updatedRooms.length,
        skippedProtectedCount,
      });

      return {
        pricing,
        updatedRoomCount: updatedRooms.length,
        skippedProtectedCount,
        updatedRooms,
      };
    });

    this.broadcaster?.broadcast('pricing_updated', await this.getPricingCatalog(), {
      entityId: result.pricing.roomType,
      originTerminalId,
    });
    if (result.updatedRoomCount > 0) {
      this.broadcaster?.broadcast('bootstrap_synced', { updatedRoomRates: result.updatedRoomCount }, {
        originTerminalId,
      });
    }
    return result;
  }

  async upsertServicePrice(
    item: {
      id: string;
      title: string;
      titleAr?: string | null;
      category: string;
      defaultPrice: number;
      iconCode?: string;
      isActive?: boolean;
      updatedBy?: string | null;
    },
    originTerminalId?: string
  ): Promise<ServicePricingItemDto> {
    if (!item.id?.trim() || !item.title?.trim()) {
      throw new ValidationError('Service id and title are required');
    }
    const price = Number(item.defaultPrice);
    if (!Number.isFinite(price) || price < 0) {
      throw new ValidationError('Service defaultPrice must be >= 0');
    }

    const saved = await withTransaction(this.pool, async (client) => {
      const res = await client.query(
        `INSERT INTO service_pricing_catalog (
           service_id, title, title_ar, category, default_price, icon_code, is_active, updated_by, updated_at
         ) VALUES ($1, $2, $3, $4::order_category_type, $5, $6, $7, $8, NOW())
         ON CONFLICT (service_id) DO UPDATE SET
           title = EXCLUDED.title,
           title_ar = EXCLUDED.title_ar,
           category = EXCLUDED.category,
           default_price = EXCLUDED.default_price,
           icon_code = EXCLUDED.icon_code,
           is_active = EXCLUDED.is_active,
           updated_by = EXCLUDED.updated_by,
           updated_at = NOW()
         RETURNING *`,
        [
          item.id.trim(),
          item.title.trim(),
          item.titleAr ?? null,
          toPgOrderCategory(item.category || 'service'),
          price,
          item.iconCode || 'service',
          item.isActive !== false,
          item.updatedBy ?? null,
        ]
      );
      const row = res.rows[0];
      await this.logSyncAudit(client, 'service_pricing_catalog', row.service_id as string, 'UPDATE', {
        defaultPrice: price,
      });

      return {
        id: row.service_id as string,
        title: row.title as string,
        titleAr: (row.title_ar as string | null) ?? null,
        category: toDartOrderCategory(row.category as string),
        defaultPrice: Number(row.default_price),
        iconCode: (row.icon_code as string) || 'service',
        isActive: row.is_active !== false,
        updatedBy: (row.updated_by as string | null) ?? null,
        updatedAt: row.updated_at ? new Date(row.updated_at as string).toISOString() : null,
      };
    });

    this.broadcaster?.broadcast('pricing_updated', await this.getPricingCatalog(), {
      entityId: saved.id,
      originTerminalId,
    });
    return saved;
  }
}
