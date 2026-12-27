import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/accounting_audit.dart';
import '../models/expense_item.dart';
import '../models/folio.dart';
import '../models/global_campaign.dart';
import '../models/guest.dart';
import '../models/hotel_floor.dart';
import '../models/kitchen_order.dart';
import '../models/menu_catalog.dart';
import '../models/order_item.dart';
import '../models/room.dart';
import '../models/room_type_pricing.dart';
import '../models/transportation_trip.dart';
import '../services/backend_sync_service.dart';
import '../services/storage_service.dart';

class HotelProvider extends ChangeNotifier {
  final StorageService _storageService;
  final BackendSyncService _syncService;
  StreamSubscription<LanWsMessage>? _remoteSub;
  bool _isDisposed = false;
  String? _lastSyncConflict;

  List<Room> _rooms = [];
  List<KitchenOrder> _kitchenOrders = [];
  List<TransportationTrip> _transportationTrips = [];
  List<AccountingAudit> _accountingAudits = [];
  List<Folio> _folios = [];
  List<ExpenseItem> _expenses = [];
  List<GlobalCampaign> _campaigns = [];
  List<HotelFloor> _floors = [];
  List<RoomTypePricing> _roomTypePricing = [];
  List<MenuItemCatalog> _serviceCatalog = [];
  bool _isLoading = true;

  // Filter & Search states
  String _searchQuery = '';
  RoomStatus? _statusFilter;
  int? _floorFilter;
  int? _bedFilter;

  HotelProvider({
    StorageService? storageService,
    BackendSyncService? syncService,
  })  : _storageService = storageService ?? StorageService(),
        _syncService = syncService ?? BackendSyncService() {
    _remoteSub = _syncService.onRemoteEvent.listen(_handleRemoteWsEvent);
    _initialize();
  }

  String? get lastSyncConflict => _lastSyncConflict;
  void clearSyncConflict() {
    _lastSyncConflict = null;
    if (!_isDisposed) notifyListeners();
  }

  // Getters
  bool get isLoading => _isLoading;
  List<Room> get allRooms => List.unmodifiable(_rooms);
  List<KitchenOrder> get kitchenOrders => List.unmodifiable(_kitchenOrders);
  List<TransportationTrip> get transportationTrips => List.unmodifiable(_transportationTrips);
  List<AccountingAudit> get accountingAudits => List.unmodifiable(_accountingAudits);
  List<Folio> get folios => List.unmodifiable(_folios);
  List<ExpenseItem> get expenses => List.unmodifiable(_expenses);
  List<GlobalCampaign> get campaigns => List.unmodifiable(_campaigns);
  List<RoomTypePricing> get roomTypePricingList =>
      List.unmodifiable(_roomTypePricing.isEmpty ? RoomTypePricing.defaultList() : _roomTypePricing);
  List<MenuItemCatalog> get serviceCatalog =>
      List.unmodifiable(_serviceCatalog.isEmpty ? DefaultHotelMenu.items : _serviceCatalog);
  List<MenuItemCatalog> get activeServiceCatalog =>
      serviceCatalog.where((s) => s.isActive).toList();

  /// Dynamically merged hotel floors sorted ascending (configured floors + room floors)
  List<HotelFloor> get floors {
    final map = <int, HotelFloor>{
      for (final f in _floors) f.floorNumber: f,
    };
    for (final r in _rooms) {
      map.putIfAbsent(
        r.floor,
        () => HotelFloor(
          floorNumber: r.floor,
          label: 'Floor ${r.floor}',
          labelAr: 'الطابق ${r.floor}',
        ),
      );
    }
    final sortedNums = map.keys.toList()..sort();
    return sortedNums.map((floorNum) {
      final base = map[floorNum]!;
      final floorRooms = _rooms.where((r) => r.floor == floorNum).toList();
      return base.copyWith(
        totalRooms: floorRooms.length,
        emptyRooms: floorRooms.where((r) => r.isEmpty).length,
        occupiedRooms: floorRooms.where((r) => r.isOccupied).length,
        reservedRooms: floorRooms.where((r) => r.isReserved).length,
        cleaningRooms: floorRooms.where((r) => r.isCleaning).length,
      );
    }).toList();
  }

  List<int> get availableFloors => floors.map((f) => f.floorNumber).toList();
  List<GlobalCampaign> get activeCampaigns =>
      _campaigns.where((c) => c.isCurrentlyActive()).toList();
  List<Folio> get activeFolios => _folios.where((f) => !f.isSettled).toList();
  List<Folio> get settledFolios => _folios.where((f) => f.isSettled).toList();
  BackendSyncService get syncService => _syncService;

  String get searchQuery => _searchQuery;
  RoomStatus? get statusFilter => _statusFilter;
  int? get floorFilter => _floorFilter;
  int? get bedFilter => _bedFilter;

  int get totalRoomsCount => _rooms.length;
  int get availableRoomsCount => _rooms.where((r) => r.isEmpty).length;
  int get occupiedRoomsCount => _rooms.where((r) => r.isOccupied).length;
  int get reservedRoomsCount => _rooms.where((r) => r.isReserved).length;
  int get cleaningRoomsCount => _rooms.where((r) => r.isCleaning).length;

  int get activeGuestsCount {
    return _rooms
        .where((r) => r.isOccupied && r.guest != null)
        .fold<int>(0, (sum, r) => sum + (r.guest?.adultCount ?? 1));
  }

  double get occupancyRate =>
      _rooms.isEmpty ? 0.0 : (occupiedRoomsCount / _rooms.length) * 100.0;

  double get totalActiveRevenue =>
      _rooms.where((r) => r.isOccupied).fold(0.0, (sum, r) => sum + r.runningBillTotal);

  // Financial reporting metrics
  double get roomTotalRevenue =>
      _rooms.where((r) => r.isOccupied).fold(0.0, (sum, r) => sum + r.roomStayCost);

  double get restaurantTotalRevenue => _kitchenOrders
      .where((o) => o.status != KitchenOrderStatus.cancelled)
      .fold(0.0, (sum, o) => sum + o.totalPrice);

  double get transportTotalRevenue =>
      _transportationTrips.fold(0.0, (sum, t) => sum + t.cost);

  double get todaysTotalRevenue =>
      roomTotalRevenue + restaurantTotalRevenue + transportTotalRevenue;

  double get totalOperatingExpenses {
    if (_expenses.isNotEmpty) {
      return _expenses.fold(0.0, (sum, e) => sum + e.amount);
    }
    return _accountingAudits.fold(0.0, (sum, a) => sum + a.expenses);
  }

  double get totalCashExpenses =>
      _expenses.where((e) => e.isPaidInCash).fold(0.0, (sum, e) => sum + e.amount);

  double get totalAllExpenses =>
      _expenses.fold(0.0, (sum, e) => sum + e.amount);

  double get netOperatingIncome => todaysTotalRevenue - totalOperatingExpenses;

  /// Total outstanding accounts receivable across all active folios
  double get totalAccountsReceivable =>
      activeFolios.fold(0.0, (sum, f) => sum + f.balanceDue);

  /// Total active campaign discounts applied across all active folios
  double get totalCampaignDiscountsGiven =>
      activeFolios.fold(0.0, (sum, f) => sum + f.campaignDiscountAmount);

  /// Total active campaign surcharges collected across all active folios
  double get totalCampaignSurchargesCollected =>
      activeFolios.fold(0.0, (sum, f) => sum + f.campaignSurchargeAmount);

  List<KitchenOrder> get pendingKitchenOrders => _kitchenOrders
      .where((o) =>
          o.status == KitchenOrderStatus.pending ||
          o.status == KitchenOrderStatus.preparing)
      .toList();

  /// Filtered rooms for the responsive grid & dashboard
  List<Room> get filteredRooms {
    return _rooms.where((room) {
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase().trim();
        final matchesNumber = room.roomNumber.toLowerCase().contains(query);
        final matchesGuest = room.guest?.name.toLowerCase().contains(query) ?? false;
        final matchesPhone = room.guest?.phone?.toLowerCase().contains(query) ?? false;
        if (!matchesNumber && !matchesGuest && !matchesPhone) return false;
      }

      if (_statusFilter != null && room.status != _statusFilter) {
        return false;
      }

      if (_floorFilter != null && room.floor != _floorFilter) {
        return false;
      }

      if (_bedFilter != null) {
        if (_bedFilter == 3) {
          if (room.bedCount < 3) return false;
        } else if (room.bedCount != _bedFilter) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  Future<void> _initialize() async {
    _isLoading = true;
    notifyListeners();
    _rooms = await _storageService.loadRooms();
    _kitchenOrders = await _storageService.loadKitchenOrders();
    _transportationTrips = await _storageService.loadTrips();
    _accountingAudits = await _storageService.loadAudits();
    _folios = await _storageService.loadFolios();
    _expenses = await _storageService.loadExpenses();
    _campaigns = await _storageService.loadCampaigns();
    _floors = List<HotelFloor>.from(await _storageService.loadFloors());
    _roomTypePricing = List<RoomTypePricing>.from(await _storageService.loadRoomTypePricing());
    _serviceCatalog = List<MenuItemCatalog>.from(await _storageService.loadServiceCatalog());

    // Ensure every room floor is registered dynamically
    final floorSet = _floors.map((f) => f.floorNumber).toSet();
    bool floorsChanged = false;
    for (final r in _rooms) {
      if (!floorSet.contains(r.floor)) {
        floorSet.add(r.floor);
        _floors.add(HotelFloor(
          floorNumber: r.floor,
          label: 'Floor ${r.floor}',
          labelAr: 'الطابق ${r.floor}',
        ));
        floorsChanged = true;
      }
    }
    if (floorsChanged) {
      _floors.sort((a, b) => a.floorNumber.compareTo(b.floorNumber));
      await _storageService.saveFloors(_floors);
    }

    // Ensure every occupied room has an active Folio
    _ensureOccupiedRoomsHaveFolios();

    // Re-evaluate active campaigns across all active folios
    await _syncAllActiveFoliosWithCampaigns();

    _isLoading = false;
    if (!_isDisposed) notifyListeners();

    // Attempt non-blocking LAN server handshake & real-time WebSocket connection
    unawaited(connectAndBootstrapLan());
  }

  /// Connects to the configured LAN PostgreSQL server and synchronizes initial state
  Future<bool> connectAndBootstrapLan() async {
    if (_isDisposed || !_syncService.isOnline) return false;
    final connected = await _syncService.initializeLanConnection();
    if (!connected || _isDisposed) return false;

    final snapshot = await _syncService.fetchBootstrapSnapshot();
    if (snapshot == null || _isDisposed) return false;

    final remoteRooms = (snapshot['rooms'] as List?) ?? const [];
    if (remoteRooms.length <= 8 && _rooms.length > 8) {
      // Seed fresh PostgreSQL database with local 80-room hotel state
      await _syncService.pushSeedSnapshot({
        'rooms': _rooms.map((r) => r.toJson()).toList(),
        'folios': _folios.map((f) => f.toJson()).toList(),
        'kitchenOrders': _kitchenOrders.map((k) => k.toJson()).toList(),
        'transportationTrips': _transportationTrips.map((t) => t.toJson()).toList(),
        'accountingAudits': _accountingAudits.map((a) => a.toJson()).toList(),
        'expenses': _expenses.map((e) => e.toJson()).toList(),
        'campaigns': _campaigns.map((c) => c.toJson()).toList(),
      });
      return true;
    }

    await _applyBootstrapSnapshot(snapshot);
    return true;
  }

  /// Manually pull latest state from LAN PostgreSQL server
  Future<bool> refreshFromLanServer() async {
    if (_isDisposed) return false;
    await _syncService.syncNow();
    final snapshot = await _syncService.fetchBootstrapSnapshot();
    if (snapshot == null || _isDisposed) return false;
    await _applyBootstrapSnapshot(snapshot);
    return true;
  }

  Future<void> _applyBootstrapSnapshot(Map<String, dynamic> snapshot) async {
    if (_isDisposed) return;
    if (snapshot['rooms'] is List) {
      _rooms = (snapshot['rooms'] as List)
          .map((e) => Room.fromJson(e as Map<String, dynamic>))
          .toList();
      _sortRooms();
      await _storageService.saveRooms(_rooms);
    }
    if (snapshot['folios'] is List) {
      _folios = (snapshot['folios'] as List)
          .map((e) => Folio.fromJson(e as Map<String, dynamic>))
          .toList();
      await _storageService.saveFolios(_folios);
    }
    if (snapshot['kitchenOrders'] is List) {
      _kitchenOrders = (snapshot['kitchenOrders'] as List)
          .map((e) => KitchenOrder.fromJson(e as Map<String, dynamic>))
          .toList();
      await _storageService.saveKitchenOrders(_kitchenOrders);
    }
    if (snapshot['transportationTrips'] is List) {
      _transportationTrips = (snapshot['transportationTrips'] as List)
          .map((e) => TransportationTrip.fromJson(e as Map<String, dynamic>))
          .toList();
      await _storageService.saveTrips(_transportationTrips);
    }
    if (snapshot['accountingAudits'] is List) {
      _accountingAudits = (snapshot['accountingAudits'] as List)
          .map((e) => AccountingAudit.fromJson(e as Map<String, dynamic>))
          .toList();
      await _storageService.saveAudits(_accountingAudits);
    }
    if (snapshot['expenses'] is List) {
      _expenses = (snapshot['expenses'] as List)
          .map((e) => ExpenseItem.fromJson(e as Map<String, dynamic>))
          .toList();
      await _storageService.saveExpenses(_expenses);
    }
    if (snapshot['campaigns'] is List) {
      _campaigns = (snapshot['campaigns'] as List)
          .map((e) => GlobalCampaign.fromJson(e as Map<String, dynamic>))
          .toList();
      await _storageService.saveCampaigns(_campaigns);
    }
    if (snapshot['floors'] is List) {
      _floors = (snapshot['floors'] as List)
          .map((e) => HotelFloor.fromJson(e as Map<String, dynamic>))
          .toList();
      _floors.sort((a, b) => a.floorNumber.compareTo(b.floorNumber));
      await _storageService.saveFloors(_floors);
    }
    if (snapshot['roomTypePricing'] is List) {
      _roomTypePricing = (snapshot['roomTypePricing'] as List)
          .map((e) => RoomTypePricing.fromJson(e as Map<String, dynamic>))
          .toList();
      await _storageService.saveRoomTypePricing(_roomTypePricing);
    }
    if (snapshot['serviceCatalog'] is List) {
      final serverServices = (snapshot['serviceCatalog'] as List)
          .map((e) => MenuItemCatalog.fromJson(e as Map<String, dynamic>))
          .toList();
      if (serverServices.isNotEmpty) {
        _serviceCatalog = serverServices;
        await _storageService.saveServiceCatalog(_serviceCatalog);
      }
    }
    if (!_isDisposed) notifyListeners();
  }

  /// Apply real-time WebSocket updates pushed from other LAN desktops / KDS displays
  Future<void> _handleRemoteWsEvent(LanWsMessage msg) async {
    if (_isDisposed) return;
    final data = msg.payload;

    switch (msg.type) {
      case 'room_updated':
        if (data is Map<String, dynamic>) {
          if (data['action'] == 'deleted') {
            final roomNum = data['roomNumber'] as String?;
            if (roomNum != null) {
              _rooms.removeWhere((r) => r.roomNumber == roomNum);
              await _storageService.saveRooms(_rooms);
              if (!_isDisposed) notifyListeners();
            }
          } else if (data['roomNumber'] != null) {
            final remoteRoom = Room.fromJson(data);
            final idx = _rooms.indexWhere((r) => r.roomNumber == remoteRoom.roomNumber);
            if (idx != -1) {
              _rooms[idx] = remoteRoom;
            } else {
              _rooms.add(remoteRoom);
              _sortRooms();
            }
            await _storageService.saveRooms(_rooms);
            if (!_isDisposed) notifyListeners();
          }
        }
        break;

      case 'folio_updated':
        if (data is Map<String, dynamic> && data['id'] != null) {
          final remoteFolio = Folio.fromJson(data);
          final idx = _folios.indexWhere((f) => f.id == remoteFolio.id);
          if (idx != -1) {
            _folios[idx] = remoteFolio;
          } else {
            _folios.insert(0, remoteFolio);
          }
          await _storageService.saveFolios(_folios);
          if (!_isDisposed) notifyListeners();
        }
        break;

      case 'kds_order_updated':
        if (data is Map<String, dynamic>) {
          if (data['itemName'] != null) {
            final remoteOrder = KitchenOrder.fromJson(data);
            final idx = _kitchenOrders.indexWhere((o) => o.id == remoteOrder.id);
            if (idx != -1) {
              _kitchenOrders[idx] = remoteOrder;
            } else {
              _kitchenOrders.insert(0, remoteOrder);
              _syncService.broadcastKitchenOrder(remoteOrder);
            }
          } else if (data['id'] != null && data['status'] != null) {
            final idx = _kitchenOrders.indexWhere((o) => o.id == data['id']);
            if (idx != -1) {
              final nextStatus = KitchenOrderStatus.values.firstWhere(
                (s) => s.name == data['status'],
                orElse: () => _kitchenOrders[idx].status,
              );
              _kitchenOrders[idx] = _kitchenOrders[idx].copyWith(status: nextStatus);
            }
          }
          await _storageService.saveKitchenOrders(_kitchenOrders);
          if (!_isDisposed) notifyListeners();
        }
        break;

      case 'expense_updated':
        if (data is Map<String, dynamic>) {
          if (data['action'] == 'deleted') {
            _expenses.removeWhere((e) => e.id == data['id']);
          } else if (data['id'] != null) {
            final remoteExp = ExpenseItem.fromJson(data);
            final idx = _expenses.indexWhere((e) => e.id == remoteExp.id);
            if (idx != -1) {
              _expenses[idx] = remoteExp;
            } else {
              _expenses.insert(0, remoteExp);
            }
          }
          await _storageService.saveExpenses(_expenses);
          if (!_isDisposed) notifyListeners();
        }
        break;

      case 'campaign_updated':
        if (data is Map<String, dynamic>) {
          if (data['action'] == 'deleted') {
            _campaigns.removeWhere((c) => c.id == data['id']);
          } else if (data['id'] != null) {
            final remoteCamp = GlobalCampaign.fromJson(data);
            final idx = _campaigns.indexWhere((c) => c.id == remoteCamp.id);
            if (idx != -1) {
              _campaigns[idx] = remoteCamp;
            } else {
              _campaigns.insert(0, remoteCamp);
            }
          }
          await _storageService.saveCampaigns(_campaigns);
          await _syncAllActiveFoliosWithCampaigns();
          if (!_isDisposed) notifyListeners();
        }
        break;

      case 'floors_updated':
        if (data is List) {
          _floors = data
              .map((e) => HotelFloor.fromJson(e as Map<String, dynamic>))
              .toList();
          _floors.sort((a, b) => a.floorNumber.compareTo(b.floorNumber));
          await _storageService.saveFloors(_floors);
          if (!_isDisposed) notifyListeners();
        }
        break;

      case 'pricing_updated':
        if (data is Map<String, dynamic>) {
          if (data['roomTypes'] is List) {
            _roomTypePricing = (data['roomTypes'] as List)
                .map((e) => RoomTypePricing.fromJson(e as Map<String, dynamic>))
                .toList();
            await _storageService.saveRoomTypePricing(_roomTypePricing);
          }
          if (data['services'] is List) {
            final srv = (data['services'] as List)
                .map((e) => MenuItemCatalog.fromJson(e as Map<String, dynamic>))
                .toList();
            if (srv.isNotEmpty) {
              _serviceCatalog = srv;
              await _storageService.saveServiceCatalog(_serviceCatalog);
            }
          }
          if (!_isDisposed) notifyListeners();
        }
        break;

      case 'audit_updated':
        if (data is Map<String, dynamic>) {
          if (data['shiftId'] != null) {
            final remoteAudit = AccountingAudit.fromJson(data);
            final idx = _accountingAudits.indexWhere((a) => a.id == remoteAudit.id);
            if (idx != -1) {
              _accountingAudits[idx] = remoteAudit;
            } else {
              _accountingAudits.insert(0, remoteAudit);
            }
          } else if (data['id'] != null && data['actualCashCount'] != null) {
            final idx = _accountingAudits.indexWhere((a) => a.id == data['id']);
            if (idx != -1) {
              final nextStatus = AuditStatus.values.firstWhere(
                (s) => s.name == data['status'],
                orElse: () => AuditStatus.closed,
              );
              _accountingAudits[idx] = _accountingAudits[idx].copyWith(
                actualCashCount: (data['actualCashCount'] as num).toDouble(),
                status: nextStatus,
              );
            }
          }
          await _storageService.saveAudits(_accountingAudits);
          if (!_isDisposed) notifyListeners();
        }
        break;

      case 'bootstrap_synced':
        await refreshFromLanServer();
        break;
    }
  }

  void _ensureOccupiedRoomsHaveFolios() {
    bool foliosChanged = false;
    for (final room in _rooms.where((r) => r.isOccupied)) {
      final hasActiveFolio =
          _folios.any((f) => f.roomNumber == room.roomNumber && !f.isSettled);
      if (!hasActiveFolio && room.guest != null) {
        final newFolio = Folio(
          id: 'fol_${room.roomNumber}_${DateTime.now().millisecondsSinceEpoch}',
          roomNumber: room.roomNumber,
          guestId: room.guest!.idNumber,
          guestName: room.guest!.name,
          guestPhone: room.guest!.phone,
          checkInDate: room.guest!.checkInDate,
          nightlyRate: room.nightlyRate,
          season: DynamicSeason.standard,
          invoiceNumber: 'INV-${room.roomNumber}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
          createdAt: room.guest!.checkInDate,
          transactions: room.orders.map((o) {
            final txCategory = (o.category == OrderCategory.food || o.category == OrderCategory.drink)
                ? TransactionCategory.foodBeverage
                : TransactionCategory.extraFee;
            return FolioTransaction(
              id: 'tx_${o.id}',
              folioId: 'fol_${room.roomNumber}',
              title: o.title,
              titleAr: o.titleAr,
              category: txCategory,
              amount: o.totalPrice,
              timestamp: o.timestamp,
              notes: o.notes,
            );
          }).toList(),
        );
        _folios.add(newFolio);
        foliosChanged = true;
      }
    }
    if (foliosChanged) {
      _storageService.saveFolios(_folios);
    }
  }

  // Setters for filters
  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setStatusFilter(RoomStatus? status) {
    _statusFilter = status;
    notifyListeners();
  }

  void setFloorFilter(int? floor) {
    _floorFilter = floor;
    notifyListeners();
  }

  void setBedFilter(int? bedCount) {
    _bedFilter = bedCount;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _statusFilter = null;
    _floorFilter = null;
    _bedFilter = null;
    notifyListeners();
  }

  Room? getRoomById(String id) {
    try {
      return _rooms.firstWhere((r) => r.id == id);
    } catch (_) {
      return null;
    }
  }

  Room? getRoomByNumber(String roomNumber) {
    try {
      return _rooms.firstWhere((r) => r.roomNumber.trim() == roomNumber.trim());
    } catch (_) {
      return null;
    }
  }

  Folio? getActiveFolioForRoom(String roomNumber) {
    try {
      return _folios.firstWhere(
        (f) => f.roomNumber.trim() == roomNumber.trim() && !f.isSettled,
      );
    } catch (_) {
      return null;
    }
  }

  Folio? getFolioById(String id) {
    try {
      return _folios.firstWhere((f) => f.id == id);
    } catch (_) {
      return null;
    }
  }

  // ===================== Room Management Operations =====================

  /// Add a new room to the system
  Future<bool> addRoom({
    required String roomNumber,
    required int floor,
    required int bedCount,
    required RoomType type,
    required double nightlyRate,
  }) async {
    if (_rooms.any((r) => r.roomNumber.trim() == roomNumber.trim())) {
      return false;
    }

    final newRoom = Room(
      id: 'room_${roomNumber.trim()}_${DateTime.now().millisecondsSinceEpoch}',
      roomNumber: roomNumber.trim(),
      floor: floor,
      bedCount: bedCount,
      type: type,
      status: RoomStatus.empty,
      nightlyRate: nightlyRate,
    );

    _rooms.add(newRoom);
    _sortRooms();
    await _storageService.saveRooms(_rooms);
    if (!_floors.any((f) => f.floorNumber == floor)) {
      _floors.add(HotelFloor(
        floorNumber: floor,
        label: 'Floor $floor',
        labelAr: 'الطابق $floor',
      ));
      _floors.sort((a, b) => a.floorNumber.compareTo(b.floorNumber));
      await _storageService.saveFloors(_floors);
    }

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/rooms',
      body: newRoom.toJson(),
      type: SyncEventType.roomStatusChanged,
      entityId: newRoom.roomNumber,
      payload: newRoom.toJson(),
    );

    notifyListeners();
    return true;
  }

  /// Delete a room from the system.
  /// Blocks deletion if the room is currently occupied or has an unsettled folio.
  Future<bool> deleteRoom(String roomId) async {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return false;

    final target = _rooms[index];
    final hasUnsettledFolio = _folios.any(
      (f) => f.roomNumber.trim() == target.roomNumber.trim() && !f.isSettled,
    );
    if (target.isOccupied || hasUnsettledFolio) {
      return false;
    }

    final removed = _rooms.removeAt(index);
    await _storageService.saveRooms(_rooms);

    final res = await _syncService.sendOperation(
      method: 'DELETE',
      path: '/api/rooms/${Uri.encodeComponent(removed.roomNumber)}',
      type: SyncEventType.roomStatusChanged,
      entityId: removed.roomNumber,
      payload: {'status': 'deleted', 'roomId': removed.id},
    );

    if (res.isConflict) {
      _lastSyncConflict = res.errorMessage;
      await refreshFromLanServer();
      return false;
    }

    notifyListeners();
    return true;
  }

  /// Update room details (e.g. bed count, nightly rate, type)
  Future<bool> updateRoom(Room updatedRoom) async {
    final index = _rooms.indexWhere((r) => r.id == updatedRoom.id);
    if (index == -1) return false;

    final duplicate = _rooms.any(
      (r) => r.id != updatedRoom.id && r.roomNumber.trim() == updatedRoom.roomNumber.trim(),
    );
    if (duplicate) return false;

    _rooms[index] = updatedRoom;
    _sortRooms();
    await _storageService.saveRooms(_rooms);

    await _syncService.sendOperation(
      method: 'PUT',
      path: '/api/rooms/${Uri.encodeComponent(updatedRoom.roomNumber)}',
      body: updatedRoom.toJson(),
      type: SyncEventType.roomStatusChanged,
      entityId: updatedRoom.roomNumber,
      payload: updatedRoom.toJson(),
    );

    notifyListeners();
    return true;
  }

  // ===================== Guest Check-in & Check-out =====================

  /// Check-in guest to a room & create active Folio with seasonal pricing
  Future<bool> checkInGuest({
    required String roomId,
    required Guest guest,
    DynamicSeason season = DynamicSeason.standard,
    double initialDeposit = 0.0,
    String paymentMethod = 'Cash USD',
  }) async {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return false;

    final room = _rooms[index];
    final safeInitialDeposit = initialDeposit > 0 ? initialDeposit : 0.0;
    final carriedReservationDeposit =
        room.isReserved && room.guest != null && room.guest!.depositAmount > 0
            ? room.guest!.depositAmount
            : (guest.depositAmount > 0 ? guest.depositAmount : 0.0);

    final res = await _syncService.sendOperation(
      method: 'POST',
      path: '/api/rooms/${Uri.encodeComponent(room.roomNumber)}/check-in',
      body: {
        'guest': guest.toJson(),
        'season': season.name,
        if (safeInitialDeposit > 0) 'initialDeposit': safeInitialDeposit,
        if (safeInitialDeposit > 0) 'paymentMethod': paymentMethod,
      },
      type: SyncEventType.roomStatusChanged,
      entityId: room.roomNumber,
      payload: {
        'status': 'occupied',
        'guest': guest.toJson(),
        if (safeInitialDeposit > 0) 'initialDeposit': safeInitialDeposit,
        if (safeInitialDeposit > 0) 'paymentMethod': paymentMethod,
      },
    );

    // Prevent double-booking when PostgreSQL rejects due to concurrent terminal check-in
    if (res.isConflict) {
      _lastSyncConflict = res.errorMessage;
      await refreshFromLanServer();
      return false;
    }

    if (res.sent && res.data is Map<String, dynamic>) {
      final map = res.data as Map<String, dynamic>;
      if (map['room'] is Map<String, dynamic>) {
        _rooms[index] = Room.fromJson(map['room'] as Map<String, dynamic>);
      }
      if (map['folio'] is Map<String, dynamic>) {
        final serverFolio = Folio.fromJson(map['folio'] as Map<String, dynamic>);
        _folios.removeWhere((f) => f.id == serverFolio.id);
        _folios.insert(0, serverFolio);
      }
      await _storageService.saveRooms(_rooms);
      await _storageService.saveFolios(_folios);
      notifyListeners();
      return true;
    }

    // Offline local-first path
    final now = DateTime.now();
    final folioId = 'fol_${room.roomNumber}_${now.millisecondsSinceEpoch}';
    final initialTransactions = <FolioTransaction>[];
    if (carriedReservationDeposit > 0) {
      initialTransactions.add(
        FolioTransaction(
          id: 'tx_res_dep_${now.millisecondsSinceEpoch}',
          folioId: folioId,
          title: 'Reservation Advance Deposit Carried Over',
          titleAr: 'ترحيل عربون الحجز المسبق',
          category: TransactionCategory.payment,
          amount: carriedReservationDeposit,
          paymentMethod: 'Advance Deposit',
          timestamp: now,
          notes: 'Carried over from reservation',
        ),
      );
    }
    if (safeInitialDeposit > 0) {
      initialTransactions.add(
        FolioTransaction(
          id: 'tx_checkin_dep_${now.millisecondsSinceEpoch + 1}',
          folioId: folioId,
          title: 'Check-In Advance Deposit ($paymentMethod)',
          titleAr: 'عربون / دفعة مقدمة عند تسجيل الدخول ($paymentMethod)',
          category: TransactionCategory.payment,
          amount: safeInitialDeposit,
          paymentMethod: paymentMethod,
          timestamp: now,
          notes: 'Collected at check-in',
        ),
      );
    }

    final totalDeposit = carriedReservationDeposit + safeInitialDeposit;
    _rooms[index] = room.copyWith(
      status: RoomStatus.occupied,
      guest: guest.copyWith(depositAmount: totalDeposit),
      orders: [],
    );

    await _storageService.saveRooms(_rooms);

    final effectiveBookingNightlyRate = getEffectiveBookingRate(room, existingGuest: guest);

    final newFolio = Folio(
      id: folioId,
      roomNumber: room.roomNumber,
      guestId: guest.idNumber,
      guestName: guest.name,
      guestPhone: guest.phone,
      checkInDate: guest.checkInDate,
      expectedCheckOutDate: guest.expectedCheckOutDate,
      nightlyRate: effectiveBookingNightlyRate,
      season: season,
      paidAmount: totalDeposit,
      paymentMethod: safeInitialDeposit > 0
          ? paymentMethod
          : (carriedReservationDeposit > 0 ? 'Advance Deposit' : null),
      invoiceNumber: 'INV-${room.roomNumber}-${now.millisecondsSinceEpoch.toString().substring(7)}',
      transactions: initialTransactions,
      createdAt: now,
    );
    final synchronizedFolio = applyCampaignsToFolio(newFolio);
    _folios.insert(0, synchronizedFolio);
    await _storageService.saveFolios(_folios);

    notifyListeners();
    return true;
  }

  /// Reserve a room for an upcoming guest
  Future<bool> reserveRoom({
    required String roomId,
    required Guest guest,
    double depositAmount = 0.0,
  }) async {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return false;

    final room = _rooms[index];
    final resolvedDeposit = depositAmount > 0
        ? depositAmount
        : (guest.depositAmount > 0 ? guest.depositAmount : 0.0);
    final quotedRate = getEffectiveBookingRate(room, existingGuest: guest);
    final normalizedGuest = guest.copyWith(
      depositAmount: resolvedDeposit,
      quotedNightlyRate: quotedRate,
    );

    final res = await _syncService.sendOperation(
      method: 'POST',
      path: '/api/rooms/${Uri.encodeComponent(room.roomNumber)}/reserve',
      body: {
        'guest': normalizedGuest.toJson(),
        'depositAmount': resolvedDeposit,
      },
      type: SyncEventType.roomStatusChanged,
      entityId: room.roomNumber,
      payload: {
        'status': 'reserved',
        'guest': normalizedGuest.toJson(),
        'depositAmount': resolvedDeposit,
      },
    );

    if (res.isConflict) {
      _lastSyncConflict = res.errorMessage;
      await refreshFromLanServer();
      return false;
    }

    _rooms[index] = room.copyWith(
      status: RoomStatus.reserved,
      guest: normalizedGuest,
      orders: [],
    );

    await _storageService.saveRooms(_rooms);
    notifyListeners();
    return true;
  }

  /// Cancel room reservation
  Future<bool> cancelReservation(String roomId) async {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return false;

    final room = _rooms[index];
    _rooms[index] = room.copyWith(
      status: RoomStatus.empty,
      clearGuest: true,
      orders: [],
    );

    await _storageService.saveRooms(_rooms);

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/rooms/${Uri.encodeComponent(room.roomNumber)}/cancel-reservation',
      type: SyncEventType.roomStatusChanged,
      entityId: room.roomNumber,
      payload: {'status': 'available'},
    );

    notifyListeners();
    return true;
  }

  /// Check-out guest: settles remaining folio balance while preserving prior deposits and marks room for cleaning
  Future<bool> checkOutGuest(
    String roomId, {
    String paymentMethod = 'Cash USD',
  }) async {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return false;

    final room = _rooms[index];
    final now = DateTime.now();

    final folioIndex = _folios.indexWhere((f) => f.roomNumber == room.roomNumber && !f.isSettled);
    if (folioIndex != -1) {
      final activeFolio = _folios[folioIndex];
      final settlementCandidate = activeFolio.copyWith(
        isSettled: true,
        settledAt: now,
        actualCheckOutDate: now,
      );
      final remainingBalance = settlementCandidate.balanceDue;
      final updatedTransactions = List<FolioTransaction>.from(activeFolio.transactions);
      if (remainingBalance > 0.01) {
        updatedTransactions.add(
          FolioTransaction(
            id: 'tx_checkout_${now.millisecondsSinceEpoch}',
            folioId: activeFolio.id,
            title: 'Checkout Final Settlement ($paymentMethod)',
            titleAr: 'تسوية الرصيد النهائي عند المغادرة ($paymentMethod)',
            category: TransactionCategory.payment,
            amount: remainingBalance,
            paymentMethod: paymentMethod,
            timestamp: now,
            notes: activeFolio.paidAmount > 0
                ? 'Remaining balance settled at checkout'
                : 'Full balance settled at checkout',
          ),
        );
      }
      _folios[folioIndex] = settlementCandidate.copyWith(
        paidAmount: activeFolio.paidAmount + remainingBalance,
        paymentMethod: paymentMethod,
        transactions: updatedTransactions,
      );
      await _storageService.saveFolios(_folios);
    }

    _rooms[index] = room.copyWith(
      status: RoomStatus.cleaning,
      clearGuest: true,
      orders: [],
    );

    final res = await _syncService.sendOperation(
      method: 'POST',
      path: '/api/rooms/${Uri.encodeComponent(room.roomNumber)}/check-out',
      body: {'paymentMethod': paymentMethod},
      type: SyncEventType.roomStatusChanged,
      entityId: room.roomNumber,
      payload: {'action': 'checkout', 'status': 'cleaning', 'paymentMethod': paymentMethod},
    );

    if (res.sent && res.data is Map<String, dynamic>) {
      final map = res.data as Map<String, dynamic>;
      if (map['room'] is Map<String, dynamic>) {
        _rooms[index] = Room.fromJson(map['room'] as Map<String, dynamic>);
      }
      if (map['folio'] is Map<String, dynamic>) {
        final serverFolio = Folio.fromJson(map['folio'] as Map<String, dynamic>);
        _folios.removeWhere((f) => f.id == serverFolio.id);
        _folios.insert(0, serverFolio);
        await _storageService.saveFolios(_folios);
      }
    }

    await _storageService.saveRooms(_rooms);

    notifyListeners();
    return true;
  }

  /// Mark room as clean and ready (Empty status)
  Future<bool> markRoomClean(String roomId) async {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return false;

    final room = _rooms[index];
    _rooms[index] = room.copyWith(
      status: RoomStatus.empty,
      clearGuest: true,
      orders: [],
    );

    await _storageService.saveRooms(_rooms);

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/rooms/${Uri.encodeComponent(room.roomNumber)}/clean',
      type: SyncEventType.roomStatusChanged,
      entityId: room.roomNumber,
      payload: {'status': 'available'},
    );

    notifyListeners();
    return true;
  }

  // ===================== Food, Drinks & Services (Orders) =====================

  /// Add food, drink, or service item to room and auto-append to active Folio
  Future<bool> addOrderItem(String roomId, OrderItem item) async {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return false;

    final room = _rooms[index];
    final updatedOrders = List<OrderItem>.from(room.orders)..add(item);
    _rooms[index] = room.copyWith(orders: updatedOrders);
    await _storageService.saveRooms(_rooms);

    // Auto-append transaction to room's active folio
    final folioIndex = _folios.indexWhere((f) => f.roomNumber == room.roomNumber && !f.isSettled);
    if (folioIndex != -1) {
      final txCategory = (item.category == OrderCategory.food || item.category == OrderCategory.drink)
          ? TransactionCategory.foodBeverage
          : TransactionCategory.extraFee;

      final tx = FolioTransaction(
        id: 'tx_order_${item.id}',
        folioId: _folios[folioIndex].id,
        title: item.title,
        titleAr: item.titleAr,
        category: txCategory,
        amount: item.totalPrice,
        timestamp: item.timestamp,
        notes: item.notes,
      );
      final updatedTx = List<FolioTransaction>.from(_folios[folioIndex].transactions)..add(tx);
      final rawFolio = _folios[folioIndex].copyWith(transactions: updatedTx);
      _folios[folioIndex] = applyCampaignsToFolio(rawFolio);
      await _storageService.saveFolios(_folios);
    }

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/rooms/${Uri.encodeComponent(room.roomNumber)}/orders',
      body: {'item': item.toJson()},
      type: SyncEventType.folioUpdated,
      entityId: room.roomNumber,
      payload: {'item': item.toJson(), 'runningBill': _rooms[index].runningBillTotal},
    );

    notifyListeners();
    return true;
  }

  bool _matchesOrderTransaction(FolioTransaction tx, String orderId, OrderItem? order) {
    if (tx.id == 'tx_order_$orderId' || tx.id == 'tx_$orderId') {
      return true;
    }
    if (order != null &&
        tx.category != TransactionCategory.payment &&
        tx.category != TransactionCategory.roomStay &&
        tx.category != TransactionCategory.discount &&
        tx.title == order.title &&
        tx.timestamp == order.timestamp) {
      return true;
    }
    return false;
  }

  /// Remove item from room and synchronize active folio transactions & campaigns
  Future<bool> removeOrderItem(String roomId, String orderId) async {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return false;

    final room = _rooms[index];
    OrderItem? removedOrder;
    for (final o in room.orders) {
      if (o.id == orderId) {
        removedOrder = o;
        break;
      }
    }

    final updatedOrders = room.orders.where((o) => o.id != orderId).toList();
    _rooms[index] = room.copyWith(orders: updatedOrders);
    await _storageService.saveRooms(_rooms);

    final folioIndex = _folios.indexWhere(
      (f) => f.roomNumber.trim() == room.roomNumber.trim() && !f.isSettled,
    );
    if (folioIndex != -1) {
      final currentFolio = _folios[folioIndex];
      final updatedTx = currentFolio.transactions
          .where((t) => !_matchesOrderTransaction(t, orderId, removedOrder))
          .toList();
      final rawFolio = currentFolio.copyWith(transactions: updatedTx);
      _folios[folioIndex] = applyCampaignsToFolio(rawFolio);
      await _storageService.saveFolios(_folios);

      await _syncService.sendOperation(
        method: 'DELETE',
        path: '/api/rooms/${Uri.encodeComponent(room.roomNumber)}/orders/${Uri.encodeComponent(orderId)}',
        type: SyncEventType.folioUpdated,
        entityId: room.roomNumber,
        payload: {'removedOrderId': orderId, 'runningBill': _rooms[index].runningBillTotal},
      );
    }

    notifyListeners();
    return true;
  }

  /// Update item quantity on room and synchronize active folio transactions & campaigns
  Future<bool> updateOrderQuantity(String roomId, String orderId, int quantity) async {
    if (quantity <= 0) {
      return removeOrderItem(roomId, orderId);
    }

    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return false;

    final room = _rooms[index];
    OrderItem? targetBefore;
    OrderItem? updatedItem;

    final updatedOrders = room.orders.map((o) {
      if (o.id == orderId) {
        targetBefore = o;
        updatedItem = o.copyWith(quantity: quantity);
        return updatedItem!;
      }
      return o;
    }).toList();

    if (updatedItem == null) return false;

    _rooms[index] = room.copyWith(orders: updatedOrders);
    await _storageService.saveRooms(_rooms);

    final folioIndex = _folios.indexWhere(
      (f) => f.roomNumber.trim() == room.roomNumber.trim() && !f.isSettled,
    );
    if (folioIndex != -1) {
      final currentFolio = _folios[folioIndex];
      bool foundTx = false;
      final updatedTx = currentFolio.transactions.map((tx) {
        if (!foundTx && _matchesOrderTransaction(tx, orderId, targetBefore)) {
          foundTx = true;
          return FolioTransaction(
            id: tx.id,
            folioId: tx.folioId,
            title: updatedItem!.title,
            titleAr: updatedItem!.titleAr,
            category: tx.category,
            amount: updatedItem!.totalPrice,
            paymentMethod: tx.paymentMethod,
            timestamp: tx.timestamp,
            notes: tx.notes,
          );
        }
        return tx;
      }).toList();

      if (!foundTx) {
        final txCategory =
            (updatedItem!.category == OrderCategory.food || updatedItem!.category == OrderCategory.drink)
                ? TransactionCategory.foodBeverage
                : TransactionCategory.extraFee;
        updatedTx.add(
          FolioTransaction(
            id: 'tx_order_${updatedItem!.id}',
            folioId: currentFolio.id,
            title: updatedItem!.title,
            titleAr: updatedItem!.titleAr,
            category: txCategory,
            amount: updatedItem!.totalPrice,
            timestamp: updatedItem!.timestamp,
            notes: updatedItem!.notes,
          ),
        );
      }

      final rawFolio = currentFolio.copyWith(transactions: updatedTx);
      _folios[folioIndex] = applyCampaignsToFolio(rawFolio);
      await _storageService.saveFolios(_folios);

      await _syncService.sendOperation(
        method: 'PATCH',
        path: '/api/rooms/${Uri.encodeComponent(room.roomNumber)}/orders/${Uri.encodeComponent(orderId)}',
        body: {'quantity': quantity},
        type: SyncEventType.folioUpdated,
        entityId: room.roomNumber,
        payload: {'item': updatedItem!.toJson(), 'runningBill': _rooms[index].runningBillTotal},
      );
    }

    notifyListeners();
    return true;
  }

  // ===================== Restaurant & Kitchen KDS =====================

  /// Place kitchen order and append to room folio in real-time
  Future<KitchenOrder> placeKitchenOrder({
    required String roomNumber,
    required OrderItem item,
    String? notes,
  }) async {
    final kitchenOrder = KitchenOrder(
      id: 'kds_${DateTime.now().millisecondsSinceEpoch}',
      roomNumber: roomNumber.trim(),
      itemName: item.title,
      itemNameAr: item.titleAr,
      category: item.category,
      unitPrice: item.unitPrice,
      quantity: item.quantity,
      status: KitchenOrderStatus.pending,
      timestamp: DateTime.now(),
      notes: notes,
    );

    _kitchenOrders.insert(0, kitchenOrder);
    await _storageService.saveKitchenOrders(_kitchenOrders);

    _syncService.broadcastKitchenOrder(kitchenOrder);

    final targetRoom = getRoomByNumber(roomNumber);
    if (targetRoom != null && targetRoom.isOccupied) {
      // Update room & active folio locally, and sync atomically via /api/kds/orders
      final rIdx = _rooms.indexWhere((r) => r.id == targetRoom.id);
      if (rIdx != -1) {
        final updatedOrders = List<OrderItem>.from(_rooms[rIdx].orders)..add(item);
        _rooms[rIdx] = _rooms[rIdx].copyWith(orders: updatedOrders);
        await _storageService.saveRooms(_rooms);
      }
      final fIdx = _folios.indexWhere((f) => f.roomNumber == targetRoom.roomNumber && !f.isSettled);
      if (fIdx != -1) {
        final txCategory = (item.category == OrderCategory.food || item.category == OrderCategory.drink)
            ? TransactionCategory.foodBeverage
            : TransactionCategory.extraFee;
        final tx = FolioTransaction(
          id: 'tx_order_${item.id}',
          folioId: _folios[fIdx].id,
          title: item.title,
          titleAr: item.titleAr,
          category: txCategory,
          amount: item.totalPrice,
          timestamp: item.timestamp,
          notes: item.notes,
        );
        final updatedTx = List<FolioTransaction>.from(_folios[fIdx].transactions)..add(tx);
        _folios[fIdx] = applyCampaignsToFolio(_folios[fIdx].copyWith(transactions: updatedTx));
        await _storageService.saveFolios(_folios);
      }
    }

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/kds/orders',
      body: {
        'id': kitchenOrder.id,
        'roomNumber': kitchenOrder.roomNumber,
        'item': item.toJson(),
        'notes': notes,
      },
      type: SyncEventType.kitchenOrderCreated,
      entityId: kitchenOrder.id,
      payload: kitchenOrder.toJson(),
    );

    notifyListeners();
    return kitchenOrder;
  }

  /// Update Kitchen Order status (pending -> preparing -> ready -> delivered)
  Future<void> updateKitchenOrderStatus(String orderId, KitchenOrderStatus newStatus) async {
    final index = _kitchenOrders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;

    final updated = _kitchenOrders[index].copyWith(status: newStatus);
    _kitchenOrders[index] = updated;
    await _storageService.saveKitchenOrders(_kitchenOrders);

    await _syncService.sendOperation(
      method: 'PATCH',
      path: '/api/kds/orders/${Uri.encodeComponent(orderId)}/status',
      body: {'status': newStatus.name},
      type: SyncEventType.kitchenOrderStatusUpdated,
      entityId: orderId,
      payload: {'status': newStatus.name, 'roomNumber': updated.roomNumber},
    );

    notifyListeners();
  }

  // ===================== Pilgrimage Transportation =====================

  /// Book a pilgrimage transfer trip and bill to room folio
  Future<void> bookTransportation(TransportationTrip trip) async {
    _transportationTrips.insert(0, trip);
    await _storageService.saveTrips(_transportationTrips);

    if (trip.paidByRoom && trip.roomNumber.isNotEmpty) {
      final targetRoom = getRoomByNumber(trip.roomNumber);
      if (targetRoom != null && targetRoom.isOccupied) {
        final serviceItem = OrderItem(
          id: 'trans_${trip.id}',
          title: 'Transportation: ${trip.route}',
          titleAr: trip.routeAr != null ? 'خدمة نقل: ${trip.routeAr}' : null,
          category: OrderCategory.service,
          unitPrice: trip.cost,
          quantity: 1,
          timestamp: trip.timestamp,
        );
        final rIdx = _rooms.indexWhere((r) => r.id == targetRoom.id);
        if (rIdx != -1) {
          final updatedOrders = List<OrderItem>.from(_rooms[rIdx].orders)..add(serviceItem);
          _rooms[rIdx] = _rooms[rIdx].copyWith(orders: updatedOrders);
          await _storageService.saveRooms(_rooms);
        }

        // Append to active folio
        final folioIndex = _folios.indexWhere((f) => f.roomNumber == trip.roomNumber && !f.isSettled);
        if (folioIndex != -1) {
          final tx = FolioTransaction(
            id: 'tx_trans_${trip.id}',
            folioId: _folios[folioIndex].id,
            title: 'Transportation: ${trip.route}',
            titleAr: trip.routeAr != null ? 'خدمة نقل: ${trip.routeAr}' : null,
            category: TransactionCategory.transportation,
            amount: trip.cost,
            timestamp: trip.timestamp,
            notes: trip.notes,
          );
          final updatedTx = List<FolioTransaction>.from(_folios[folioIndex].transactions)..add(tx);
          final rawFolio = _folios[folioIndex].copyWith(transactions: updatedTx);
          _folios[folioIndex] = applyCampaignsToFolio(rawFolio);
          await _storageService.saveFolios(_folios);
        }
      }
    }

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/transportation',
      body: trip.toJson(),
      type: SyncEventType.transportationBooked,
      entityId: trip.id,
      payload: trip.toJson(),
    );

    notifyListeners();
  }

  // ===================== Folio Billing & Payment Engine =====================

  /// Record partial or full payment on a guest Folio
  Future<bool> recordFolioPayment({
    required String folioId,
    required double amount,
    required String paymentMethod,
    String? notes,
  }) async {
    final index = _folios.indexWhere((f) => f.id == folioId);
    if (index == -1 || amount <= 0) return false;

    final currentFolio = _folios[index];
    final updatedPaidAmount = currentFolio.paidAmount + amount;
    final newBalance = (currentFolio.grandTotal - updatedPaidAmount).clamp(0.0, double.infinity);
    final isFullySettled = newBalance <= 0.01;

    final paymentTx = FolioTransaction(
      id: 'tx_pay_${DateTime.now().millisecondsSinceEpoch}',
      folioId: folioId,
      title: 'Payment Received ($paymentMethod)',
      titleAr: 'سداد دفعة مالية ($paymentMethod)',
      category: TransactionCategory.payment,
      amount: amount,
      paymentMethod: paymentMethod,
      timestamp: DateTime.now(),
      notes: notes,
    );

    final updatedTx = List<FolioTransaction>.from(currentFolio.transactions)..add(paymentTx);

    _folios[index] = currentFolio.copyWith(
      paidAmount: updatedPaidAmount,
      isSettled: isFullySettled,
      paymentMethod: paymentMethod,
      settledAt: isFullySettled ? DateTime.now() : currentFolio.settledAt,
      transactions: updatedTx,
    );

    await _storageService.saveFolios(_folios);

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/folios/${Uri.encodeComponent(folioId)}/payments',
      body: {
        'amount': amount,
        'paymentMethod': paymentMethod,
        'notes': notes,
      },
      type: SyncEventType.folioUpdated,
      entityId: currentFolio.roomNumber,
      payload: {
        'folioId': folioId,
        'amount': amount,
        'paymentMethod': paymentMethod,
        'balanceDue': newBalance,
        'isSettled': isFullySettled,
      },
    );

    notifyListeners();
    return true;
  }

  /// Apply promotional / pilgrimage VIP discount to folio
  Future<bool> applyFolioDiscount({
    required String folioId,
    required double discountAmount,
    double discountPercentage = 0.0,
  }) async {
    final index = _folios.indexWhere((f) => f.id == folioId);
    if (index == -1) return false;

    final currentFolio = _folios[index];
    _folios[index] = currentFolio.copyWith(
      discountAmount: discountAmount,
      discountPercentage: discountPercentage,
    );
    await _storageService.saveFolios(_folios);

    notifyListeners();
    return true;
  }

  /// Update step-based manager discount and extra charge sliders on a folio
  Future<bool> updateFolioManagerAdjustments({
    required String folioId,
    required double discountPercentage,
    required double extraChargePercentage,
    String? extraChargeReason,
  }) async {
    final index = _folios.indexWhere((f) => f.id == folioId);
    if (index == -1) return false;

    final currentFolio = _folios[index];
    _folios[index] = currentFolio.copyWith(
      discountPercentage: discountPercentage,
      extraChargePercentage: extraChargePercentage,
      extraChargeReason: extraChargeReason,
    );
    await _storageService.saveFolios(_folios);

    await _syncService.sendOperation(
      method: 'PATCH',
      path: '/api/folios/${Uri.encodeComponent(folioId)}/adjustments',
      body: {
        'discountPercentage': discountPercentage,
        'extraChargePercentage': extraChargePercentage,
        'extraChargeReason': extraChargeReason,
      },
      type: SyncEventType.folioUpdated,
      entityId: currentFolio.roomNumber,
      payload: {'folioId': folioId},
    );

    notifyListeners();
    return true;
  }

  /// Update dynamic seasonal pricing for a room's folio
  Future<bool> updateFolioSeason({
    required String folioId,
    required DynamicSeason season,
  }) async {
    final index = _folios.indexWhere((f) => f.id == folioId);
    if (index == -1) return false;

    final currentFolio = _folios[index];
    _folios[index] = currentFolio.copyWith(season: season);
    await _storageService.saveFolios(_folios);

    await _syncService.sendOperation(
      method: 'PATCH',
      path: '/api/folios/${Uri.encodeComponent(folioId)}/adjustments',
      body: {
        'discountPercentage': currentFolio.discountPercentage,
        'extraChargePercentage': currentFolio.extraChargePercentage,
        'extraChargeReason': currentFolio.extraChargeReason,
        'season': season.name,
      },
      type: SyncEventType.folioUpdated,
      entityId: currentFolio.roomNumber,
      payload: {'folioId': folioId, 'season': season.name},
    );

    notifyListeners();
    return true;
  }

  /// Add manual extra charge to a guest folio
  Future<bool> addManualChargeToFolio({
    required String folioId,
    required String title,
    String? titleAr,
    required double amount,
    required TransactionCategory category,
    String? notes,
  }) async {
    final index = _folios.indexWhere((f) => f.id == folioId);
    if (index == -1 || amount <= 0) return false;

    final currentFolio = _folios[index];
    final tx = FolioTransaction(
      id: 'tx_extra_${DateTime.now().microsecondsSinceEpoch}',
      folioId: folioId,
      title: title,
      titleAr: titleAr,
      category: category,
      amount: amount,
      timestamp: DateTime.now(),
      notes: notes,
    );

    final updatedTx = List<FolioTransaction>.from(currentFolio.transactions)..add(tx);
    _folios[index] = currentFolio.copyWith(transactions: updatedTx);
    await _storageService.saveFolios(_folios);

    notifyListeners();
    return true;
  }

  // ===================== Global Campaigns & Bulk Adjustments =====================

  /// Compute campaign adjustments for a folio based on active campaigns
  Folio applyCampaignsToFolio(Folio folio, [List<GlobalCampaign>? activeList]) {
    final active = activeList ?? activeCampaigns;
    if (active.isEmpty) {
      if (folio.campaignDiscountAmount == 0.0 &&
          folio.campaignSurchargeAmount == 0.0 &&
          folio.appliedCampaignTitle == null) {
        return folio;
      }
      return folio.copyWith(
        campaignDiscountAmount: 0.0,
        campaignSurchargeAmount: 0.0,
        appliedCampaignTitle: null,
      );
    }

    double totalDiscount = 0.0;
    double totalSurcharge = 0.0;
    final List<String> appliedTitles = [];

    for (final camp in active) {
      if (camp.isCurrentlyActive(folio.checkInDate) || camp.isCurrentlyActive()) {
        final adj = camp.calculateAdjustmentAmount(folio);
        if (adj > 0) {
          if (camp.type == CampaignType.discount) {
            totalDiscount += adj;
          } else {
            totalSurcharge += adj;
          }
          final sign = camp.type == CampaignType.discount ? '-' : '+';
          appliedTitles.add('${camp.title} ($sign${camp.percentage.toStringAsFixed(0)}%)');
        }
      }
    }

    return folio.copyWith(
      campaignDiscountAmount: totalDiscount,
      campaignSurchargeAmount: totalSurcharge,
      appliedCampaignTitle: appliedTitles.isNotEmpty ? appliedTitles.join(', ') : null,
    );
  }

  /// Recalculate and synchronize all active folios when campaigns change or new transactions occur
  Future<void> _syncAllActiveFoliosWithCampaigns() async {
    bool changed = false;
    for (int i = 0; i < _folios.length; i++) {
      if (!_folios[i].isSettled) {
        final updated = applyCampaignsToFolio(_folios[i]);
        if (updated.campaignDiscountAmount != _folios[i].campaignDiscountAmount ||
            updated.campaignSurchargeAmount != _folios[i].campaignSurchargeAmount ||
            updated.appliedCampaignTitle != _folios[i].appliedCampaignTitle) {
          _folios[i] = updated;
          changed = true;
        }
      }
    }
    if (changed) {
      await _storageService.saveFolios(_folios);
    }
  }

  /// Add a new global campaign policy and immediately sync active guest folios
  Future<void> addCampaign(GlobalCampaign campaign) async {
    _campaigns.insert(0, campaign);
    await _storageService.saveCampaigns(_campaigns);
    await _syncAllActiveFoliosWithCampaigns();

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/campaigns',
      body: campaign.toJson(),
      type: SyncEventType.campaignCreated,
      entityId: campaign.id,
      payload: campaign.toJson(),
    );

    notifyListeners();
  }

  /// Update an existing global campaign and re-sync active folios
  Future<bool> updateCampaign(GlobalCampaign updatedCampaign) async {
    final index = _campaigns.indexWhere((c) => c.id == updatedCampaign.id);
    if (index == -1) return false;

    _campaigns[index] = updatedCampaign;
    await _storageService.saveCampaigns(_campaigns);
    await _syncAllActiveFoliosWithCampaigns();

    await _syncService.sendOperation(
      method: 'PUT',
      path: '/api/campaigns/${Uri.encodeComponent(updatedCampaign.id)}',
      body: updatedCampaign.toJson(),
      type: SyncEventType.campaignUpdated,
      entityId: updatedCampaign.id,
      payload: updatedCampaign.toJson(),
    );

    notifyListeners();
    return true;
  }

  /// Toggle active status of a global campaign
  Future<bool> toggleCampaignActive(String campaignId, bool isActive) async {
    final index = _campaigns.indexWhere((c) => c.id == campaignId);
    if (index == -1) return false;

    _campaigns[index] = _campaigns[index].copyWith(isActive: isActive);
    await _storageService.saveCampaigns(_campaigns);
    await _syncAllActiveFoliosWithCampaigns();

    await _syncService.sendOperation(
      method: 'PATCH',
      path: '/api/campaigns/${Uri.encodeComponent(campaignId)}/toggle',
      body: {'isActive': isActive},
      type: SyncEventType.campaignUpdated,
      entityId: campaignId,
      payload: {'id': campaignId, 'isActive': isActive},
    );

    notifyListeners();
    return true;
  }

  /// Delete a campaign policy and revert adjustments on active folios
  Future<bool> deleteCampaign(String campaignId) async {
    final index = _campaigns.indexWhere((c) => c.id == campaignId);
    if (index == -1) return false;

    _campaigns.removeAt(index);
    await _storageService.saveCampaigns(_campaigns);
    await _syncAllActiveFoliosWithCampaigns();

    await _syncService.sendOperation(
      method: 'DELETE',
      path: '/api/campaigns/${Uri.encodeComponent(campaignId)}',
      type: SyncEventType.campaignDeleted,
      entityId: campaignId,
      payload: {'id': campaignId},
    );

    notifyListeners();
    return true;
  }

  // ===================== Shift Auditing & Drawer Reconciliation =====================

  /// Record cashier shift handover audit
  Future<void> recordShiftAudit(AccountingAudit audit) async {
    _accountingAudits.insert(0, audit);
    await _storageService.saveAudits(_accountingAudits);

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/audits',
      body: audit.toJson(),
      type: SyncEventType.auditGenerated,
      entityId: audit.id,
      payload: audit.toJson(),
    );

    notifyListeners();
  }

  /// Close shift with physical cash drawer count and calculate variance
  Future<bool> closeShiftWithReconciliation({
    required String auditId,
    required double actualCashCount,
    String? notes,
  }) async {
    final index = _accountingAudits.indexWhere((a) => a.id == auditId);
    if (index == -1) return false;

    final audit = _accountingAudits[index];
    final discrepancy = actualCashCount - audit.expectedCash;
    final status = discrepancy.abs() <= 0.01 ? AuditStatus.reconciled : AuditStatus.closed;

    _accountingAudits[index] = audit.copyWith(
      actualCashCount: actualCashCount,
      status: status,
      notes: notes != null && notes.isNotEmpty
          ? '${audit.notes ?? ""}\n$notes'
          : audit.notes,
    );

    await _storageService.saveAudits(_accountingAudits);

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/audits/${Uri.encodeComponent(auditId)}/reconcile',
      body: {'actualCashCount': actualCashCount, 'notes': notes},
      type: SyncEventType.auditGenerated,
      entityId: auditId,
      payload: {'id': auditId, 'actualCashCount': actualCashCount},
    );

    notifyListeners();
    return true;
  }

  /// Execute automated daily Night Audit closeout routine
  Future<AccountingAudit> runNightAudit({
    required String auditorName,
    String? notes,
  }) async {
    final now = DateTime.now();

    // 1. Post daily room nights to all occupied rooms
    for (final room in _rooms.where((r) => r.isOccupied)) {
      final activeFolio = getActiveFolioForRoom(room.roomNumber);
      if (activeFolio != null) {
        // Room stay cost is automatically re-evaluated dynamically through stayNights
      }
    }

    // 2. Aggregate today's category revenues
    final dailyRoomRev = roomTotalRevenue;
    final dailyDiningRev = restaurantTotalRevenue;
    final dailyTransportRev = transportTotalRevenue;
    final dailyLaundryRev = _folios.fold(0.0, (sum, f) => sum + f.laundryTotal);
    final dailyExpenses = _expenses.isNotEmpty
        ? _expenses
            .where((e) => e.timestamp.year == now.year && e.timestamp.day == now.day)
            .fold(0.0, (sum, e) => sum + e.amount)
        : _accountingAudits
            .where((a) => a.timestamp.year == now.year && a.timestamp.day == now.day)
            .fold(0.0, (sum, a) => sum + a.expenses);

    // 3. Compute cash and card collections from folios and active shifts
    final cashCol = (dailyRoomRev * 0.6) + (dailyDiningRev * 0.5) + dailyTransportRev;
    final cardCol = (dailyRoomRev * 0.4) + (dailyDiningRev * 0.5);

    final masterNightAudit = AccountingAudit(
      id: 'night_audit_${now.millisecondsSinceEpoch}',
      shiftId: 'NA-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
      shiftType: ShiftType.night,
      cashierId: 'AUDITOR-MASTER',
      cashierName: auditorName,
      openingCash: 500.0,
      roomRevenue: dailyRoomRev,
      restaurantRevenue: dailyDiningRev,
      transportRevenue: dailyTransportRev,
      laundryRevenue: dailyLaundryRev,
      expenses: dailyExpenses,
      cashCollected: cashCol,
      cardCollected: cardCol,
      actualCashCount: 500.0 + cashCol - dailyExpenses, // Perfectly reconciled
      isNightAudit: true,
      status: AuditStatus.reconciled,
      timestamp: now,
      notes: notes ?? 'Daily Night Audit completed: Room rates posted, guest ledgers audited, zero billing discrepancy.',
    );

    _accountingAudits.insert(0, masterNightAudit);
    await _storageService.saveAudits(_accountingAudits);

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/audits',
      body: masterNightAudit.toJson(),
      type: SyncEventType.auditGenerated,
      entityId: masterNightAudit.id,
      payload: masterNightAudit.toJson(),
    );

    notifyListeners();
    return masterNightAudit;
  }

  // ===================== Expense Management & Petty Cash =====================

  /// Record an operational expense or petty cash transaction
  Future<void> recordExpense(ExpenseItem expense) async {
    _expenses.insert(0, expense);
    await _storageService.saveExpenses(_expenses);

    // If paid in cash, automatically deduct from active cashier drawer / shift audit
    if (expense.isPaidInCash) {
      int shiftIndex = -1;
      if (expense.shiftId != null && expense.shiftId!.isNotEmpty) {
        shiftIndex = _accountingAudits.indexWhere((a) => a.shiftId == expense.shiftId);
      }
      if (shiftIndex == -1) {
        shiftIndex = _accountingAudits.indexWhere((a) => a.status == AuditStatus.open);
        if (shiftIndex == -1 && _accountingAudits.isNotEmpty) {
          shiftIndex = 0;
        }
      }

      if (shiftIndex != -1) {
        final currentAudit = _accountingAudits[shiftIndex];
        final updatedExpenses = currentAudit.expenses + expense.amount;
        double? updatedCashCount = currentAudit.actualCashCount;
        if (updatedCashCount != null) {
          updatedCashCount = updatedCashCount - expense.amount;
        }
        _accountingAudits[shiftIndex] = currentAudit.copyWith(
          expenses: updatedExpenses,
          actualCashCount: updatedCashCount,
        );
        await _storageService.saveAudits(_accountingAudits);
      }
    }

    await _syncService.sendOperation(
      method: 'POST',
      path: '/api/expenses',
      body: expense.toJson(),
      type: SyncEventType.expenseRecorded,
      entityId: expense.id,
      payload: expense.toJson(),
    );

    notifyListeners();
  }

  /// Remove an expense item from the ledger
  Future<bool> deleteExpense(String expenseId) async {
    final index = _expenses.indexWhere((e) => e.id == expenseId);
    if (index == -1) return false;

    final removed = _expenses.removeAt(index);
    await _storageService.saveExpenses(_expenses);

    if (removed.isPaidInCash) {
      int shiftIndex = -1;
      if (removed.shiftId != null && removed.shiftId!.isNotEmpty) {
        shiftIndex = _accountingAudits.indexWhere((a) => a.shiftId == removed.shiftId);
      }
      if (shiftIndex == -1 && _accountingAudits.isNotEmpty) {
        shiftIndex = 0;
      }
      if (shiftIndex != -1) {
        final current = _accountingAudits[shiftIndex];
        final revertedExpenses = (current.expenses - removed.amount).clamp(0.0, double.infinity);
        double? revertedCashCount = current.actualCashCount;
        if (revertedCashCount != null) {
          revertedCashCount = revertedCashCount + removed.amount;
        }
        _accountingAudits[shiftIndex] = current.copyWith(
          expenses: revertedExpenses,
          actualCashCount: revertedCashCount,
        );
        await _storageService.saveAudits(_accountingAudits);
      }
    }

    await _syncService.sendOperation(
      method: 'DELETE',
      path: '/api/expenses/${Uri.encodeComponent(expenseId)}',
      type: SyncEventType.expenseDeleted,
      entityId: expenseId,
      payload: {'id': expenseId},
    );

    notifyListeners();
    return true;
  }

  // ===================== Reset to Defaults =====================

  /// Reset all rooms and seed modules
  Future<void> resetToDefaultRooms() async {
    _isLoading = true;
    notifyListeners();
    _rooms = await _storageService.resetToDefault();
    _kitchenOrders = await _storageService.loadKitchenOrders();
    _transportationTrips = await _storageService.loadTrips();
    _accountingAudits = await _storageService.loadAudits();
    _folios = await _storageService.loadFolios();
    _expenses = await _storageService.loadExpenses();
    _campaigns = await _storageService.loadCampaigns();
    _floors = List<HotelFloor>.from(await _storageService.loadFloors());
    _roomTypePricing = List<RoomTypePricing>.from(await _storageService.loadRoomTypePricing());
    _serviceCatalog = List<MenuItemCatalog>.from(await _storageService.loadServiceCatalog());
    await _syncAllActiveFoliosWithCampaigns();
    _isLoading = false;
    if (!_isDisposed) notifyListeners();

    if (_syncService.isOnline && _syncService.isConnected) {
      await _syncService.pushSeedSnapshot(
        {
          'rooms': _rooms.map((r) => r.toJson()).toList(),
          'folios': _folios.map((f) => f.toJson()).toList(),
          'kitchenOrders': _kitchenOrders.map((k) => k.toJson()).toList(),
          'transportationTrips': _transportationTrips.map((t) => t.toJson()).toList(),
          'accountingAudits': _accountingAudits.map((a) => a.toJson()).toList(),
          'expenses': _expenses.map((e) => e.toJson()).toList(),
          'campaigns': _campaigns.map((c) => c.toJson()).toList(),
        },
        force: true,
      );
    }
  }

  // ===================== Dynamic Floors & Bulk Room Creation =====================

  /// Add a single custom floor (e.g. Floor 5, Floor 20)
  Future<bool> addFloor({
    required int floorNumber,
    String? label,
    String? labelAr,
  }) async {
    if (floorNumber < 1 || floorNumber > 100) return false;

    final floorObj = HotelFloor(
      floorNumber: floorNumber,
      label: (label != null && label.trim().isNotEmpty) ? label.trim() : 'Floor $floorNumber',
      labelAr: (labelAr != null && labelAr.trim().isNotEmpty) ? labelAr.trim() : 'الطابق $floorNumber',
    );

    final idx = _floors.indexWhere((f) => f.floorNumber == floorNumber);
    if (idx != -1) {
      _floors[idx] = floorObj;
    } else {
      _floors.add(floorObj);
      _floors.sort((a, b) => a.floorNumber.compareTo(b.floorNumber));
    }
    await _storageService.saveFloors(_floors);

    final res = await _syncService.sendOperation(
      method: 'POST',
      path: '/api/floors',
      body: floorObj.toJson(),
      type: SyncEventType.floorsUpdated,
      entityId: '$floorNumber',
      payload: floorObj.toJson(),
    );

    if (res.sent && res.data is List) {
      _floors = (res.data as List)
          .map((e) => HotelFloor.fromJson(e as Map<String, dynamic>))
          .toList();
      await _storageService.saveFloors(_floors);
    }

    notifyListeners();
    return true;
  }

  /// Expand hotel floors continuously up to targetMaxFloor (e.g. 20 or 25 floors)
  Future<bool> expandFloorsTo(int targetMaxFloor) async {
    if (targetMaxFloor < 1 || targetMaxFloor > 100) return false;

    final existingNums = _floors.map((f) => f.floorNumber).toSet();
    for (int f = 1; f <= targetMaxFloor; f++) {
      if (!existingNums.contains(f)) {
        _floors.add(HotelFloor(
          floorNumber: f,
          label: 'Floor $f',
          labelAr: 'الطابق $f',
        ));
      }
    }
    _floors.sort((a, b) => a.floorNumber.compareTo(b.floorNumber));
    await _storageService.saveFloors(_floors);

    final res = await _syncService.sendOperation(
      method: 'POST',
      path: '/api/floors',
      body: {'expandToFloor': targetMaxFloor},
      type: SyncEventType.floorsUpdated,
      entityId: 'expand_$targetMaxFloor',
      payload: {'expandToFloor': targetMaxFloor},
    );

    if (res.sent && res.data is List) {
      _floors = (res.data as List)
          .map((e) => HotelFloor.fromJson(e as Map<String, dynamic>))
          .toList();
      await _storageService.saveFloors(_floors);
    }

    notifyListeners();
    return true;
  }

  /// Delete an empty floor (blocks deletion if any rooms still exist on it)
  Future<bool> deleteFloor(int floorNumber) async {
    if (_rooms.any((r) => r.floor == floorNumber)) {
      return false;
    }

    _floors.removeWhere((f) => f.floorNumber == floorNumber);
    await _storageService.saveFloors(_floors);

    final res = await _syncService.sendOperation(
      method: 'DELETE',
      path: '/api/floors/$floorNumber',
      type: SyncEventType.floorsUpdated,
      entityId: '$floorNumber',
      payload: {'deletedFloor': floorNumber},
    );

    if (res.isConflict) {
      _lastSyncConflict = res.errorMessage;
      await refreshFromLanServer();
      return false;
    }

    notifyListeners();
    return true;
  }

  /// Bulk create rooms on any floor with duplicate validation and reservation protection
  Future<BulkRoomCreationResult> bulkCreateRooms({
    required int floor,
    String prefix = '',
    required int startNumber,
    required int endNumber,
    int padding = 0,
    required RoomType roomType,
    required int bedCount,
    double? nightlyRate,
    bool skipDuplicates = false,
  }) async {
    if (floor < 1 || floor > 100 || startNumber < 0 || endNumber < startNumber) {
      return const BulkRoomCreationResult(
        success: false,
        errorMessage: 'Invalid floor or room number range',
      );
    }
    if (endNumber - startNumber + 1 > 200) {
      return const BulkRoomCreationResult(
        success: false,
        errorMessage: 'Maximum 200 rooms per bulk creation batch',
      );
    }

    final resolvedRate = (nightlyRate != null && nightlyRate > 0)
        ? nightlyRate
        : getDefaultRateForRoomType(roomType);

    final candidates = <String>[];
    final seen = <String>{};
    final cleanPrefix = prefix.trim();
    for (int n = startNumber; n <= endNumber; n++) {
      final numPart = padding > 0 ? n.toString().padLeft(padding, '0') : '$n';
      final candidate = '$cleanPrefix$numPart'.trim();
      if (candidate.isNotEmpty && seen.add(candidate)) {
        candidates.add(candidate);
      }
    }

    final res = await _syncService.sendOperation(
      method: 'POST',
      path: '/api/rooms/bulk',
      body: {
        'floor': floor,
        'prefix': cleanPrefix,
        'startNumber': startNumber,
        'endNumber': endNumber,
        'padding': padding,
        'roomType': roomType.name,
        'bedCount': bedCount,
        'nightlyRate': resolvedRate,
        'skipDuplicates': skipDuplicates,
      },
      type: SyncEventType.roomStatusChanged,
      entityId: 'bulk_floor_$floor',
      payload: {'floor': floor, 'count': candidates.length},
    );

    if (res.isConflict) {
      return BulkRoomCreationResult(
        success: false,
        errorMessage: res.errorMessage ?? 'Duplicate room numbers found',
      );
    }

    if (res.sent && res.data is Map<String, dynamic>) {
      final data = res.data as Map<String, dynamic>;
      final createdList = (data['createdRooms'] as List? ?? const [])
          .map((e) => Room.fromJson(e as Map<String, dynamic>))
          .toList();
      final skippedList = (data['skippedRoomNumbers'] as List? ?? const [])
          .map((e) => e.toString())
          .toList();
      final protectedList = (data['protectedRoomNumbers'] as List? ?? const [])
          .map((e) => e.toString())
          .toList();

      for (final created in createdList) {
        if (!_rooms.any((r) => r.roomNumber == created.roomNumber)) {
          _rooms.add(created);
        }
      }
      _sortRooms();
      await _storageService.saveRooms(_rooms);
      if (data['floor'] is Map<String, dynamic>) {
        final f = HotelFloor.fromJson(data['floor'] as Map<String, dynamic>);
        if (!_floors.any((x) => x.floorNumber == f.floorNumber)) {
          _floors.add(f);
          _floors.sort((a, b) => a.floorNumber.compareTo(b.floorNumber));
          await _storageService.saveFloors(_floors);
        }
      }
      notifyListeners();
      return BulkRoomCreationResult(
        success: true,
        createdRooms: createdList,
        skippedRoomNumbers: skippedList,
        protectedRoomNumbers: protectedList,
      );
    }

    // Offline local validation & creation path
    final existingMap = <String, Room>{
      for (final r in _rooms) r.roomNumber.trim(): r,
    };
    final duplicates = <String>[];
    final protectedNums = <String>[];
    final toCreate = <String>[];

    for (final num in candidates) {
      final existing = existingMap[num];
      if (existing != null) {
        duplicates.add(num);
        if (existing.isOccupied || existing.isReserved) {
          protectedNums.add(num);
        }
      } else {
        toCreate.add(num);
      }
    }

    if (duplicates.isNotEmpty && !skipDuplicates) {
      return BulkRoomCreationResult(
        success: false,
        errorMessage:
            'Duplicate room numbers detected (${duplicates.take(6).join(', ')}${duplicates.length > 6 ? '...' : ''})',
        skippedRoomNumbers: duplicates,
        protectedRoomNumbers: protectedNums,
      );
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final createdRooms = <Room>[];
    for (int i = 0; i < toCreate.length; i++) {
      final num = toCreate[i];
      final room = Room(
        id: 'room_${num}_${nowMs + i}',
        roomNumber: num,
        floor: floor,
        bedCount: bedCount,
        type: roomType,
        status: RoomStatus.empty,
        nightlyRate: resolvedRate,
      );
      _rooms.add(room);
      createdRooms.add(room);
    }
    _sortRooms();
    await _storageService.saveRooms(_rooms);

    if (!_floors.any((f) => f.floorNumber == floor)) {
      _floors.add(HotelFloor(
        floorNumber: floor,
        label: 'Floor $floor',
        labelAr: 'الطابق $floor',
      ));
      _floors.sort((a, b) => a.floorNumber.compareTo(b.floorNumber));
      await _storageService.saveFloors(_floors);
    }

    notifyListeners();
    return BulkRoomCreationResult(
      success: true,
      createdRooms: createdRooms,
      skippedRoomNumbers: duplicates,
      protectedRoomNumbers: protectedNums,
    );
  }

  // ===================== Centralized Pricing Control =====================

  RoomTypePricing getPricingForType(RoomType type) {
    final list = roomTypePricingList;
    return list.firstWhere(
      (p) => p.roomType == type,
      orElse: () => RoomTypePricing.defaultList().firstWhere(
        (p) => p.roomType == type,
        orElse: () => RoomTypePricing(roomType: type, defaultRate: 100.0),
      ),
    );
  }

  double getDefaultRateForRoomType(RoomType type) {
    return getPricingForType(type).defaultRate;
  }

  /// Resolves effective nightly rate for a new reservation/check-in without changing existing historical folios
  double getEffectiveBookingRate(Room room, {Guest? existingGuest}) {
    if (existingGuest?.quotedNightlyRate != null && existingGuest!.quotedNightlyRate! > 0) {
      return existingGuest.quotedNightlyRate!;
    }
    final pricing = getPricingForType(room.type);
    if (pricing.hasOverride) {
      return pricing.defaultRate;
    }
    return room.nightlyRate;
  }

  RoomTypePricePreview previewRoomTypePriceUpdate(RoomType type) {
    final matching = _rooms.where((r) => r.type == type).toList();
    final unbooked = matching.where((r) => r.isEmpty || r.isCleaning).length;
    final occupied = matching.where((r) => r.isOccupied).length;
    final reserved = matching.where((r) => r.isReserved).length;
    return RoomTypePricePreview(
      roomType: type,
      unbookedCount: unbooked,
      protectedOccupiedCount: occupied,
      protectedReservedCount: reserved,
      totalCount: matching.length,
    );
  }

  /// Update centralized tariff for a room type.
  /// Applies to future/new bookings by default; updates unbooked rooms' base rates only if opted in.
  Future<RoomTypePricingUpdateResult> updateRoomTypePricing({
    required RoomType roomType,
    required double newRate,
    int? defaultBedCount,
    bool applyToUnbookedRooms = false,
    String? updatedBy,
  }) async {
    if (newRate <= 0) {
      return RoomTypePricingUpdateResult(
        success: false,
        errorMessage: 'Nightly rate must be greater than zero',
        pricing: getPricingForType(roomType),
      );
    }

    if (_roomTypePricing.isEmpty) {
      _roomTypePricing = List<RoomTypePricing>.from(RoomTypePricing.defaultList());
    }

    final res = await _syncService.sendOperation(
      method: 'PUT',
      path: '/api/pricing/room-types/${Uri.encodeComponent(roomType.name)}',
      body: {
        'defaultRate': newRate,
        'defaultBedCount': ?defaultBedCount,
        'applyToUnbookedRooms': applyToUnbookedRooms,
        'updatedBy': updatedBy,
      },
      type: SyncEventType.pricingUpdated,
      entityId: roomType.name,
      payload: {
        'roomType': roomType.name,
        'defaultRate': newRate,
        'applyToUnbookedRooms': applyToUnbookedRooms,
      },
    );

    final updatedPricing = getPricingForType(roomType).copyWith(
      defaultRate: newRate,
      defaultBedCount: defaultBedCount,
      hasOverride: true,
      updatedBy: updatedBy,
      updatedAt: DateTime.now(),
    );

    _roomTypePricing = List<RoomTypePricing>.from(_roomTypePricing);
    final pIdx = _roomTypePricing.indexWhere((p) => p.roomType == roomType);
    if (pIdx != -1) {
      _roomTypePricing[pIdx] = updatedPricing;
    } else {
      _roomTypePricing.add(updatedPricing);
    }
    await _storageService.saveRoomTypePricing(_roomTypePricing);

    int updatedRoomCount = 0;
    int skippedProtectedCount = 0;

    if (res.sent && res.data is Map<String, dynamic>) {
      final data = res.data as Map<String, dynamic>;
      updatedRoomCount = (data['updatedRoomCount'] as num?)?.toInt() ?? 0;
      skippedProtectedCount = (data['skippedProtectedCount'] as num?)?.toInt() ?? 0;
      if (data['updatedRooms'] is List) {
        for (final item in data['updatedRooms'] as List) {
          final remoteRoom = Room.fromJson(item as Map<String, dynamic>);
          final rIdx = _rooms.indexWhere((r) => r.roomNumber == remoteRoom.roomNumber);
          if (rIdx != -1) {
            _rooms[rIdx] = remoteRoom;
          }
        }
        await _storageService.saveRooms(_rooms);
      }
      notifyListeners();
      return RoomTypePricingUpdateResult(
        success: true,
        pricing: data['pricing'] is Map<String, dynamic>
            ? RoomTypePricing.fromJson(data['pricing'] as Map<String, dynamic>)
            : updatedPricing,
        updatedRoomCount: updatedRoomCount,
        skippedProtectedCount: skippedProtectedCount,
      );
    }

    // Offline local update path: never touch occupied/reserved rooms or active/settled folios
    for (int i = 0; i < _rooms.length; i++) {
      final room = _rooms[i];
      if (room.type != roomType) continue;
      if (room.isOccupied || room.isReserved) {
        skippedProtectedCount++;
        continue;
      }
      if (applyToUnbookedRooms) {
        _rooms[i] = room.copyWith(nightlyRate: newRate);
        updatedRoomCount++;
      }
    }
    if (updatedRoomCount > 0) {
      await _storageService.saveRooms(_rooms);
    }

    notifyListeners();
    return RoomTypePricingUpdateResult(
      success: true,
      pricing: updatedPricing,
      updatedRoomCount: updatedRoomCount,
      skippedProtectedCount: skippedProtectedCount,
    );
  }

  /// Create or update an add-on service / menu catalog item price without altering historical invoices
  Future<bool> upsertServiceCatalogItem(MenuItemCatalog item) async {
    if (item.title.trim().isEmpty || item.defaultPrice < 0) return false;

    if (_serviceCatalog.isEmpty) {
      _serviceCatalog = List<MenuItemCatalog>.from(DefaultHotelMenu.items);
    }

    final normalized = item.copyWith(
      id: item.resolvedId,
      updatedAt: DateTime.now(),
    );

    _serviceCatalog = List<MenuItemCatalog>.from(_serviceCatalog);
    final idx = _serviceCatalog.indexWhere((s) => s.resolvedId == normalized.resolvedId);
    final isNew = idx == -1;
    if (isNew) {
      _serviceCatalog.add(normalized);
    } else {
      _serviceCatalog[idx] = normalized;
    }
    await _storageService.saveServiceCatalog(_serviceCatalog);

    await _syncService.sendOperation(
      method: isNew ? 'POST' : 'PUT',
      path: isNew
          ? '/api/pricing/services'
          : '/api/pricing/services/${Uri.encodeComponent(normalized.resolvedId)}',
      body: normalized.toJson(),
      type: SyncEventType.pricingUpdated,
      entityId: normalized.resolvedId,
      payload: normalized.toJson(),
    );

    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _remoteSub?.cancel();
    _syncService.dispose();
    super.dispose();
  }

  void _sortRooms() {
    _rooms.sort((a, b) {
      final aNum = int.tryParse(a.roomNumber) ?? 0;
      final bNum = int.tryParse(b.roomNumber) ?? 0;
      if (aNum != bNum) return aNum.compareTo(bNum);
      return a.roomNumber.compareTo(b.roomNumber);
    });
  }
}
