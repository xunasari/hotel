import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/accounting_audit.dart';
import '../models/expense_item.dart';
import '../models/folio.dart';
import '../models/global_campaign.dart';
import '../models/hotel_floor.dart';
import '../models/kitchen_order.dart';
import '../models/menu_catalog.dart';
import '../models/room.dart';
import '../models/room_type_pricing.dart';
import '../models/transportation_trip.dart';
import 'seed_data.dart';

class StorageService {
  static const String _roomsKey = 'hotel_rooms_v1';
  static const String _initializedKey = 'hotel_seed_initialized_v1';
  static const String _tripsKey = 'hotel_trips_v1';
  static const String _kitchenOrdersKey = 'hotel_kitchen_orders_v1';
  static const String _auditsKey = 'hotel_audits_v1';
  static const String _foliosKey = 'hotel_folios_v1';
  static const String _expensesKey = 'hotel_expenses_v1';
  static const String _campaignsKey = 'hotel_campaigns_v1';
  static const String _floorsKey = 'hotel_floors_v1';
  static const String _roomTypePricingKey = 'hotel_room_type_pricing_v1';
  static const String _serviceCatalogKey = 'hotel_service_catalog_v1';

  /// Load rooms from persistent storage or generate 80 initial rooms on first run
  Future<List<Room>> loadRooms() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isInitialized = prefs.getBool(_initializedKey) ?? false;
      final rawData = prefs.getString(_roomsKey);

      if (isInitialized && rawData != null && rawData.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawData);
        final rooms = decoded.map((item) => Room.fromJson(item as Map<String, dynamic>)).toList();
        if (rooms.isNotEmpty) {
          return rooms;
        }
      }

      // First run or empty: Seed 80 rooms
      final defaultRooms = SeedData.generate80Rooms();
      await saveRooms(defaultRooms);
      await prefs.setBool(_initializedKey, true);
      return defaultRooms;
    } catch (e) {
      debugPrint('Error loading rooms from storage: $e');
      return SeedData.generate80Rooms();
    }
  }

  /// Save current room list to persistent storage
  Future<bool> saveRooms(List<Room> rooms) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(rooms.map((r) => r.toJson()).toList());
      return await prefs.setString(_roomsKey, encoded);
    } catch (e) {
      debugPrint('Error saving rooms to storage: $e');
      return false;
    }
  }

  /// Load transportation trips from storage or seed defaults
  Future<List<TransportationTrip>> loadTrips() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawData = prefs.getString(_tripsKey);
      if (rawData != null && rawData.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawData);
        final trips = decoded
            .map((item) => TransportationTrip.fromJson(item as Map<String, dynamic>))
            .toList();
        if (trips.isNotEmpty) {
          return trips;
        }
      }
      final defaultTrips = SeedData.generateSeedTrips();
      await saveTrips(defaultTrips);
      return defaultTrips;
    } catch (e) {
      debugPrint('Error loading trips from storage: $e');
      return SeedData.generateSeedTrips();
    }
  }

  /// Save transportation trips to storage
  Future<bool> saveTrips(List<TransportationTrip> trips) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(trips.map((t) => t.toJson()).toList());
      return await prefs.setString(_tripsKey, encoded);
    } catch (e) {
      debugPrint('Error saving trips to storage: $e');
      return false;
    }
  }

  /// Load kitchen orders from storage or seed defaults
  Future<List<KitchenOrder>> loadKitchenOrders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawData = prefs.getString(_kitchenOrdersKey);
      if (rawData != null && rawData.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawData);
        final orders = decoded
            .map((item) => KitchenOrder.fromJson(item as Map<String, dynamic>))
            .toList();
        if (orders.isNotEmpty) {
          return orders;
        }
      }
      final defaultOrders = SeedData.generateSeedKitchenOrders();
      await saveKitchenOrders(defaultOrders);
      return defaultOrders;
    } catch (e) {
      debugPrint('Error loading kitchen orders from storage: $e');
      return SeedData.generateSeedKitchenOrders();
    }
  }

  /// Save kitchen orders to storage
  Future<bool> saveKitchenOrders(List<KitchenOrder> orders) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(orders.map((o) => o.toJson()).toList());
      return await prefs.setString(_kitchenOrdersKey, encoded);
    } catch (e) {
      debugPrint('Error saving kitchen orders to storage: $e');
      return false;
    }
  }

  /// Load shift audits from storage or seed defaults
  Future<List<AccountingAudit>> loadAudits() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawData = prefs.getString(_auditsKey);
      if (rawData != null && rawData.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawData);
        final audits = decoded
            .map((item) => AccountingAudit.fromJson(item as Map<String, dynamic>))
            .toList();
        if (audits.isNotEmpty) {
          return audits;
        }
      }
      final defaultAudits = SeedData.generateSeedAudits();
      await saveAudits(defaultAudits);
      return defaultAudits;
    } catch (e) {
      debugPrint('Error loading audits from storage: $e');
      return SeedData.generateSeedAudits();
    }
  }

  /// Save shift audits to storage
  Future<bool> saveAudits(List<AccountingAudit> audits) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(audits.map((a) => a.toJson()).toList());
      return await prefs.setString(_auditsKey, encoded);
    } catch (e) {
      debugPrint('Error saving audits to storage: $e');
      return false;
    }
  }

  /// Load guest folios from storage or seed defaults
  Future<List<Folio>> loadFolios() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawData = prefs.getString(_foliosKey);
      if (rawData != null && rawData.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawData);
        final folios = decoded
            .map((item) => Folio.fromJson(item as Map<String, dynamic>))
            .toList();
        if (folios.isNotEmpty) {
          return folios;
        }
      }
      final defaultFolios = SeedData.generateSeedFolios();
      await saveFolios(defaultFolios);
      return defaultFolios;
    } catch (e) {
      debugPrint('Error loading folios from storage: $e');
      return SeedData.generateSeedFolios();
    }
  }

  /// Save guest folios to storage
  Future<bool> saveFolios(List<Folio> folios) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(folios.map((f) => f.toJson()).toList());
      return await prefs.setString(_foliosKey, encoded);
    } catch (e) {
      debugPrint('Error saving folios to storage: $e');
      return false;
    }
  }

  /// Load expenses from storage or seed defaults
  Future<List<ExpenseItem>> loadExpenses() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawData = prefs.getString(_expensesKey);
      if (rawData != null && rawData.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawData);
        final expenses = decoded
            .map((item) => ExpenseItem.fromJson(item as Map<String, dynamic>))
            .toList();
        if (expenses.isNotEmpty) {
          return expenses;
        }
      }
      final defaultExpenses = SeedData.generateSeedExpenses();
      await saveExpenses(defaultExpenses);
      return defaultExpenses;
    } catch (e) {
      debugPrint('Error loading expenses from storage: $e');
      return SeedData.generateSeedExpenses();
    }
  }

  /// Save expenses list to storage
  Future<bool> saveExpenses(List<ExpenseItem> expenses) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(expenses.map((e) => e.toJson()).toList());
      return await prefs.setString(_expensesKey, encoded);
    } catch (e) {
      debugPrint('Error saving expenses to storage: $e');
      return false;
    }
  }

  /// Load global campaigns from storage or seed defaults
  Future<List<GlobalCampaign>> loadCampaigns() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawData = prefs.getString(_campaignsKey);
      if (rawData != null && rawData.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawData);
        final campaigns = decoded
            .map((item) => GlobalCampaign.fromJson(item as Map<String, dynamic>))
            .toList();
        if (campaigns.isNotEmpty) {
          return campaigns;
        }
      }
      final defaultCampaigns = SeedData.generateSeedCampaigns();
      await saveCampaigns(defaultCampaigns);
      return defaultCampaigns;
    } catch (e) {
      debugPrint('Error loading campaigns from storage: $e');
      return SeedData.generateSeedCampaigns();
    }
  }

  /// Save campaigns list to storage
  Future<bool> saveCampaigns(List<GlobalCampaign> campaigns) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(campaigns.map((c) => c.toJson()).toList());
      return await prefs.setString(_campaignsKey, encoded);
    } catch (e) {
      debugPrint('Error saving campaigns to storage: $e');
      return false;
    }
  }

  /// Reset all rooms and modules to default initial state
  Future<List<Room>> resetToDefault() async {
    final defaultRooms = SeedData.generate80Rooms();
    await saveRooms(defaultRooms);
    await saveTrips(SeedData.generateSeedTrips());
    await saveKitchenOrders(SeedData.generateSeedKitchenOrders());
    await saveAudits(SeedData.generateSeedAudits());
    await saveFolios(SeedData.generateSeedFolios());
    await saveExpenses(SeedData.generateSeedExpenses());
    await saveCampaigns(SeedData.generateSeedCampaigns());
    await saveFloors(HotelFloor.defaultFloors());
    await saveRoomTypePricing(RoomTypePricing.defaultList());
    await saveServiceCatalog(DefaultHotelMenu.items);
    return defaultRooms;
  }

  /// Load configured hotel floors
  Future<List<HotelFloor>> loadFloors() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawData = prefs.getString(_floorsKey);
      if (rawData != null && rawData.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawData);
        final floors = decoded
            .map((item) => HotelFloor.fromJson(item as Map<String, dynamic>))
            .toList();
        if (floors.isNotEmpty) return floors;
      }
      final defaults = HotelFloor.defaultFloors();
      await saveFloors(defaults);
      return defaults;
    } catch (e) {
      debugPrint('Error loading floors from storage: $e');
      return HotelFloor.defaultFloors();
    }
  }

  Future<bool> saveFloors(List<HotelFloor> floors) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(floors.map((f) => f.toJson()).toList());
      return await prefs.setString(_floorsKey, encoded);
    } catch (e) {
      debugPrint('Error saving floors to storage: $e');
      return false;
    }
  }

  /// Load centralized room type pricing rules
  Future<List<RoomTypePricing>> loadRoomTypePricing() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawData = prefs.getString(_roomTypePricingKey);
      if (rawData != null && rawData.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawData);
        final items = decoded
            .map((item) => RoomTypePricing.fromJson(item as Map<String, dynamic>))
            .toList();
        if (items.isNotEmpty) return items;
      }
      final defaults = List<RoomTypePricing>.from(RoomTypePricing.defaultList());
      await saveRoomTypePricing(defaults);
      return defaults;
    } catch (e) {
      debugPrint('Error loading room type pricing: $e');
      return List<RoomTypePricing>.from(RoomTypePricing.defaultList());
    }
  }

  Future<bool> saveRoomTypePricing(List<RoomTypePricing> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(items.map((i) => i.toJson()).toList());
      return await prefs.setString(_roomTypePricingKey, encoded);
    } catch (e) {
      debugPrint('Error saving room type pricing: $e');
      return false;
    }
  }

  /// Load dynamic services & menu pricing catalog
  Future<List<MenuItemCatalog>> loadServiceCatalog() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawData = prefs.getString(_serviceCatalogKey);
      if (rawData != null && rawData.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawData);
        final items = decoded
            .map((item) => MenuItemCatalog.fromJson(item as Map<String, dynamic>))
            .toList();
        if (items.isNotEmpty) return items;
      }
      final defaults = List<MenuItemCatalog>.from(DefaultHotelMenu.items);
      await saveServiceCatalog(defaults);
      return defaults;
    } catch (e) {
      debugPrint('Error loading service catalog: $e');
      return List<MenuItemCatalog>.from(DefaultHotelMenu.items);
    }
  }

  Future<bool> saveServiceCatalog(List<MenuItemCatalog> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(items.map((i) => i.toJson()).toList());
      return await prefs.setString(_serviceCatalogKey, encoded);
    } catch (e) {
      debugPrint('Error saving service catalog: $e');
      return false;
    }
  }
}
