import crypto from 'crypto';
import { NextFunction, Request, Response, Router } from 'express';
import { HotelService } from '../services/hotelService';
import { ConflictError, NotFoundError, ValidationError } from '../types';

type AsyncHandler = (req: Request, res: Response, next: NextFunction) => Promise<void>;

const asyncHandler =
  (fn: AsyncHandler) =>
  (req: Request, res: Response, next: NextFunction): void => {
    fn(req, res, next).catch(next);
  };

function getOriginTerminal(req: Request): string | undefined {
  const raw = req.header('x-terminal-id');
  return raw?.trim() || undefined;
}

function requireHotelServiceToken(req: Request, res: Response, next: NextFunction): void {
  const expected = process.env.HOTEL_SERVICE_TOKEN?.trim();
  if (!expected) {
    res.status(503).json({
      error: 'Hotel POS bridge is not configured on this server (HOTEL_SERVICE_TOKEN missing).',
      code: 'SERVICE_UNAVAILABLE',
    });
    return;
  }

  const headerToken = req.header('x-hotel-service-token')?.trim();
  const authHeader = req.header('authorization')?.trim();
  const bearerToken =
    authHeader && authHeader.toLowerCase().startsWith('bearer ')
      ? authHeader.slice(7).trim()
      : undefined;
  const provided = headerToken || bearerToken || '';

  const expectedBuf = Buffer.from(expected, 'utf8');
  const providedBuf = Buffer.from(provided, 'utf8');
  if (
    expectedBuf.length === 0 ||
    expectedBuf.length !== providedBuf.length ||
    !crypto.timingSafeEqual(expectedBuf, providedBuf)
  ) {
    res.status(401).json({
      error: 'Invalid or missing hotel service token',
      code: 'UNAUTHORIZED',
    });
    return;
  }

  next();
}

export function createApiRouter(hotelService: HotelService): Router {
  const router = Router();

  // Bootstrap & Full Sync Snapshot
  router.get(
    '/bootstrap',
    asyncHandler(async (_req, res) => {
      const snapshot = await hotelService.getBootstrapState();
      res.json(snapshot);
    })
  );

  router.post(
    '/sync/bootstrap',
    asyncHandler(async (req, res) => {
      const force = Boolean(req.body?.force);
      const result = await hotelService.seedSnapshot(req.body, {
        force,
        originTerminalId: getOriginTerminal(req),
      });
      res.json(result);
    })
  );

  router.post(
    '/sync/events',
    asyncHandler(async (req, res) => {
      const events = Array.isArray(req.body?.events) ? req.body.events : [];
      const result = await hotelService.replayOfflineSyncEvents(
        events,
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  // Dynamic Floors Management
  router.get(
    '/floors',
    asyncHandler(async (_req, res) => {
      const floors = await hotelService.listFloors();
      res.json(floors);
    })
  );

  router.post(
    '/floors',
    asyncHandler(async (req, res) => {
      const floors = await hotelService.createOrExpandFloors(
        req.body ?? {},
        getOriginTerminal(req)
      );
      res.status(201).json(floors);
    })
  );

  router.delete(
    '/floors/:floorNumber',
    asyncHandler(async (req, res) => {
      const result = await hotelService.deleteFloor(
        Number(req.params.floorNumber),
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  // Centralized Pricing Control (Room Types & Add-On Services)
  router.get(
    '/pricing',
    asyncHandler(async (_req, res) => {
      const catalog = await hotelService.getPricingCatalog();
      res.json(catalog);
    })
  );

  router.get(
    '/pricing/preview',
    asyncHandler(async (req, res) => {
      const roomType = String(req.query.roomType || 'single');
      const preview = await hotelService.previewRoomTypePriceUpdate(roomType);
      res.json(preview);
    })
  );

  router.put(
    '/pricing/room-types/:roomType',
    asyncHandler(async (req, res) => {
      const result = await hotelService.updateRoomTypePrice(
        String(req.params.roomType),
        {
          defaultRate: Number(req.body?.defaultRate),
          defaultBedCount:
            req.body?.defaultBedCount !== undefined
              ? Number(req.body.defaultBedCount)
              : undefined,
          applyToUnbookedRooms: Boolean(req.body?.applyToUnbookedRooms),
          updatedBy: req.body?.updatedBy ?? null,
        },
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  router.post(
    '/pricing/services',
    asyncHandler(async (req, res) => {
      const saved = await hotelService.upsertServicePrice(req.body, getOriginTerminal(req));
      res.status(201).json(saved);
    })
  );

  router.put(
    '/pricing/services/:serviceId',
    asyncHandler(async (req, res) => {
      const saved = await hotelService.upsertServicePrice(
        { ...req.body, id: String(req.params.serviceId) },
        getOriginTerminal(req)
      );
      res.json(saved);
    })
  );

  // POS Bridge Endpoints (Protected by HOTEL_SERVICE_TOKEN)
  router.get(
    '/pos/rooms',
    requireHotelServiceToken,
    asyncHandler(async (req, res) => {
      const status = typeof req.query.status === 'string' ? req.query.status : 'occupied';
      const rooms = await hotelService.getRoomsForPosBridge(status);
      res.json({ rooms });
    })
  );

  router.post(
    '/rooms/:roomNumber/pos-charge',
    requireHotelServiceToken,
    asyncHandler(async (req, res) => {
      const result = await hotelService.applyPosRoomCharge(
        String(req.params.roomNumber),
        req.body ?? {},
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  // Rooms Inventory & Status Operations (Atomic Transactions + SELECT ... FOR UPDATE)
  router.post(
    '/rooms/bulk',
    asyncHandler(async (req, res) => {
      const result = await hotelService.bulkCreateRooms(req.body, getOriginTerminal(req));
      res.status(201).json(result);
    })
  );

  router.post(
    '/rooms',
    asyncHandler(async (req, res) => {
      const room = await hotelService.createRoom(req.body, getOriginTerminal(req));
      res.status(201).json(room);
    })
  );

  router.put(
    '/rooms/:roomNumber',
    asyncHandler(async (req, res) => {
      const room = await hotelService.updateRoom(
        { ...req.body, roomNumber: req.body?.roomNumber ?? req.params.roomNumber },
        getOriginTerminal(req)
      );
      res.json(room);
    })
  );

  router.delete(
    '/rooms/:roomNumber',
    asyncHandler(async (req, res) => {
      const result = await hotelService.deleteRoom(
        String(req.params.roomNumber),
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  router.post(
    '/rooms/:roomNumber/check-in',
    asyncHandler(async (req, res) => {
      const { guest, season, initialDeposit, paymentMethod } = req.body;
      const result = await hotelService.checkInRoom(
        String(req.params.roomNumber),
        guest,
        season || 'standard',
        getOriginTerminal(req),
        {
          initialDeposit: initialDeposit !== undefined ? Number(initialDeposit) : undefined,
          paymentMethod: typeof paymentMethod === 'string' ? paymentMethod : undefined,
        }
      );
      res.json(result);
    })
  );

  router.post(
    '/rooms/:roomNumber/reserve',
    asyncHandler(async (req, res) => {
      const { guest, depositAmount } = req.body;
      const room = await hotelService.reserveRoom(
        String(req.params.roomNumber),
        guest,
        getOriginTerminal(req),
        {
          depositAmount: depositAmount !== undefined ? Number(depositAmount) : undefined,
        }
      );
      res.json(room);
    })
  );

  router.post(
    '/rooms/:roomNumber/cancel-reservation',
    asyncHandler(async (req, res) => {
      const room = await hotelService.cancelReservation(
        String(req.params.roomNumber),
        getOriginTerminal(req)
      );
      res.json(room);
    })
  );

  router.post(
    '/rooms/:roomNumber/check-out',
    asyncHandler(async (req, res) => {
      const paymentMethod =
        typeof req.body?.paymentMethod === 'string' ? req.body.paymentMethod : undefined;
      const result = await hotelService.checkOutRoom(
        String(req.params.roomNumber),
        getOriginTerminal(req),
        paymentMethod
      );
      res.json(result);
    })
  );

  router.post(
    '/rooms/:roomNumber/clean',
    asyncHandler(async (req, res) => {
      const room = await hotelService.markRoomClean(
        String(req.params.roomNumber),
        getOriginTerminal(req)
      );
      res.json(room);
    })
  );

  // Room Service & KDS Dining Orders
  router.post(
    '/rooms/:roomNumber/orders',
    asyncHandler(async (req, res) => {
      const result = await hotelService.addRoomOrder(
        String(req.params.roomNumber),
        req.body.item ?? req.body,
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  router.patch(
    '/rooms/:roomNumber/orders/:orderId',
    asyncHandler(async (req, res) => {
      const quantity = Number(req.body?.quantity ?? 0);
      const result = await hotelService.updateRoomOrderQuantity(
        String(req.params.roomNumber),
        String(req.params.orderId),
        quantity,
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  router.delete(
    '/rooms/:roomNumber/orders/:orderId',
    asyncHandler(async (req, res) => {
      const result = await hotelService.removeRoomOrder(
        String(req.params.roomNumber),
        String(req.params.orderId),
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  router.post(
    '/kds/orders',
    asyncHandler(async (req, res) => {
      const result = await hotelService.placeKdsOrder(req.body, getOriginTerminal(req));
      res.status(201).json(result);
    })
  );

  router.patch(
    '/kds/orders/:orderId/status',
    asyncHandler(async (req, res) => {
      const result = await hotelService.updateKdsOrderStatus(
        String(req.params.orderId),
        String(req.body?.status),
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  // Transportation Bookings
  router.post(
    '/transportation',
    asyncHandler(async (req, res) => {
      const result = await hotelService.bookTransportation(req.body, getOriginTerminal(req));
      res.status(201).json(result);
    })
  );

  // Folios, Payments & 5%-Step Manager Adjustments
  router.post(
    '/folios/:folioId/payments',
    asyncHandler(async (req, res) => {
      const folio = await hotelService.recordFolioPayment(
        String(req.params.folioId),
        req.body,
        getOriginTerminal(req)
      );
      res.json(folio);
    })
  );

  router.patch(
    '/folios/:folioId/adjustments',
    asyncHandler(async (req, res) => {
      const folio = await hotelService.updateFolioAdjustments(
        String(req.params.folioId),
        req.body,
        getOriginTerminal(req)
      );
      res.json(folio);
    })
  );

  // Global Hotel-Wide Campaigns
  router.post(
    '/campaigns',
    asyncHandler(async (req, res) => {
      const result = await hotelService.upsertCampaign(
        req.body,
        true,
        getOriginTerminal(req)
      );
      res.status(201).json(result);
    })
  );

  router.put(
    '/campaigns/:campaignId',
    asyncHandler(async (req, res) => {
      const result = await hotelService.upsertCampaign(
        { ...req.body, id: String(req.params.campaignId) },
        false,
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  router.patch(
    '/campaigns/:campaignId/toggle',
    asyncHandler(async (req, res) => {
      const result = await hotelService.toggleCampaign(
        String(req.params.campaignId),
        Boolean(req.body?.isActive),
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  router.delete(
    '/campaigns/:campaignId',
    asyncHandler(async (req, res) => {
      const result = await hotelService.deleteCampaign(
        String(req.params.campaignId),
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  // Operating Expenses & Petty Cash
  router.post(
    '/expenses',
    asyncHandler(async (req, res) => {
      const result = await hotelService.recordExpense(req.body, getOriginTerminal(req));
      res.status(201).json(result);
    })
  );

  router.delete(
    '/expenses/:expenseId',
    asyncHandler(async (req, res) => {
      const result = await hotelService.deleteExpense(
        String(req.params.expenseId),
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  // Shift Audits & Night Audit Closeout
  router.post(
    '/audits',
    asyncHandler(async (req, res) => {
      const result = await hotelService.recordShiftAudit(req.body, getOriginTerminal(req));
      res.status(201).json(result);
    })
  );

  router.post(
    '/audits/:auditId/reconcile',
    asyncHandler(async (req, res) => {
      const result = await hotelService.closeShiftReconciliation(
        String(req.params.auditId),
        req.body,
        getOriginTerminal(req)
      );
      res.json(result);
    })
  );

  // Error Handling Middleware
  router.use((err: unknown, _req: Request, res: Response, _next: NextFunction) => {
    if (err instanceof ConflictError) {
      res.status(409).json({ error: err.message, code: 'CONFLICT' });
      return;
    }
    if (err instanceof NotFoundError) {
      res.status(404).json({ error: err.message, code: 'NOT_FOUND' });
      return;
    }
    if (err instanceof ValidationError) {
      res.status(400).json({ error: err.message, code: 'VALIDATION_ERROR' });
      return;
    }
    console.error('[LAN API Error]', err);
    res.status(500).json({
      error: err instanceof Error ? err.message : 'Internal server error',
      code: 'INTERNAL_ERROR',
    });
  });

  return router;
}
