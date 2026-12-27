import fs from 'fs';
import path from 'path';
import { Pool, PoolClient, PoolConfig, QueryResult, QueryResultRow } from 'pg';

export interface DbClientLike {
  query<R extends QueryResultRow = QueryResultRow>(
    text: string,
    params?: unknown[]
  ): Promise<QueryResult<R>>;
  release?: () => void;
}

export interface PoolLike {
  connect(): Promise<DbClientLike>;
  query<R extends QueryResultRow = QueryResultRow>(
    text: string,
    params?: unknown[]
  ): Promise<QueryResult<R>>;
  end(): Promise<void>;
}

export function buildPoolConfigFromEnv(env: NodeJS.ProcessEnv = process.env): PoolConfig {
  const databaseUrl = env.DATABASE_URL?.trim();
  const sslMode = (env.PGSSLMODE || '').trim().toLowerCase();
  const databaseSsl = (env.DATABASE_SSL || '').trim().toLowerCase();

  if (databaseUrl) {
    const lowerUrl = databaseUrl.toLowerCase();
    const isLocalHost =
      lowerUrl.includes('localhost') || lowerUrl.includes('127.0.0.1');
    const explicitDisable =
      sslMode === 'disable' ||
      databaseSsl === 'false' ||
      lowerUrl.includes('sslmode=disable');
    const explicitRequire =
      sslMode === 'require' ||
      databaseSsl === 'true' ||
      lowerUrl.includes('sslmode=require') ||
      lowerUrl.includes('supabase.') ||
      lowerUrl.includes('render.com');

    const useSsl = !explicitDisable && (explicitRequire || !isLocalHost);

    return {
      connectionString: databaseUrl,
      ssl: useSsl ? { rejectUnauthorized: false } : undefined,
      max: Number(env.PG_POOL_MAX || 15),
      idleTimeoutMillis: 30000,
      connectionTimeoutMillis: Number(env.PG_CONNECT_TIMEOUT_MS || 10000),
    };
  }

  const useLocalSsl = sslMode === 'require' || databaseSsl === 'true';
  return {
    host: env.PGHOST || '127.0.0.1',
    port: Number(env.PGPORT || 5432),
    database: env.PGDATABASE || 'grand_oasis_hotel',
    user: env.PGUSER || 'postgres',
    password: env.PGPASSWORD || 'postgres',
    ssl: useLocalSsl ? { rejectUnauthorized: false } : undefined,
    max: Number(env.PG_POOL_MAX || 20),
    idleTimeoutMillis: 30000,
    connectionTimeoutMillis: Number(env.PG_CONNECT_TIMEOUT_MS || 5000),
  };
}

export function createPoolFromEnv(): Pool {
  return new Pool(buildPoolConfigFromEnv(process.env));
}

/**
 * Executes a callback inside an atomic PostgreSQL transaction (`BEGIN ... COMMIT / ROLLBACK`).
 */
export async function withTransaction<T>(
  pool: PoolLike,
  fn: (client: DbClientLike) => Promise<T>
): Promise<T> {
  const client: PoolClient | DbClientLike = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    try {
      await client.query('ROLLBACK');
    } catch {
      // Ignore rollback failures after connection drop
    }
    throw err;
  } finally {
    client.release?.();
  }
}

/**
 * Ensures PostgreSQL schema from `database/schema.sql` plus LAN client mapping columns are ready.
 * Safe and idempotent to run on every server boot.
 */
export async function ensureLanSchema(pool: PoolLike): Promise<void> {
  // 1. Check whether base schema tables already exist; if not, run database/schema.sql
  const check = await pool.query<{ exists: boolean }>(
    `SELECT EXISTS (
       SELECT FROM information_schema.tables
       WHERE table_schema = 'public' AND table_name = 'rooms'
     ) AS exists`
  );

  if (!check.rows[0]?.exists) {
    const candidatePaths = [
      path.resolve(__dirname, '../../database/schema.sql'),
      path.resolve(process.cwd(), '../database/schema.sql'),
      path.resolve(process.cwd(), 'database/schema.sql'),
    ];
    const schemaPath = candidatePaths.find((p) => fs.existsSync(p));
    if (schemaPath) {
      const sql = fs.readFileSync(schemaPath, 'utf8');
      await pool.query(sql);
    } else {
      console.warn('[DB] database/schema.sql not found on disk; assuming schema already provisioned.');
    }
  }

  // 2. Apply idempotent LAN synchronization extensions so Flutter client IDs and JSON payloads persist 1:1
  await pool.query(`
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

    INSERT INTO hotel_floors (floor_number, label, label_ar)
    VALUES (1, 'Floor 1', 'الطابق 1'), (2, 'Floor 2', 'الطابق 2'), (3, 'Floor 3', 'الطابق 3'), (4, 'Floor 4', 'الطابق 4')
    ON CONFLICT (floor_number) DO NOTHING;

    INSERT INTO hotel_floors (floor_number, label, label_ar)
    SELECT DISTINCT floor, CONCAT('Floor ', floor), CONCAT('الطابق ', floor)
    FROM rooms
    WHERE floor >= 1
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
  `);
}
