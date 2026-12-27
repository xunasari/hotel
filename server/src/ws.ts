import { Server as HttpServer } from 'http';
import { WebSocket, WebSocketServer } from 'ws';
import { WsEventType, WsMessage } from './types';

export class LanWebSocketHub {
  private readonly wss: WebSocketServer;
  private readonly clients = new Set<WebSocket>();

  constructor(server: HttpServer) {
    this.wss = new WebSocketServer({ server, path: '/ws' });

    this.wss.on('connection', (socket, req) => {
      this.clients.add(socket);
      const remoteAddr = req.socket.remoteAddress ?? 'unknown';

      const welcome: WsMessage<{ activeConnections: number; remoteAddr: string }> = {
        type: 'connected',
        timestamp: new Date().toISOString(),
        payload: {
          activeConnections: this.clients.size,
          remoteAddr,
        },
      };
      if (socket.readyState === WebSocket.OPEN) {
        socket.send(JSON.stringify(welcome));
      }

      socket.on('message', (raw) => {
        try {
          const text = raw.toString();
          if (text === 'ping') {
            socket.send(JSON.stringify({ type: 'pong', timestamp: new Date().toISOString() }));
          }
        } catch {
          // Ignore malformed client heartbeat messages
        }
      });

      socket.on('close', () => {
        this.clients.delete(socket);
      });

      socket.on('error', () => {
        this.clients.delete(socket);
      });
    });
  }

  get connectionCount(): number {
    return this.clients.size;
  }

  broadcast<T>(
    type: WsEventType,
    payload: T,
    options?: { entityId?: string; originTerminalId?: string }
  ): void {
    const message: WsMessage<T> = {
      type,
      entityId: options?.entityId,
      originTerminalId: options?.originTerminalId,
      timestamp: new Date().toISOString(),
      payload,
    };
    const serialized = JSON.stringify(message);

    for (const client of this.clients) {
      if (client.readyState === WebSocket.OPEN) {
        client.send(serialized);
      }
    }
  }

  close(): Promise<void> {
    return new Promise((resolve) => {
      for (const client of this.clients) {
        client.terminate();
      }
      this.clients.clear();
      this.wss.close(() => resolve());
    });
  }
}
