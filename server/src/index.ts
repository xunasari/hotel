import http from 'http';
import cors from 'cors';
import dotenv from 'dotenv';
import express from 'express';
import { createPoolFromEnv, ensureLanSchema } from './db';
import { createApiRouter } from './routes/api';
import { HotelService } from './services/hotelService';
import { LanWebSocketHub } from './ws';

dotenv.config();

async function startServer(): Promise<void> {
  const port = Number(process.env.PORT || 3000);
  const host = process.env.HOST || '0.0.0.0';
  const autoInitDb = (process.env.AUTO_INIT_DB || 'true').toLowerCase() === 'true';

  const pool = createPoolFromEnv();

  if (autoInitDb) {
    try {
      await ensureLanSchema(pool);
      console.log('[DB] PostgreSQL LAN schema verified and ready.');
    } catch (err) {
      console.error('[DB] Failed to initialize PostgreSQL schema:', err);
      console.error('[DB] Verify PostgreSQL is running and .env credentials match.');
      process.exit(1);
    }
  }

  const app = express();
  const corsOriginEnv = process.env.CORS_ORIGIN?.trim();
  const allowedOrigins =
    corsOriginEnv && corsOriginEnv !== '*'
      ? corsOriginEnv.split(',').map((o) => o.trim()).filter(Boolean)
      : null;

  app.use(
    cors({
      origin: allowedOrigins ?? '*',
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization', 'x-terminal-id'],
    })
  );
  app.use(express.json({ limit: '10mb' }));

  const httpServer = http.createServer(app);
  const wsHub = new LanWebSocketHub(httpServer);
  const hotelService = new HotelService(pool, wsHub);
  const connectionMode = process.env.DATABASE_URL?.trim()
    ? 'cloud-database-url'
    : 'local-lan-pg';

  app.get('/', (_req, res) => {
    res.json({
      status: 'ok',
      service: 'Grand Oasis Hotel Backend Server',
      mode: connectionMode,
      health: '/health',
      api: '/api/bootstrap',
      ws: '/ws',
    });
  });

  app.get('/health', async (_req, res) => {
    try {
      await pool.query('SELECT 1');
      res.json({
        status: 'ok',
        service: 'Grand Oasis Hotel Backend Server',
        mode: connectionMode,
        database: 'connected',
        wsConnections: wsHub.connectionCount,
        timestamp: new Date().toISOString(),
      });
    } catch (err) {
      res.status(503).json({
        status: 'degraded',
        mode: connectionMode,
        database: 'disconnected',
        error: err instanceof Error ? err.message : 'Database ping failed',
        wsConnections: wsHub.connectionCount,
        timestamp: new Date().toISOString(),
      });
    }
  });

  app.use('/api', createApiRouter(hotelService));

  httpServer.listen(port, host, () => {
    console.log('================================================================');
    console.log(` Grand Oasis Hotel - Offline LAN Server listening`);
    console.log(` HTTP REST API : http://${host}:${port}/api`);
    console.log(` WebSocket Hub : ws://${host}:${port}/ws`);
    console.log(` Health Check  : http://${host}:${port}/health`);
    console.log('================================================================');
  });

  const shutdown = async () => {
    console.log('\n[Server] Shutting down gracefully...');
    await wsHub.close();
    httpServer.close();
    await pool.end();
    process.exit(0);
  };

  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

startServer().catch((err) => {
  console.error('[Fatal]', err);
  process.exit(1);
});
