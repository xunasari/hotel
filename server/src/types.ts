export type WsEventType =
  | 'connected'
  | 'room_updated'
  | 'folio_updated'
  | 'kds_order_updated'
  | 'expense_updated'
  | 'campaign_updated'
  | 'audit_updated'
  | 'floors_updated'
  | 'pricing_updated'
  | 'bootstrap_synced';

export interface WsMessage<T = unknown> {
  type: WsEventType;
  entityId?: string;
  originTerminalId?: string;
  timestamp: string;
  payload: T;
}

export interface RoomDto {
  id: string;
  roomNumber: string;
  floor: number;
  bedCount: number;
  type: string;
  status: string;
  nightlyRate: number;
  guest?: GuestDto | null;
  orders: OrderItemDto[];
}

export interface GuestDto {
  name: string;
  phone?: string | null;
  idNumber?: string | null;
  checkInDate: string;
  adultCount: number;
  notes?: string | null;
  depositAmount?: number | null;
  quotedNightlyRate?: number | null;
}

export interface OrderItemDto {
  id: string;
  title: string;
  titleAr?: string | null;
  category: string;
  unitPrice: number;
  quantity: number;
  timestamp: string;
  notes?: string | null;
}

export interface KitchenOrderDto {
  id: string;
  roomNumber: string;
  itemName: string;
  itemNameAr?: string | null;
  category: string;
  unitPrice: number;
  quantity: number;
  status: string;
  timestamp: string;
  notes?: string | null;
}

export interface TransportationTripDto {
  id: string;
  roomNumber: string;
  guestName?: string | null;
  driverName: string;
  driverPhone?: string | null;
  vehiclePlate: string;
  route: string;
  routeAr?: string | null;
  cost: number;
  paidByRoom: boolean;
  timestamp: string;
  notes?: string | null;
}

export interface FolioTransactionDto {
  id: string;
  folioId: string;
  title: string;
  titleAr?: string | null;
  category: string;
  amount: number;
  paymentMethod?: string | null;
  timestamp: string;
  notes?: string | null;
}

export interface FolioDto {
  id: string;
  roomNumber: string;
  guestId?: string | null;
  guestName: string;
  guestPhone?: string | null;
  checkInDate: string;
  expectedCheckOutDate?: string | null;
  actualCheckOutDate?: string | null;
  nightlyRate: number;
  season: string;
  discountAmount: number;
  discountPercentage: number;
  extraChargePercentage: number;
  extraChargeReason?: string | null;
  campaignDiscountAmount: number;
  campaignSurchargeAmount: number;
  appliedCampaignTitle?: string | null;
  taxRate: number;
  serviceChargeRate: number;
  paidAmount: number;
  isSettled: boolean;
  paymentMethod?: string | null;
  invoiceNumber: string;
  transactions: FolioTransactionDto[];
  createdAt: string;
  settledAt?: string | null;
}

export interface ExpenseItemDto {
  id: string;
  amount: number;
  category: string;
  paymentMethod: string;
  recordedBy: string;
  title: string;
  titleAr?: string | null;
  description?: string | null;
  timestamp: string;
  shiftId?: string | null;
  receiptNumber?: string | null;
}

export interface AccountingAuditDto {
  id: string;
  shiftId: string;
  shiftType: string;
  cashierId: string;
  cashierName: string;
  openingCash: number;
  roomRevenue: number;
  restaurantRevenue: number;
  transportRevenue: number;
  laundryRevenue: number;
  expenses: number;
  cashCollected: number;
  cardCollected: number;
  actualCashCount?: number | null;
  isNightAudit: boolean;
  status: string;
  timestamp: string;
  notes?: string | null;
}

export interface GlobalCampaignDto {
  id: string;
  title: string;
  titleAr?: string | null;
  type: 'discount' | 'surcharge';
  percentage: number;
  scope: string;
  appliesToRooms: boolean;
  appliesToDining: boolean;
  appliesToTransportation: boolean;
  startDate: string;
  endDate: string;
  isActive: boolean;
  createdBy: string;
  description?: string | null;
  descriptionAr?: string | null;
  createdAt: string;
}

export interface SyncEventDto {
  id: string;
  type: string;
  entityId: string;
  payload: Record<string, unknown>;
  timestamp: string;
}

export class ConflictError extends Error {
  readonly statusCode = 409;
  constructor(message: string) {
    super(message);
    this.name = 'ConflictError';
  }
}

export class NotFoundError extends Error {
  readonly statusCode = 404;
  constructor(message: string) {
    super(message);
    this.name = 'NotFoundError';
  }
}

export class ValidationError extends Error {
  readonly statusCode = 400;
  constructor(message: string) {
    super(message);
    this.name = 'ValidationError';
  }
}

export interface HotelFloorDto {
  floorNumber: number;
  label: string;
  labelAr?: string | null;
  isActive: boolean;
  totalRooms?: number;
  emptyRooms?: number;
  occupiedRooms?: number;
  reservedRooms?: number;
  cleaningRooms?: number;
}

export interface BulkCreateRoomsInput {
  floor: number;
  prefix?: string;
  startNumber: number;
  endNumber: number;
  padding?: number;
  roomType: string;
  bedCount: number;
  nightlyRate?: number;
  skipDuplicates?: boolean;
}

export interface BulkCreateRoomsResult {
  floor: HotelFloorDto;
  createdRooms: RoomDto[];
  skippedRoomNumbers: string[];
  protectedRoomNumbers: string[];
}

export interface RoomTypePricingDto {
  roomType: string;
  defaultRate: number;
  defaultBedCount: number;
  hasOverride: boolean;
  updatedBy?: string | null;
  updatedAt?: string | null;
}

export interface ServicePricingItemDto {
  id: string;
  title: string;
  titleAr?: string | null;
  category: string;
  defaultPrice: number;
  iconCode: string;
  isActive: boolean;
  updatedBy?: string | null;
  updatedAt?: string | null;
}

export interface RoomTypePricingPreviewDto {
  roomType: string;
  unbookedCount: number;
  protectedOccupiedCount: number;
  protectedReservedCount: number;
  totalCount: number;
}
