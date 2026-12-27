import dotenv from 'dotenv';
import { createPoolFromEnv, ensureLanSchema } from '../db';

dotenv.config();

async function main(): Promise<void> {
  const pool = createPoolFromEnv();
  try {
    console.log('[DB Init] Connecting to PostgreSQL...');
    await ensureLanSchema(pool);
    console.log('[DB Init] Schema initialized successfully.');
  } finally {
    await pool.end();
  }
}

main().catch((err) => {
  console.error('[DB Init] Failed:', err);
  process.exit(1);
});
