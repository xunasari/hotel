-- ==============================================================================
-- GRAND OASIS HOTEL - 5-STAR LUXURY PILGRIMAGE HOTEL MANAGEMENT SCHEMA
-- Location: Karbala Al-Muqaddasa, Iraq
-- High-concurrency schema optimized for peak pilgrimage seasons (Arbaeen, Ashura)
-- Multiplatform Local PostgreSQL & Supabase Cloud Demo Backend
-- Safe & idempotent for both local PostgreSQL (LAN) and Supabase PostgreSQL
-- ==============================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ------------------------------------------------------------------------------
-- 1. ENUMS & DOMAIN TYPES (Idempotent)
-- ------------------------------------------------------------------------------
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'room_status_type') THEN
        CREATE TYPE room_status_type AS ENUM ('available', 'occupied', 'reserved', 'cleaning', 'maintenance');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'room_category_type') THEN
        CREATE TYPE room_category_type AS ENUM ('single', 'double_room', 'twin', 'suite', 'family_suite', 'royal_suite');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'order_category_type') THEN
        CREATE TYPE order_category_type AS ENUM ('food', 'beverage', 'transportation', 'laundry', 'amenity', 'other');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'order_status_type') THEN
        CREATE TYPE order_status_type AS ENUM ('pending', 'preparing', 'ready', 'delivered', 'cancelled');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'payment_status_type') THEN
        CREATE TYPE payment_status_type AS ENUM ('unpaid', 'partially_paid', 'paid', 'refunded');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'payment_method_type') THEN
        CREATE TYPE payment_method_type AS ENUM ('cash_usd', 'cash_iqd', 'credit_card', 'bank_transfer', 'complimentary');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'shift_type') THEN
        CREATE TYPE shift_type AS ENUM ('morning', 'evening', 'night');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'expense_category_type') THEN
        CREATE TYPE expense_category_type AS ENUM ('food_inventory', 'utilities_maintenance', 'staff_salaries', 'petty_cash_misc', 'transportation_fuel');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'expense_payment_method_type') THEN
        CREATE TYPE expense_payment_method_type AS ENUM ('cash', 'bank_transfer', 'company_card');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'campaign_type') THEN
        CREATE TYPE campaign_type AS ENUM ('discount', 'surcharge');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'campaign_scope_type') THEN
        CREATE TYPE campaign_scope_type AS ENUM ('entire_hotel', 'rooms_only', 'restaurant_only', 'custom');
    END IF;
END $$;

-- ------------------------------------------------------------------------------
-- 2. ROOMS TABLE (80+ Luxury Rooms across 4 Floors)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS rooms (
    room_number VARCHAR(10) PRIMARY KEY,
    client_id VARCHAR(120) UNIQUE,
    floor INTEGER NOT NULL CHECK (floor >= 1),
    bed_count INTEGER NOT NULL DEFAULT 1 CHECK (bed_count >= 1),
    room_type room_category_type NOT NULL DEFAULT 'single',
    nightly_rate DECIMAL(10, 2) NOT NULL DEFAULT 100.00 CHECK (nightly_rate >= 0),
    status room_status_type NOT NULL DEFAULT 'available',
    is_vip_suite BOOLEAN NOT NULL DEFAULT FALSE,
    view_type VARCHAR(50) DEFAULT 'Holy Shrine View',
    guest_json JSONB,
    orders_json JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 3. GUESTS TABLE
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS guests (
    guest_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    full_name VARCHAR(150) NOT NULL,
    phone VARCHAR(30),
    passport_id VARCHAR(50),
    nationality VARCHAR(60) DEFAULT 'Iraqi',
    pilgrim_group VARCHAR(100),
    vip_status BOOLEAN NOT NULL DEFAULT FALSE,
    check_in_time TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expected_checkout TIMESTAMPTZ,
    actual_checkout TIMESTAMPTZ,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 4. RESERVATIONS TABLE (Advance phone & online pilgrimage bookings)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reservations (
    reservation_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    room_number VARCHAR(10) NOT NULL REFERENCES rooms(room_number) ON UPDATE CASCADE,
    guest_name VARCHAR(150) NOT NULL,
    phone VARCHAR(30) NOT NULL,
    eta TIMESTAMPTZ NOT NULL,
    nights INTEGER NOT NULL DEFAULT 1 CHECK (nights >= 1),
    deposit_amount DECIMAL(10, 2) DEFAULT 0.00,
    quoted_nightly_rate DECIMAL(10, 2),
    status VARCHAR(20) NOT NULL DEFAULT 'confirmed' CHECK (status IN ('confirmed', 'checked_in', 'cancelled', 'no_show')),
    special_requests TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 5. FOLIOS TABLE (Master Guest Billing Ledger)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS folios (
    folio_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    client_id VARCHAR(120) UNIQUE,
    room_number VARCHAR(10) NOT NULL REFERENCES rooms(room_number) ON UPDATE CASCADE,
    guest_id UUID REFERENCES guests(guest_id) ON DELETE SET NULL,
    guest_external_id VARCHAR(120),
    guest_name VARCHAR(150),
    guest_phone VARCHAR(40),
    check_in_date TIMESTAMPTZ,
    expected_checkout_date TIMESTAMPTZ,
    actual_checkout_date TIMESTAMPTZ,
    nightly_rate DECIMAL(10, 2) NOT NULL DEFAULT 100.00,
    season VARCHAR(40) NOT NULL DEFAULT 'standard',
    total_stay_charge DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    total_services_charge DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    discount_amount DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    discount_percentage DECIMAL(5, 2) NOT NULL DEFAULT 0.00 CHECK (discount_percentage >= 0 AND discount_percentage <= 100),
    extra_charge_percentage DECIMAL(5, 2) NOT NULL DEFAULT 0.00 CHECK (extra_charge_percentage >= 0 AND extra_charge_percentage <= 100),
    extra_charge_reason TEXT,
    campaign_discount_amount DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    campaign_surcharge_amount DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    applied_campaign_title TEXT,
    tax_rate DECIMAL(6, 4) NOT NULL DEFAULT 0.05,
    service_charge_rate DECIMAL(6, 4) NOT NULL DEFAULT 0.05,
    tax_amount DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    service_charge_amount DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    grand_total DECIMAL(10, 2) GENERATED ALWAYS AS (
        GREATEST(0.00, (total_stay_charge + total_services_charge + campaign_surcharge_amount) - (discount_amount + campaign_discount_amount))
        + tax_amount + service_charge_amount
    ) STORED,
    paid_amount DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    paid_status payment_status_type NOT NULL DEFAULT 'unpaid',
    payment_method payment_method_type,
    invoice_number VARCHAR(50) UNIQUE,
    is_settled BOOLEAN NOT NULL DEFAULT FALSE,
    transactions_json JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    closed_at TIMESTAMPTZ
);

-- ------------------------------------------------------------------------------
-- 6. SERVICE & RESTAURANT ORDERS TABLE (Real-time Kitchen Display System)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS service_orders (
    order_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    client_id VARCHAR(120) UNIQUE,
    folio_id UUID REFERENCES folios(folio_id) ON DELETE CASCADE,
    room_number VARCHAR(10) NOT NULL REFERENCES rooms(room_number) ON UPDATE CASCADE,
    category order_category_type NOT NULL DEFAULT 'food',
    item_name VARCHAR(120) NOT NULL,
    item_name_ar VARCHAR(120),
    unit_price DECIMAL(10, 2) NOT NULL CHECK (unit_price >= 0),
    quantity INTEGER NOT NULL DEFAULT 1 CHECK (quantity >= 1),
    subtotal DECIMAL(10, 2) GENERATED ALWAYS AS (unit_price * quantity) STORED,
    order_status order_status_type NOT NULL DEFAULT 'pending',
    kitchen_notes TEXT,
    ordered_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    delivered_at TIMESTAMPTZ
);

-- ------------------------------------------------------------------------------
-- 7. TRANSPORTATION LOGS (Najaf Airport & Holy Shrine VIP Shuttles)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS transportation_logs (
    trip_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    client_id VARCHAR(120) UNIQUE,
    guest_id UUID REFERENCES guests(guest_id) ON DELETE SET NULL,
    room_number VARCHAR(10) NOT NULL REFERENCES rooms(room_number) ON UPDATE CASCADE,
    guest_name VARCHAR(150),
    driver_name VARCHAR(100) NOT NULL,
    driver_phone VARCHAR(40),
    vehicle_plate VARCHAR(30) NOT NULL,
    route VARCHAR(150) NOT NULL,
    route_ar VARCHAR(180),
    cost DECIMAL(10, 2) NOT NULL CHECK (cost >= 0),
    paid_by_room BOOLEAN NOT NULL DEFAULT TRUE,
    scheduled_time TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_time TIMESTAMPTZ,
    notes TEXT
);

-- ------------------------------------------------------------------------------
-- 8. ACCOUNTING & CASHIER SHIFT AUDIT (Owner & General Manager Ledger)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS accounting_audit (
    audit_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    client_id VARCHAR(120) UNIQUE,
    shift_id VARCHAR(50) NOT NULL,
    shift_type shift_type NOT NULL DEFAULT 'morning',
    cashier_id VARCHAR(50) NOT NULL,
    cashier_name VARCHAR(100) NOT NULL,
    opening_cash DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    room_revenue DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    restaurant_revenue DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    transport_revenue DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    laundry_revenue DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    expenses DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    cash_collected DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    card_collected DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    actual_cash_count DECIMAL(10, 2),
    is_night_audit BOOLEAN NOT NULL DEFAULT FALSE,
    status VARCHAR(30) NOT NULL DEFAULT 'open',
    net_income DECIMAL(10, 2) GENERATED ALWAYS AS (
        (room_revenue + restaurant_revenue + transport_revenue + laundry_revenue) - expenses
    ) STORED,
    audit_date DATE NOT NULL DEFAULT CURRENT_DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    notes TEXT
);

-- ------------------------------------------------------------------------------
-- 9. REAL-TIME SYNCHRONIZATION QUEUE (Local <-> Cloud Sync Audit)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sync_queue (
    sync_id BIGSERIAL PRIMARY KEY,
    table_name VARCHAR(50) NOT NULL,
    record_id VARCHAR(100) NOT NULL,
    operation VARCHAR(10) NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
    payload JSONB NOT NULL,
    synced_to_cloud BOOLEAN NOT NULL DEFAULT FALSE,
    attempts INTEGER NOT NULL DEFAULT 0,
    last_attempt_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 10. OPERATING EXPENSES & PETTY CASH LEDGER
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS expenses (
    expense_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    client_id VARCHAR(120) UNIQUE,
    amount DECIMAL(10, 2) NOT NULL CHECK (amount > 0),
    category expense_category_type NOT NULL,
    payment_method expense_payment_method_type NOT NULL DEFAULT 'cash',
    recorded_by VARCHAR(100) NOT NULL,
    title VARCHAR(180) NOT NULL,
    title_ar VARCHAR(180),
    description TEXT,
    shift_id VARCHAR(50),
    receipt_number VARCHAR(60),
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 11. GLOBAL HOTEL-WIDE PRICING CAMPAIGNS & BULK ADJUSTMENT POLICIES
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS global_campaigns (
    campaign_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    client_id VARCHAR(120) UNIQUE,
    title VARCHAR(180) NOT NULL,
    title_ar VARCHAR(180),
    type campaign_type NOT NULL,
    percentage DECIMAL(5, 2) NOT NULL CHECK (percentage >= 5 AND percentage <= 100),
    scope campaign_scope_type NOT NULL DEFAULT 'entire_hotel',
    applies_to_rooms BOOLEAN NOT NULL DEFAULT TRUE,
    applies_to_dining BOOLEAN NOT NULL DEFAULT TRUE,
    applies_to_transportation BOOLEAN NOT NULL DEFAULT TRUE,
    start_date TIMESTAMPTZ NOT NULL,
    end_date TIMESTAMPTZ NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_by VARCHAR(100) NOT NULL,
    description TEXT,
    description_ar TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (end_date >= start_date)
);

-- ------------------------------------------------------------------------------
-- 11B. HOTEL FLOORS & CENTRALIZED PRICING TABLES
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS hotel_floors (
    floor_number INTEGER PRIMARY KEY CHECK (floor_number >= 1),
    label VARCHAR(120) NOT NULL,
    label_ar VARCHAR(120),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS room_type_pricing (
    room_type room_category_type PRIMARY KEY,
    default_rate DECIMAL(10, 2) NOT NULL CHECK (default_rate > 0),
    default_bed_count INTEGER NOT NULL DEFAULT 1 CHECK (default_bed_count >= 1),
    has_override BOOLEAN NOT NULL DEFAULT FALSE,
    updated_by VARCHAR(100),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS service_pricing_catalog (
    service_id VARCHAR(120) PRIMARY KEY,
    title VARCHAR(180) NOT NULL,
    title_ar VARCHAR(180),
    category order_category_type NOT NULL DEFAULT 'amenity',
    default_price DECIMAL(10, 2) NOT NULL CHECK (default_price >= 0),
    icon_code VARCHAR(60) NOT NULL DEFAULT 'service',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    updated_by VARCHAR(100),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Ensure LAN extension columns exist if upgrading an older database
ALTER TABLE rooms ADD COLUMN IF NOT EXISTS client_id VARCHAR(120) UNIQUE;
ALTER TABLE rooms ADD COLUMN IF NOT EXISTS guest_json JSONB;
ALTER TABLE rooms ADD COLUMN IF NOT EXISTS orders_json JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE folios ADD COLUMN IF NOT EXISTS client_id VARCHAR(120) UNIQUE;
ALTER TABLE folios ADD COLUMN IF NOT EXISTS guest_external_id VARCHAR(120);
ALTER TABLE folios ADD COLUMN IF NOT EXISTS guest_name VARCHAR(150);
ALTER TABLE folios ADD COLUMN IF NOT EXISTS guest_phone VARCHAR(40);
ALTER TABLE folios ADD COLUMN IF NOT EXISTS check_in_date TIMESTAMPTZ;
ALTER TABLE folios ADD COLUMN IF NOT EXISTS expected_checkout_date TIMESTAMPTZ;
ALTER TABLE folios ADD COLUMN IF NOT EXISTS actual_checkout_date TIMESTAMPTZ;
ALTER TABLE folios ADD COLUMN IF NOT EXISTS nightly_rate DECIMAL(10, 2) NOT NULL DEFAULT 100.00;
ALTER TABLE folios ADD COLUMN IF NOT EXISTS season VARCHAR(40) NOT NULL DEFAULT 'standard';
ALTER TABLE folios ADD COLUMN IF NOT EXISTS tax_rate DECIMAL(6, 4) NOT NULL DEFAULT 0.05;
ALTER TABLE folios ADD COLUMN IF NOT EXISTS service_charge_rate DECIMAL(6, 4) NOT NULL DEFAULT 0.05;
ALTER TABLE folios ADD COLUMN IF NOT EXISTS is_settled BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE folios ADD COLUMN IF NOT EXISTS transactions_json JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE service_orders ADD COLUMN IF NOT EXISTS client_id VARCHAR(120) UNIQUE;
ALTER TABLE transportation_logs ADD COLUMN IF NOT EXISTS client_id VARCHAR(120) UNIQUE;
ALTER TABLE transportation_logs ADD COLUMN IF NOT EXISTS guest_name VARCHAR(150);
ALTER TABLE transportation_logs ADD COLUMN IF NOT EXISTS driver_phone VARCHAR(40);
ALTER TABLE transportation_logs ADD COLUMN IF NOT EXISTS route_ar VARCHAR(180);

ALTER TABLE accounting_audit ADD COLUMN IF NOT EXISTS client_id VARCHAR(120) UNIQUE;
ALTER TABLE accounting_audit ADD COLUMN IF NOT EXISTS actual_cash_count DECIMAL(10, 2);
ALTER TABLE accounting_audit ADD COLUMN IF NOT EXISTS is_night_audit BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE accounting_audit ADD COLUMN IF NOT EXISTS status VARCHAR(30) NOT NULL DEFAULT 'open';

ALTER TABLE expenses ADD COLUMN IF NOT EXISTS client_id VARCHAR(120) UNIQUE;
ALTER TABLE global_campaigns ADD COLUMN IF NOT EXISTS client_id VARCHAR(120) UNIQUE;
ALTER TABLE reservations ADD COLUMN IF NOT EXISTS quoted_nightly_rate DECIMAL(10, 2);

ALTER TABLE rooms DROP CONSTRAINT IF EXISTS rooms_floor_check;
ALTER TABLE rooms ADD CONSTRAINT rooms_floor_check CHECK (floor >= 1);

-- ------------------------------------------------------------------------------
-- 12. INDEXES FOR LOW-LATENCY SEARCHES
-- ------------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_rooms_status ON rooms(status);
CREATE INDEX IF NOT EXISTS idx_rooms_floor ON rooms(floor);
CREATE INDEX IF NOT EXISTS idx_service_orders_room ON service_orders(room_number);
CREATE INDEX IF NOT EXISTS idx_service_orders_status ON service_orders(order_status);
CREATE INDEX IF NOT EXISTS idx_service_orders_date ON service_orders(ordered_at);
CREATE INDEX IF NOT EXISTS idx_folios_room ON folios(room_number);
CREATE INDEX IF NOT EXISTS idx_folios_paid_status ON folios(paid_status);
CREATE INDEX IF NOT EXISTS idx_transport_room ON transportation_logs(room_number);
CREATE INDEX IF NOT EXISTS idx_accounting_date ON accounting_audit(audit_date);
CREATE INDEX IF NOT EXISTS idx_expenses_category ON expenses(category);
CREATE INDEX IF NOT EXISTS idx_expenses_date ON expenses(recorded_at);
CREATE INDEX IF NOT EXISTS idx_campaigns_active_dates ON global_campaigns(is_active, start_date, end_date);
CREATE INDEX IF NOT EXISTS idx_sync_queue_pending ON sync_queue(synced_to_cloud) WHERE synced_to_cloud = FALSE;

-- ------------------------------------------------------------------------------
-- 13. TRIGGER: AUTOMATICALLY UPDATE FOLIO SERVICES TOTAL WHEN ORDERS ARE ADDED
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION update_folio_services_total()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE folios
    SET total_services_charge = (
        SELECT COALESCE(SUM(subtotal), 0.00)
        FROM service_orders
        WHERE service_orders.folio_id = NEW.folio_id
          AND service_orders.order_status != 'cancelled'
    )
    WHERE folios.folio_id = NEW.folio_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_update_folio_services ON service_orders;
CREATE TRIGGER trg_update_folio_services
AFTER INSERT OR UPDATE ON service_orders
FOR EACH ROW
EXECUTE FUNCTION update_folio_services_total();

-- ------------------------------------------------------------------------------
-- 14. SUPABASE DATA API DEFENSE-IN-DEPTH (No effect on local LAN postgres owner)
-- Enables RLS when running on Supabase so anon/authenticated Data API roles
-- cannot query guest/financial tables directly; Node.js backend uses DATABASE_URL.
-- ------------------------------------------------------------------------------
DO $$
DECLARE
    tbl TEXT;
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
        FOREACH tbl IN ARRAY ARRAY[
            'rooms', 'guests', 'reservations', 'folios',
            'service_orders', 'transportation_logs', 'accounting_audit',
            'sync_queue', 'expenses', 'global_campaigns',
            'hotel_floors', 'room_type_pricing', 'service_pricing_catalog'
        ] LOOP
            EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', tbl);
        END LOOP;
    END IF;
END $$;

-- ------------------------------------------------------------------------------
-- 15. SAMPLE SEED DATA FOR KARBALA PEAK PILGRIMAGE SEASON
-- ------------------------------------------------------------------------------
INSERT INTO rooms (room_number, floor, bed_count, room_type, nightly_rate, status, is_vip_suite, view_type)
VALUES
    ('101', 1, 1, 'single', 85.00, 'available', FALSE, 'City View'),
    ('102', 1, 2, 'double_room', 110.00, 'available', FALSE, 'Garden View'),
    ('104', 1, 2, 'double_room', 110.00, 'occupied', FALSE, 'City View'),
    ('106', 1, 1, 'single', 85.00, 'reserved', FALSE, 'City View'),
    ('204', 2, 2, 'double_room', 145.00, 'occupied', FALSE, 'Holy Shrine View'),
    ('308', 3, 2, 'twin', 160.00, 'reserved', FALSE, 'Holy Shrine View'),
    ('402', 4, 3, 'family_suite', 260.00, 'occupied', TRUE, 'Direct Holy Shrine Panoramic View'),
    ('419', 4, 3, 'royal_suite', 380.00, 'occupied', TRUE, 'Golden Dome Panoramic View')
ON CONFLICT (room_number) DO NOTHING;

INSERT INTO accounting_audit (shift_id, shift_type, cashier_id, cashier_name, opening_cash, room_revenue, restaurant_revenue, transport_revenue, laundry_revenue, expenses, cash_collected, card_collected, notes)
SELECT 'SH-2026-11-06-M', 'morning', 'CASHIER-01', 'Ahmad Al-Khafaji', 500.00, 4850.00, 1420.00, 650.00, 280.00, 350.00, 4600.00, 2250.00, 'Arbaeen peak morning shift - high shuttle traffic'
WHERE NOT EXISTS (
    SELECT 1 FROM accounting_audit WHERE shift_id = 'SH-2026-11-06-M'
);

INSERT INTO hotel_floors (floor_number, label, label_ar)
VALUES
    (1, 'Floor 1', 'الطابق 1'),
    (2, 'Floor 2', 'الطابق 2'),
    (3, 'Floor 3', 'الطابق 3'),
    (4, 'Floor 4', 'الطابق 4')
ON CONFLICT (floor_number) DO NOTHING;

INSERT INTO room_type_pricing (room_type, default_rate, default_bed_count, has_override)
VALUES
    ('single', 85.00, 1, FALSE),
    ('double_room', 110.00, 2, FALSE),
    ('twin', 120.00, 2, FALSE),
    ('suite', 180.00, 2, FALSE),
    ('family_suite', 260.00, 3, FALSE),
    ('royal_suite', 380.00, 3, FALSE)
ON CONFLICT (room_type) DO NOTHING;
