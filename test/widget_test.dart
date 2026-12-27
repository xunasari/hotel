import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:hotel/localization/app_localizations.dart';
import 'package:hotel/localization/language_provider.dart';
import 'package:hotel/main.dart';
import 'package:hotel/models/accounting_audit.dart';
import 'package:hotel/models/app_user.dart';
import 'package:hotel/models/expense_item.dart';
import 'package:hotel/models/folio.dart';
import 'package:hotel/models/global_campaign.dart';
import 'package:hotel/models/guest.dart';
import 'package:hotel/models/kitchen_order.dart';
import 'package:hotel/models/order_item.dart';
import 'package:hotel/models/room.dart';
import 'package:hotel/models/transportation_trip.dart';
import 'package:hotel/providers/auth_provider.dart';
import 'package:hotel/providers/hotel_provider.dart';
import 'package:hotel/services/backend_sync_service.dart';
import 'package:hotel/services/pdf_report_service.dart';
import 'package:hotel/services/seed_data.dart';
import 'package:hotel/widgets/auth_switch_user_dialog.dart';
import 'package:hotel/widgets/bulk_add_rooms_dialog.dart';
import 'package:hotel/widgets/campaign_editor_dialog.dart';
import 'package:hotel/widgets/check_in_dialog.dart';
import 'package:hotel/widgets/folio_detail_dialog.dart';
import 'package:hotel/widgets/invoice_dialog.dart';
import 'package:hotel/widgets/manage_floors_dialog.dart';
import 'package:hotel/widgets/manager_adjustment_slider_dialog.dart';
import 'package:hotel/widgets/manager_auth_dialog.dart';
import 'package:hotel/widgets/pdf_report_export_dialog.dart';
import 'package:hotel/widgets/reserve_room_dialog.dart';
import 'package:hotel/widgets/server_settings_dialog.dart';
import 'package:hotel/widgets/user_profile_button.dart';
import 'package:hotel/screens/executive_dashboard_screen.dart';
import 'package:hotel/screens/pricing_management_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SeedData & Model Tests', () {
    test('generate80Rooms generates exactly 80 rooms', () {
      final rooms = SeedData.generate80Rooms();
      expect(rooms.length, equals(80));

      final floor1 = rooms.where((r) => r.floor == 1).toList();
      final floor2 = rooms.where((r) => r.floor == 2).toList();
      final floor3 = rooms.where((r) => r.floor == 3).toList();
      final floor4 = rooms.where((r) => r.floor == 4).toList();

      expect(floor1.length, equals(20));
      expect(floor2.length, equals(20));
      expect(floor3.length, equals(20));
      expect(floor4.length, equals(20));

      final occupied = rooms.where((r) => r.status == RoomStatus.occupied).toList();
      expect(occupied.isNotEmpty, isTrue);
      expect(occupied.first.runningBillTotal, greaterThan(0));

      final reserved = rooms.where((r) => r.status == RoomStatus.reserved).toList();
      expect(reserved.isNotEmpty, isTrue);
      expect(reserved.first.isReserved, isTrue);
    });

    test('Room bill calculation includes stay and orders correctly', () {
      final checkInTime = DateTime.now().subtract(const Duration(days: 2));
      final room = Room(
        id: 'room_999',
        roomNumber: '999',
        floor: 9,
        bedCount: 2,
        nightlyRate: 100.0,
        status: RoomStatus.occupied,
        guest: Guest(
          name: 'Test Guest',
          checkInDate: checkInTime,
        ),
        orders: [
          OrderItem(
            id: 'ord_1',
            title: 'Burger',
            category: OrderCategory.food,
            unitPrice: 15.0,
            quantity: 2,
            timestamp: DateTime.now(),
          ),
          OrderItem(
            id: 'ord_2',
            title: 'Fresh Juice',
            category: OrderCategory.drink,
            unitPrice: 5.0,
            quantity: 3,
            timestamp: DateTime.now(),
          ),
        ],
      );

      expect(room.foodTotal, equals(30.0));
      expect(room.drinksTotal, equals(15.0));
      expect(room.ordersTotal, equals(45.0));
      expect(room.roomStayCost, equals(200.0));
      expect(room.runningBillTotal, equals(245.0));
    });

    test('Localization translation maps English and Arabic keys including Reserved and KDS', () {
      final enLoc = AppLocalizations(const Locale('en'));
      final arLoc = AppLocalizations(const Locale('ar'));

      expect(enLoc.translate('appName'), equals('Grand Oasis Hotel'));
      expect(arLoc.translate('appName'), equals('فندق جراند أويسس'));

      expect(enLoc.translate('statusReserved'), equals('Reserved'));
      expect(arLoc.translate('statusReserved'), equals('محجوزة'));

      expect(enLoc.translate('restaurantKds'), equals('Restaurant & Kitchen (KDS)'));
      expect(arLoc.translate('restaurantKds'), equals('المطعم وشاشة المطبخ (KDS)'));

      expect(enLoc.translate('executiveDashboard'), equals('Executive Financials'));
      expect(arLoc.translate('executiveDashboard'), equals('التقرير المالي للإدارة'));

      expect(enLoc.bedCountLabel(1), equals('1 Bed'));
      expect(enLoc.bedCountLabel(2), equals('2 Beds'));
      expect(arLoc.bedCountLabel(1), equals('سرير واحد'));
      expect(arLoc.bedCountLabel(2), equals('سريران'));
    });
  });

  group('HotelProvider Business Operations Tests', () {
    test('Add and delete room in provider', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      expect(provider.totalRoomsCount, equals(80));

      // Add room 501
      final added = await provider.addRoom(
        roomNumber: '501',
        floor: 5,
        bedCount: 2,
        type: RoomType.suite,
        nightlyRate: 250.0,
      );
      expect(added, isTrue);
      expect(provider.totalRoomsCount, equals(81));

      // Try duplicate room number
      final duplicate = await provider.addRoom(
        roomNumber: '501',
        floor: 5,
        bedCount: 1,
        type: RoomType.single,
        nightlyRate: 100.0,
      );
      expect(duplicate, isFalse);
      expect(provider.totalRoomsCount, equals(81));

      // Delete room 501
      final room501 = provider.getRoomByNumber('501');
      expect(room501, isNotNull);
      final deleted = await provider.deleteRoom(room501!.id);
      expect(deleted, isTrue);
      expect(provider.totalRoomsCount, equals(80));
    });

    test('Reserve room and cancel reservation flow', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final emptyRoom = provider.allRooms.firstWhere((r) => r.isEmpty);
      expect(emptyRoom.isEmpty, isTrue);

      // Reserve room
      final guest = Guest(
        name: 'Sarah Connor',
        phone: '+1 555-0199',
        checkInDate: DateTime.now().add(const Duration(hours: 5)),
        notes: 'Arriving tonight',
      );
      await provider.reserveRoom(roomId: emptyRoom.id, guest: guest);

      final reservedRoom = provider.getRoomById(emptyRoom.id);
      expect(reservedRoom?.isReserved, isTrue);
      expect(reservedRoom?.guest?.name, equals('Sarah Connor'));

      // Check-in reserved guest directly
      await provider.checkInGuest(roomId: emptyRoom.id, guest: guest);
      final occupiedRoom = provider.getRoomById(emptyRoom.id);
      expect(occupiedRoom?.isOccupied, isTrue);
      expect(occupiedRoom?.guest?.name, equals('Sarah Connor'));

      // Check-out guest
      await provider.checkOutGuest(emptyRoom.id);
      final cleaningRoom = provider.getRoomById(emptyRoom.id);
      expect(cleaningRoom?.isCleaning, isTrue);

      // Mark clean
      await provider.markRoomClean(emptyRoom.id);
      final cleanRoom = provider.getRoomById(emptyRoom.id);
      expect(cleanRoom?.isEmpty, isTrue);
    });

    test('Check-in and check-out guest flow', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final emptyRoom = provider.allRooms.firstWhere((r) => r.isEmpty);
      expect(emptyRoom.status, equals(RoomStatus.empty));

      // Check-in guest
      final guest = Guest(
        name: 'John Doe',
        phone: '+1 800 555 0199',
        checkInDate: DateTime.now(),
      );
      await provider.checkInGuest(roomId: emptyRoom.id, guest: guest);

      final occupiedRoom = provider.getRoomById(emptyRoom.id);
      expect(occupiedRoom?.isOccupied, isTrue);
      expect(occupiedRoom?.guest?.name, equals('John Doe'));

      // Add food item
      final foodItem = OrderItem(
        id: 'food_1',
        title: 'Club Sandwich',
        category: OrderCategory.food,
        unitPrice: 14.0,
        quantity: 2,
        timestamp: DateTime.now(),
      );
      await provider.addOrderItem(emptyRoom.id, foodItem);

      final roomWithOrder = provider.getRoomById(emptyRoom.id);
      expect(roomWithOrder?.orders.length, equals(1));
      expect(roomWithOrder?.foodTotal, equals(28.0));

      // Check-out guest
      await provider.checkOutGuest(emptyRoom.id);
      final checkedOutRoom = provider.getRoomById(emptyRoom.id);
      expect(checkedOutRoom?.isCleaning, isTrue);
      expect(checkedOutRoom?.guest, isNull);

      // Mark clean
      await provider.markRoomClean(emptyRoom.id);
      final cleanRoom = provider.getRoomById(emptyRoom.id);
      expect(cleanRoom?.isEmpty, isTrue);
    });

    test('Filters by status including reserved, floor, bed count and search query', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      // Filter by Reserved
      provider.setStatusFilter(RoomStatus.reserved);
      expect(provider.filteredRooms.every((r) => r.isReserved), isTrue);
      expect(provider.filteredRooms.isNotEmpty, isTrue);

      // Filter by floor 1
      provider.setStatusFilter(null);
      provider.setFloorFilter(1);
      expect(provider.filteredRooms.every((r) => r.floor == 1), isTrue);

      // Filter by bed count 1
      provider.setBedFilter(1);
      expect(provider.filteredRooms.every((r) => r.floor == 1 && r.bedCount == 1), isTrue);

      // Search query
      provider.setSearchQuery('101');
      expect(provider.filteredRooms.length, equals(1));
      expect(provider.filteredRooms.first.roomNumber, equals('101'));

      provider.clearFilters();
      expect(provider.filteredRooms.length, equals(80));
    });
  });

  group('Restaurant, KDS & Transportation Integration Tests', () {
    test('Placing kitchen order broadcasts to KDS and auto-appends to occupied room bill', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      // Find an occupied room
      final occupiedRoom = provider.allRooms.firstWhere((r) => r.isOccupied);
      final initialOrdersCount = occupiedRoom.orders.length;
      final initialBill = occupiedRoom.runningBillTotal;

      final testItem = OrderItem(
        id: 'test_kebab_01',
        title: 'Iraqi Lamb Kebab & Rice',
        titleAr: 'كباب عراقي مشوي مع تمن عنبر',
        category: OrderCategory.food,
        unitPrice: 22.0,
        quantity: 2,
        timestamp: DateTime.now(),
      );

      final kitchenOrder = await provider.placeKitchenOrder(
        roomNumber: occupiedRoom.roomNumber,
        item: testItem,
        notes: 'Extra sumac on bread',
      );

      expect(kitchenOrder.status, equals(KitchenOrderStatus.pending));
      expect(kitchenOrder.totalPrice, equals(44.0));
      expect(provider.kitchenOrders.first.id, equals(kitchenOrder.id));

      // Verify room bill updated
      final updatedRoom = provider.getRoomById(occupiedRoom.id);
      expect(updatedRoom?.orders.length, equals(initialOrdersCount + 1));
      expect(updatedRoom?.runningBillTotal, equals(initialBill + 44.0));

      // Test KDS Status transitions: Pending -> Preparing -> Ready -> Delivered
      await provider.updateKitchenOrderStatus(kitchenOrder.id, KitchenOrderStatus.preparing);
      expect(
        provider.kitchenOrders.firstWhere((o) => o.id == kitchenOrder.id).status,
        equals(KitchenOrderStatus.preparing),
      );

      await provider.updateKitchenOrderStatus(kitchenOrder.id, KitchenOrderStatus.ready);
      expect(
        provider.kitchenOrders.firstWhere((o) => o.id == kitchenOrder.id).status,
        equals(KitchenOrderStatus.ready),
      );

      await provider.updateKitchenOrderStatus(kitchenOrder.id, KitchenOrderStatus.delivered);
      expect(
        provider.kitchenOrders.firstWhere((o) => o.id == kitchenOrder.id).status,
        equals(KitchenOrderStatus.delivered),
      );
    });

    test('Booking pilgrimage transportation appends charge to room folio if paidByRoom', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final occupiedRoom = provider.allRooms.firstWhere((r) => r.isOccupied);
      final initialBill = occupiedRoom.runningBillTotal;

      final trip = TransportationTrip(
        id: 'test_trip_najaf',
        roomNumber: occupiedRoom.roomNumber,
        guestName: occupiedRoom.guest?.name ?? 'Test Guest',
        driverName: 'Karrar Al-Asadi',
        vehiclePlate: 'Najaf 44120',
        route: 'Najaf Int. Airport (VIP Shuttle)',
        routeAr: 'مطار النجف الأشرف الدولي (نقل خاص)',
        cost: 45.0,
        paidByRoom: true,
        timestamp: DateTime.now(),
      );

      await provider.bookTransportation(trip);

      expect(provider.transportationTrips.first.id, equals('test_trip_najaf'));
      final updatedRoom = provider.getRoomById(occupiedRoom.id);
      expect(updatedRoom?.runningBillTotal, equals(initialBill + 45.0));
    });

    test('Recording cashier shift audit updates audit list and financial totals', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final initialAuditsCount = provider.accountingAudits.length;
      final audit = AccountingAudit(
        id: 'audit_test_01',
        shiftId: 'SH-2026-11-06-M',
        shiftType: ShiftType.morning,
        cashierId: 'CASHIER-TEST',
        cashierName: 'Haidar Al-Musawi',
        openingCash: 500.0,
        roomRevenue: 3000.0,
        restaurantRevenue: 1200.0,
        transportRevenue: 400.0,
        laundryRevenue: 100.0,
        expenses: 250.0,
        cashCollected: 3100.0,
        cardCollected: 1600.0,
        timestamp: DateTime.now(),
      );

      await provider.recordShiftAudit(audit);

      expect(provider.accountingAudits.length, equals(initialAuditsCount + 1));
      expect(provider.accountingAudits.first.shiftId, equals('SH-2026-11-06-M'));
      expect(provider.accountingAudits.first.grossRevenue, equals(4700.0));
      expect(provider.accountingAudits.first.netIncome, equals(4450.0));
    });
  });

  group('Folio Billing Engine, Drawer Reconciliation & Night Audit Tests', () {
    test('Folio calculates room stay charges with seasonal pricing and automated aggregation', () {
      final checkIn = DateTime.now().subtract(const Duration(days: 2));
      final folio = Folio(
        id: 'fol_test_101',
        roomNumber: '101',
        guestName: 'Pilgrim Guest',
        checkInDate: checkIn,
        nightlyRate: 100.0,
        season: DynamicSeason.arbaeenPeak, // 1.5x multiplier -> $150/night
        discountAmount: 20.0,
        taxRate: 0.05,
        serviceChargeRate: 0.05,
        paidAmount: 100.0,
        invoiceNumber: 'INV-TEST-101',
        createdAt: checkIn,
        transactions: [
          FolioTransaction(
            id: 'tx_1',
            folioId: 'fol_test_101',
            title: 'Iraqi Biryani Dinner',
            category: TransactionCategory.foodBeverage,
            amount: 40.0,
            timestamp: DateTime.now(),
          ),
          FolioTransaction(
            id: 'tx_2',
            folioId: 'fol_test_101',
            title: 'Haram Holy Shrine Shuttle',
            category: TransactionCategory.transportation,
            amount: 30.0,
            timestamp: DateTime.now(),
          ),
        ],
      );

      expect(folio.stayNights, equals(2));
      expect(folio.effectiveNightlyRate, equals(150.0));
      expect(folio.roomStayTotal, equals(300.0));
      expect(folio.foodBeverageTotal, equals(40.0));
      expect(folio.transportationTotal, equals(30.0));
      expect(folio.subtotal, equals(370.0));
      expect(folio.taxAmount, equals(17.5)); // (370 - 20) * 0.05
      expect(folio.serviceChargeAmount, equals(17.5));
      expect(folio.grandTotal, equals(385.0)); // 350 + 17.5 + 17.5
      expect(folio.balanceDue, equals(285.0)); // 385 - 100
      expect(folio.isFullyPaid, isFalse);
    });

    test('Check-in creates active Folio, orders append transactions, and payments reduce balance due', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final emptyRoom = provider.allRooms.firstWhere((r) => r.isEmpty);
      final guest = Guest(
        name: 'Iman Al-Kadhimi',
        phone: '+964 770 123 9988',
        checkInDate: DateTime.now(),
      );

      // 1. Check in guest
      await provider.checkInGuest(
        roomId: emptyRoom.id,
        guest: guest,
        season: DynamicSeason.ashuraPeak,
      );

      final activeFolio = provider.getActiveFolioForRoom(emptyRoom.roomNumber);
      expect(activeFolio, isNotNull);
      expect(activeFolio?.guestName, equals('Iman Al-Kadhimi'));
      expect(activeFolio?.season, equals(DynamicSeason.ashuraPeak));

      // 2. Add an order item
      final foodItem = OrderItem(
        id: 'food_folio_test',
        title: 'Masgouf Fish',
        category: OrderCategory.food,
        unitPrice: 25.0,
        quantity: 1,
        timestamp: DateTime.now(),
      );
      await provider.addOrderItem(emptyRoom.id, foodItem);

      final updatedFolio = provider.getActiveFolioForRoom(emptyRoom.roomNumber);
      expect(updatedFolio?.foodBeverageTotal, equals(25.0));
      expect(updatedFolio?.transactions.length, equals(1));

      // 3. Record a payment
      final initialBalance = updatedFolio!.balanceDue;
      await provider.recordFolioPayment(
        folioId: updatedFolio.id,
        amount: 50.0,
        paymentMethod: 'Cash USD',
        notes: 'Deposit receipt',
      );

      final paidFolio = provider.getActiveFolioForRoom(emptyRoom.roomNumber);
      expect(paidFolio?.paidAmount, equals(50.0));
      expect(paidFolio?.balanceDue, equals((initialBalance - 50.0).clamp(0.0, double.infinity)));
    });

    test('Cashier drawer reconciliation detects cash discrepancies accurately', () {
      final auditWithVariance = AccountingAudit(
        id: 'audit_var_01',
        shiftId: 'SH-TEST-VAR',
        shiftType: ShiftType.morning,
        cashierId: 'CASHIER-01',
        cashierName: 'Ali',
        openingCash: 500.0,
        roomRevenue: 2000.0,
        restaurantRevenue: 500.0,
        transportRevenue: 200.0,
        laundryRevenue: 50.0,
        expenses: 150.0,
        cashCollected: 2200.0,
        cardCollected: 550.0,
        actualCashCount: 2530.0, // Expected: 500 + 2200 - 150 = 2550 -> Discrepancy: -20
        status: AuditStatus.closed,
        timestamp: DateTime.now(),
      );

      expect(auditWithVariance.expectedCash, equals(2550.0));
      expect(auditWithVariance.discrepancy, equals(-20.0));
      expect(auditWithVariance.hasDiscrepancy, isTrue);
    });

    test('Night Audit routine posts stay charges, reconciles books, and closes out daily ledger', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final initialAuditsCount = provider.accountingAudits.length;
      final nightAudit = await provider.runNightAudit(
        auditorName: 'Senior Night Auditor',
        notes: 'Ashura peak night audit completed successfully',
      );

      expect(nightAudit.isNightAudit, isTrue);
      expect(nightAudit.status, equals(AuditStatus.reconciled));
      expect(provider.accountingAudits.length, equals(initialAuditsCount + 1));
      expect(provider.accountingAudits.first.id, equals(nightAudit.id));
    });
  });

  group('Expense Management & Petty Cash Tests', () {
    test('ExpenseItem serialization, localized labels, and getters', () {
      final now = DateTime.now();
      final expense = ExpenseItem(
        id: 'exp_test_01',
        amount: 175.50,
        category: ExpenseCategory.foodInventory,
        paymentMethod: ExpensePaymentMethod.cash,
        recordedBy: 'Duty Cashier',
        title: 'Fresh Vegetables & Spices',
        titleAr: 'خضروات وتوابل طازجة',
        description: 'Daily market purchase',
        timestamp: now,
        shiftId: 'SH-M-01',
        receiptNumber: 'RCP-5501',
      );

      expect(expense.isPaidInCash, isTrue);
      expect(expense.localizedTitle('en'), equals('Fresh Vegetables & Spices'));
      expect(expense.localizedTitle('ar'), equals('خضروات وتوابل طازجة'));

      final json = expense.toJson();
      final deserialized = ExpenseItem.fromJson(json);

      expect(deserialized.id, equals(expense.id));
      expect(deserialized.amount, equals(175.50));
      expect(deserialized.category, equals(ExpenseCategory.foodInventory));
      expect(deserialized.paymentMethod, equals(ExpensePaymentMethod.cash));
      expect(deserialized.receiptNumber, equals('RCP-5501'));
    });

    test('Seed data includes operational expenses and loads in HotelProvider', () async {
      final seedExpenses = SeedData.generateSeedExpenses();
      expect(seedExpenses.length, greaterThanOrEqualTo(5));

      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      expect(provider.expenses.isNotEmpty, isTrue);
      expect(provider.totalAllExpenses, greaterThan(0));
      expect(provider.totalCashExpenses, greaterThan(0));
      expect(provider.totalOperatingExpenses, equals(provider.totalAllExpenses));
      expect(provider.netOperatingIncome, equals(provider.todaysTotalRevenue - provider.totalOperatingExpenses));
    });

    test('Recording a cash expense automatically deducts from shift cash drawer balance', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final initialExpensesCount = provider.expenses.length;
      final targetShift = provider.accountingAudits.first;
      final initialDrawerExpenses = targetShift.expenses;
      final initialExpectedCash = targetShift.expectedCash;

      final cashExpense = ExpenseItem(
        id: 'exp_drawer_test',
        amount: 80.0,
        category: ExpenseCategory.pettyCashMisc,
        paymentMethod: ExpensePaymentMethod.cash,
        recordedBy: 'Shift Lead',
        title: 'Hospitality Cardamom & Tea',
        timestamp: DateTime.now(),
        shiftId: targetShift.shiftId,
      );

      await provider.recordExpense(cashExpense);

      expect(provider.expenses.length, equals(initialExpensesCount + 1));
      expect(provider.expenses.first.id, equals('exp_drawer_test'));

      final updatedShift = provider.accountingAudits.firstWhere((a) => a.shiftId == targetShift.shiftId);
      expect(updatedShift.expenses, equals(initialDrawerExpenses + 80.0));
      expect(updatedShift.expectedCash, equals(initialExpectedCash - 80.0));
    });

    test('Recording a non-cash expense affects net income without deducting drawer cash', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final targetShift = provider.accountingAudits.first;
      final initialDrawerExpenses = targetShift.expenses;
      final initialExpectedCash = targetShift.expectedCash;
      final initialNetIncome = provider.netOperatingIncome;

      final cardExpense = ExpenseItem(
        id: 'exp_card_test',
        amount: 250.0,
        category: ExpenseCategory.transportationFuel,
        paymentMethod: ExpensePaymentMethod.companyCard,
        recordedBy: 'Fleet Manager',
        title: 'Van Transmission Service',
        timestamp: DateTime.now(),
        shiftId: targetShift.shiftId,
      );

      await provider.recordExpense(cardExpense);

      final updatedShift = provider.accountingAudits.firstWhere((a) => a.shiftId == targetShift.shiftId);
      // Drawer is untouched for non-cash expense
      expect(updatedShift.expenses, equals(initialDrawerExpenses));
      expect(updatedShift.expectedCash, equals(initialExpectedCash));

      // But overall net income decreases by 250.0
      expect(provider.netOperatingIncome, closeTo(initialNetIncome - 250.0, 0.01));
    });

    test('Deleting an expense reverts its impact on drawer and total expenses', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final targetShift = provider.accountingAudits.first;
      final initialExpensesCount = provider.expenses.length;
      final initialDrawerExpenses = targetShift.expenses;

      final tempExpense = ExpenseItem(
        id: 'exp_to_delete',
        amount: 45.0,
        category: ExpenseCategory.pettyCashMisc,
        paymentMethod: ExpensePaymentMethod.cash,
        recordedBy: 'Test Cashier',
        title: 'Temporary Cleaning Supplies',
        timestamp: DateTime.now(),
        shiftId: targetShift.shiftId,
      );

      await provider.recordExpense(tempExpense);
      expect(provider.expenses.length, equals(initialExpensesCount + 1));

      final deleted = await provider.deleteExpense('exp_to_delete');
      expect(deleted, isTrue);
      expect(provider.expenses.length, equals(initialExpensesCount));

      final revertedShift = provider.accountingAudits.firstWhere((a) => a.shiftId == targetShift.shiftId);
      expect(revertedShift.expenses, equals(initialDrawerExpenses));
    });
  });

  group('Role-Based Access Control (RBAC) & Authentication Tests', () {
    test('AppUser permissions matrix properly segments Owner, Receptionist, Cashier, and Kitchen roles', () {
      final owner = AppUser.defaultUsers.firstWhere((u) => u.role == UserRole.owner);
      final receptionist = AppUser.defaultUsers.firstWhere((u) => u.role == UserRole.receptionist);
      final cashier = AppUser.defaultUsers.firstWhere((u) => u.role == UserRole.cashier);
      final kitchen = AppUser.defaultUsers.firstWhere((u) => u.role == UserRole.kitchen);

      // 1. Owner has unrestricted access
      expect(owner.hasPermission(AppPermission.viewDashboard), isTrue);
      expect(owner.hasPermission(AppPermission.manageRooms), isTrue);
      expect(owner.hasPermission(AppPermission.deleteRoom), isTrue);
      expect(owner.hasPermission(AppPermission.resetDatabase), isTrue);
      expect(owner.hasPermission(AppPermission.runNightAudit), isTrue);
      expect(owner.hasPermission(AppPermission.deleteExpense), isTrue);
      expect(owner.hasPermission(AppPermission.overrideSeasonalPricing), isTrue);
      expect(owner.hasPermission(AppPermission.manageCampaigns), isTrue);
      expect(owner.hasPermission(AppPermission.modifyBilledOrders), isTrue);

      // 2. Receptionist permissions
      expect(receptionist.hasPermission(AppPermission.viewDashboard), isTrue);
      expect(receptionist.hasPermission(AppPermission.checkInGuest), isTrue);
      expect(receptionist.hasPermission(AppPermission.reserveRoom), isTrue);
      expect(receptionist.hasPermission(AppPermission.bookTransportation), isTrue);
      // Denied actions for receptionist
      expect(receptionist.hasPermission(AppPermission.manageRooms), isFalse);
      expect(receptionist.hasPermission(AppPermission.deleteRoom), isFalse);
      expect(receptionist.hasPermission(AppPermission.runNightAudit), isFalse);
      expect(receptionist.hasPermission(AppPermission.deleteExpense), isFalse);
      expect(receptionist.hasPermission(AppPermission.reconcileDrawer), isFalse);
      expect(receptionist.hasPermission(AppPermission.manageCampaigns), isFalse);

      // 3. Cashier permissions
      expect(cashier.hasPermission(AppPermission.settlePayments), isTrue);
      expect(cashier.hasPermission(AppPermission.reconcileDrawer), isTrue);
      expect(cashier.hasPermission(AppPermission.recordExpense), isTrue);
      expect(cashier.hasPermission(AppPermission.viewExecutiveDashboard), isTrue);
      // Denied actions for cashier
      expect(cashier.hasPermission(AppPermission.deleteExpense), isFalse);
      expect(cashier.hasPermission(AppPermission.deleteRoom), isFalse);
      expect(cashier.hasPermission(AppPermission.resetDatabase), isFalse);
      expect(cashier.hasPermission(AppPermission.overrideSeasonalPricing), isFalse);
      expect(cashier.hasPermission(AppPermission.manageCampaigns), isFalse);

      // 4. Kitchen permissions
      expect(kitchen.hasPermission(AppPermission.accessKds), isTrue);
      expect(kitchen.hasPermission(AppPermission.updateKdsStatus), isTrue);
      // Kitchen cannot modify rooms, view executive financials, or manage folios
      expect(kitchen.hasPermission(AppPermission.viewDashboard), isFalse);
      expect(kitchen.hasPermission(AppPermission.checkInGuest), isFalse);
      expect(kitchen.hasPermission(AppPermission.viewExecutiveDashboard), isFalse);
      expect(kitchen.hasPermission(AppPermission.manageCampaigns), isFalse);
    });

    test('AuthProvider authentication with 4-digit PIN and profile switching', () async {
      final auth = AuthProvider();
      while (auth.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      // Default should be General Manager / Owner
      expect(auth.currentUser.role, equals(UserRole.owner));
      expect(auth.isAuthenticated, isTrue);

      // Switch to Receptionist with valid PIN
      final receptionist = auth.allUsers.firstWhere((u) => u.role == UserRole.receptionist);
      final success = await auth.loginWithPin(receptionist.id, receptionist.pin);
      expect(success, isTrue);
      expect(auth.currentUser.id, equals(receptionist.id));
      expect(auth.isReceptionist, isTrue);

      // Attempt invalid PIN
      final failed = await auth.loginWithPin(receptionist.id, '9999');
      expect(failed, isFalse);

      // Immediate profile switch for handover
      final cashier = auth.allUsers.firstWhere((u) => u.role == UserRole.cashier);
      await auth.switchUserImmediate(cashier);
      expect(auth.currentUser.id, equals(cashier.id));
      expect(auth.isCashier, isTrue);
    });

    test('Manager PIN validation authorizes sensitive operations', () async {
      final auth = AuthProvider();
      while (auth.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      // Owner PIN is '1111'
      expect(auth.validateManagerPin('1111'), isTrue);
      expect(auth.validateManagerPin('1111 '), isTrue); // trimmed check

      // Non-owner PINs should not validate as Manager Authorization
      expect(auth.validateManagerPin('2222'), isFalse);
      expect(auth.validateManagerPin('3333'), isFalse);
      expect(auth.validateManagerPin('4444'), isFalse);
      expect(auth.validateManagerPin('0000'), isFalse);
    });

    test('Terminal lock and unlock state transition', () async {
      final auth = AuthProvider();
      while (auth.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      expect(auth.isAuthenticated, isTrue);
      await auth.logout();
      expect(auth.isAuthenticated, isFalse);
      expect(auth.hasPermission(AppPermission.checkInGuest), isFalse);

      // Unlock with PIN
      final unlocked = await auth.loginWithPin(auth.currentUser.id, auth.currentUser.pin);
      expect(unlocked, isTrue);
      expect(auth.isAuthenticated, isTrue);
    });

    test('AppUser model JSON serialization and localized labels', () {
      final user = AppUser.defaultUsers.first;
      final json = user.toJson();
      final deserialized = AppUser.fromJson(json);

      expect(deserialized.id, equals(user.id));
      expect(deserialized.username, equals(user.username));
      expect(deserialized.role, equals(UserRole.owner));
      expect(deserialized.pin, equals('1111'));
      expect(deserialized.localizedName('en'), contains('General Manager'));
      expect(deserialized.localizedName('ar'), contains('المدير العام'));
      expect(deserialized.localizedRole('ar'), contains('المدير العام'));
    });
  });

  group('LanguageProvider Tests', () {
    test('Toggle language switches between English and Arabic', () {
      final langProvider = LanguageProvider();
      expect(langProvider.locale.languageCode, equals('en'));
      expect(langProvider.isArabic, isFalse);
      expect(langProvider.textDirection, equals(TextDirection.ltr));

      langProvider.toggleLanguage();
      expect(langProvider.locale.languageCode, equals('ar'));
      expect(langProvider.isArabic, isTrue);
      expect(langProvider.textDirection, equals(TextDirection.rtl));

      langProvider.toggleLanguage();
      expect(langProvider.locale.languageCode, equals('en'));
      expect(langProvider.isArabic, isFalse);
    });
  });

  group('Widget UI Smoke Tests', () {
    testWidgets('HotelManagementApp mounts and displays dashboard with compact rooms and nav buttons', (WidgetTester tester) async {
      await tester.pumpWidget(const HotelManagementApp());
      await tester.pumpAndSettle();

      // Verify app name is present
      expect(find.text('Grand Oasis Hotel'), findsOneWidget);

      // Verify KPI stats are displayed
      expect(find.byIcon(Icons.hotel_rounded), findsWidgets);
      expect(find.byIcon(Icons.check_circle_rounded), findsWidgets);
      expect(find.byIcon(Icons.bookmark_rounded), findsWidgets);

      // Verify search field exists
      expect(find.byType(TextField), findsOneWidget);

      // Verify KDS and Executive action buttons are present in AppBar
      expect(find.byIcon(Icons.restaurant_menu_rounded), findsOneWidget);
      expect(find.byIcon(Icons.query_stats_rounded), findsOneWidget);

      // Verify UserProfileButton is present in AppBar
      expect(find.byType(UserProfileButton), findsOneWidget);

      // Tap UserProfileButton to open AuthSwitchUserDialog
      await tester.tap(find.byType(UserProfileButton));
      await tester.pumpAndSettle();

      // Verify dialog is visible
      expect(find.byType(AuthSwitchUserDialog), findsOneWidget);
      expect(find.text('Staff Profile & Access'), findsOneWidget);
      expect(find.textContaining('Sayyid Murtadha'), findsWidgets);

      // Close dialog
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byType(AuthSwitchUserDialog), findsNothing);
    });

    testWidgets('ManagerAuthDialog validates and authorizes correctly with quick demo fill', (WidgetTester tester) async {
      bool? authResult;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
          ],
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () async {
                      authResult = await ManagerAuthDialog.prompt(
                        context,
                        actionTitle: 'Test Sensitive Action',
                      );
                    },
                    child: const Text('Open Prompt'),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Prompt'));
      await tester.pumpAndSettle();

      expect(find.byType(ManagerAuthDialog), findsOneWidget);
      expect(find.text('Manager Authorization Required'), findsOneWidget);
      expect(find.text('Test Sensitive Action'), findsOneWidget);

      // Tap quick fill PIN: 1111
      await tester.tap(find.text('PIN: 1111'));
      await tester.pumpAndSettle();

      // Dialog should close with true
      expect(find.byType(ManagerAuthDialog), findsNothing);
      expect(authResult, isTrue);
    });
  });

  group('Professional Bilingual PDF Financial Reporting Tests', () {
    test('PdfReportOptions model sets properties and flags accurately', () {
      final now = DateTime.now();
      final optionsEn = PdfReportOptions(
        tier: ReportTier.executiveSummary,
        languageCode: 'en',
        periodName: 'Today (24 Hours)',
        periodMultiplier: 1.0,
        generatedByName: 'Sayyid Murtadha',
        generatedByRole: 'General Manager',
        generatedAt: now,
      );

      expect(optionsEn.tier, equals(ReportTier.executiveSummary));
      expect(optionsEn.languageCode, equals('en'));
      expect(optionsEn.isArabic, isFalse);
      expect(optionsEn.periodMultiplier, equals(1.0));

      final optionsAr = PdfReportOptions(
        tier: ReportTier.detailedLedger,
        languageCode: 'ar',
        periodName: 'موسم زيارة الأربعين المقدسة',
        periodMultiplier: 3.5,
        generatedByName: 'السيد مرتضى الحسيني',
        generatedByRole: 'المدير العام',
        generatedAt: now,
      );

      expect(optionsAr.tier, equals(ReportTier.detailedLedger));
      expect(optionsAr.languageCode, equals('ar'));
      expect(optionsAr.isArabic, isTrue);
      expect(optionsAr.periodMultiplier, equals(3.5));
    });

    test('PdfReportService generates valid Tier 1 Executive Summary PDF in English and Arabic', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final now = DateTime.now();

      // Test English Executive Summary
      final optionsEn = PdfReportOptions(
        tier: ReportTier.executiveSummary,
        languageCode: 'en',
        periodName: 'Today (24 Hours)',
        periodMultiplier: 1.0,
        generatedByName: 'Sayyid Murtadha',
        generatedByRole: 'General Manager',
        generatedAt: now,
      );

      final bytesEn = await PdfReportService.generateReport(
        hotelProvider: provider,
        options: optionsEn,
      );

      expect(bytesEn.isNotEmpty, isTrue);
      expect(bytesEn.length, greaterThan(500));
      // PDF file magic bytes: %PDF
      expect(String.fromCharCodes(bytesEn.take(4)), equals('%PDF'));

      // Test Arabic Executive Summary
      final optionsAr = PdfReportOptions(
        tier: ReportTier.executiveSummary,
        languageCode: 'ar',
        periodName: 'اليوم (24 ساعة)',
        periodMultiplier: 1.0,
        generatedByName: 'السيد مرتضى الحسيني',
        generatedByRole: 'المدير العام',
        generatedAt: now,
      );

      final bytesAr = await PdfReportService.generateReport(
        hotelProvider: provider,
        options: optionsAr,
      );

      expect(bytesAr.isNotEmpty, isTrue);
      expect(bytesAr.length, greaterThan(500));
      expect(String.fromCharCodes(bytesAr.take(4)), equals('%PDF'));
    });

    test('PdfReportService generates valid Tier 2 Detailed Accounting Ledger PDF in English and Arabic', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final now = DateTime.now();

      // Test English Detailed Ledger
      final optionsDetailedEn = PdfReportOptions(
        tier: ReportTier.detailedLedger,
        languageCode: 'en',
        periodName: 'This Week (7 Days)',
        periodMultiplier: 6.8,
        generatedByName: 'Mustafa Al-Bayati',
        generatedByRole: 'Senior Auditor',
        generatedAt: now,
      );

      final bytesDetailedEn = await PdfReportService.generateReport(
        hotelProvider: provider,
        options: optionsDetailedEn,
      );

      expect(bytesDetailedEn.isNotEmpty, isTrue);
      expect(bytesDetailedEn.length, greaterThan(1000));
      expect(String.fromCharCodes(bytesDetailedEn.take(4)), equals('%PDF'));

      // Test Arabic Detailed Ledger
      final optionsDetailedAr = PdfReportOptions(
        tier: ReportTier.detailedLedger,
        languageCode: 'ar',
        periodName: 'هذا الأسبوع',
        periodMultiplier: 6.8,
        generatedByName: 'مصطفى البياتي',
        generatedByRole: 'رئيس قسم الحسابات والتدقيق',
        generatedAt: now,
      );

      final bytesDetailedAr = await PdfReportService.generateReport(
        hotelProvider: provider,
        options: optionsDetailedAr,
      );

      expect(bytesDetailedAr.isNotEmpty, isTrue);
      expect(bytesDetailedAr.length, greaterThan(1000));
      expect(String.fromCharCodes(bytesDetailedAr.take(4)), equals('%PDF'));
    });

    testWidgets('PdfReportExportDialog renders with tier selection, language selection, and period chips', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => HotelProvider()),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
          ],
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const Scaffold(
              body: PdfReportExportDialog(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify header and options
      expect(find.text('Export PDF & Print Report'), findsOneWidget);
      expect(find.text('Bilingual PDF Financial Reports'), findsOneWidget);
      expect(find.text('Report Scope & Tier'), findsOneWidget);
      expect(find.textContaining('Tier 1: Executive Summary'), findsOneWidget);
      expect(find.textContaining('Tier 2: Detailed Accounting Ledger'), findsOneWidget);

      // Verify action buttons
      expect(find.text('Preview & Print PDF'), findsOneWidget);
      expect(find.text('Print Document'), findsOneWidget);
      expect(find.text('Save Document'), findsOneWidget);

      // Tap on Tier 2 Detailed Ledger
      await tester.tap(find.textContaining('Tier 2: Detailed Accounting Ledger'));
      await tester.pumpAndSettle();

      // Tap on Arabic language chip
      await tester.tap(find.textContaining('العربية'));
      await tester.pumpAndSettle();

      // Tap on Arbaeen choice chip
      await tester.tap(find.textContaining('Arbaeen'));
      await tester.pumpAndSettle();
    });

    testWidgets('ExecutiveDashboardScreen PDF export action opens PdfReportExportDialog', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => HotelProvider()),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
          ],
          child: const MaterialApp(
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: ExecutiveDashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find the PDF icon button in AppBar
      final pdfIconFinder = find.byIcon(Icons.picture_as_pdf_rounded);
      expect(pdfIconFinder, findsWidgets);

      // Tap the first PDF icon (in AppBar)
      await tester.tap(pdfIconFinder.first, warnIfMissed: false);
      await tester.pumpAndSettle();

      // Verify PdfReportExportDialog is shown
      expect(find.byType(PdfReportExportDialog), findsOneWidget);
      expect(find.descendant(of: find.byType(PdfReportExportDialog), matching: find.text('Export PDF & Print Report')), findsOneWidget);
      expect(find.text('Bilingual PDF Financial Reports'), findsOneWidget);

      // Close the dialog
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.byType(PdfReportExportDialog), findsNothing);
    });
  });

  group('Step-Based Manager Discount & Extra Charges Slider Tests', () {
    test('Folio model calculates 5% step discounts and manual extra charges with live precision', () {
      final now = DateTime.now();
      final baseFolio = Folio(
        id: 'fol_calc_test_1',
        roomNumber: '101',
        guestName: 'Haidar Al-Musawi',
        checkInDate: now.subtract(const Duration(hours: 24)), // 1 night
        nightlyRate: 100.0,
        season: DynamicSeason.standard, // 1.0x -> 100.0 stay cost
        invoiceNumber: 'INV-101-CALC',
        createdAt: now,
      );

      // Base: stay = 100.0, no orders -> baseCharges = 100.0, subtotal = 100.0
      expect(baseFolio.roomStayTotal, equals(100.0));
      expect(baseFolio.baseCharges, equals(100.0));
      expect(baseFolio.manualExtraChargeAmount, equals(0.0));
      expect(baseFolio.subtotal, equals(100.0));
      expect(baseFolio.discountAmount, equals(0.0));
      // Tax: 5% (5.0), Service: 5% (5.0) -> Grand Total: 110.0
      expect(baseFolio.taxAmount, equals(5.0));
      expect(baseFolio.serviceChargeAmount, equals(5.0));
      expect(baseFolio.grandTotal, equals(110.0));
      expect(baseFolio.balanceDue, equals(110.0));

      // 1. Apply 15% Manager Discount (5% increment step)
      final discountedFolio = baseFolio.copyWith(discountPercentage: 15.0);
      expect(discountedFolio.discountPercentage, equals(15.0));
      expect(discountedFolio.effectiveDiscountAmount, equals(15.0));
      expect(discountedFolio.taxableAmount, equals(85.0));
      expect(discountedFolio.taxAmount, closeTo(4.25, 0.001));
      expect(discountedFolio.serviceChargeAmount, closeTo(4.25, 0.001));
      expect(discountedFolio.grandTotal, closeTo(93.50, 0.001));
      expect(discountedFolio.balanceDue, closeTo(93.50, 0.001));

      // 2. Apply 10% Extra Charge Surcharge (e.g. Late Checkout) + 15% Discount
      final surchargeFolio = baseFolio.copyWith(
        extraChargePercentage: 10.0,
        extraChargeReason: 'Late Checkout Penalty',
        discountPercentage: 15.0,
      );
      // Extra charge: 10% of 100.0 = 10.0
      expect(surchargeFolio.manualExtraChargeAmount, equals(10.0));
      // Subtotal with extra charge: 110.0
      expect(surchargeFolio.subtotal, equals(110.0));
      // Discount: 15% of 110.0 = 16.50
      expect(surchargeFolio.effectiveDiscountAmount, closeTo(16.50, 0.001));
      // Taxable: 110.0 - 16.50 = 93.50
      expect(surchargeFolio.taxableAmount, closeTo(93.50, 0.001));
      // Taxes (10% total): 9.35
      expect(surchargeFolio.grandTotal, closeTo(102.85, 0.001));

      // 3. 100% Full Manager Waiver / VIP Charity Stay (100% max slider limit)
      final complimentaryFolio = baseFolio.copyWith(discountPercentage: 100.0);
      expect(complimentaryFolio.effectiveDiscountAmount, equals(100.0));
      expect(complimentaryFolio.taxableAmount, equals(0.0));
      expect(complimentaryFolio.grandTotal, equals(0.0));
      expect(complimentaryFolio.balanceDue, equals(0.0));
      expect(complimentaryFolio.isFullyPaid, isTrue);
    });

    test('Folio serialization and copyWith preserves slider adjustments and reason note', () {
      final now = DateTime.now();
      final folio = Folio(
        id: 'fol_serial_test',
        roomNumber: '205',
        guestName: 'Ali Reza',
        checkInDate: now,
        nightlyRate: 120.0,
        discountPercentage: 25.0,
        extraChargePercentage: 15.0,
        extraChargeReason: 'VIP Room Setup & Welcome Platter',
        invoiceNumber: 'INV-205-SER',
        createdAt: now,
      );

      final json = folio.toJson();
      expect(json['discountPercentage'], equals(25.0));
      expect(json['extraChargePercentage'], equals(15.0));
      expect(json['extraChargeReason'], equals('VIP Room Setup & Welcome Platter'));

      final deserialized = Folio.fromJson(json);
      expect(deserialized.id, equals(folio.id));
      expect(deserialized.discountPercentage, equals(25.0));
      expect(deserialized.extraChargePercentage, equals(15.0));
      expect(deserialized.extraChargeReason, equals('VIP Room Setup & Welcome Platter'));
    });

    test('HotelProvider updateFolioManagerAdjustments persists changes to active folio', () async {
      final provider = HotelProvider();
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final activeFolio = provider.activeFolios.first;
      final initialGrandTotal = activeFolio.grandTotal;

      // Apply 20% Discount and 10% Extra Charge
      final updated = await provider.updateFolioManagerAdjustments(
        folioId: activeFolio.id,
        discountPercentage: 20.0,
        extraChargePercentage: 10.0,
        extraChargeReason: 'Caravan Surcharge & Group Discount',
      );

      expect(updated, isTrue);

      final reloadedFolio = provider.getFolioById(activeFolio.id)!;
      expect(reloadedFolio.discountPercentage, equals(20.0));
      expect(reloadedFolio.extraChargePercentage, equals(10.0));
      expect(reloadedFolio.extraChargeReason, equals('Caravan Surcharge & Group Discount'));
      expect(reloadedFolio.grandTotal, isNot(equals(initialGrandTotal)));
    });

    testWidgets('ManagerAdjustmentSliderDialog renders live calculation card, sliders, presets and updates live', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final testFolio = Folio(
        id: 'fol_widget_test_1',
        roomNumber: '304',
        guestName: 'Murtadha Al-Husseini',
        checkInDate: DateTime.now().subtract(const Duration(days: 2)),
        nightlyRate: 100.0,
        invoiceNumber: 'INV-304-UI',
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => HotelProvider()),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
          ],
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: ManagerAdjustmentSliderDialog(folio: testFolio),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Header & Live Preview Card
      expect(find.text('Manager Discount & Extra Charges'), findsOneWidget);
      expect(find.textContaining('Room 304 • Murtadha Al-Husseini'), findsOneWidget);
      expect(find.text('Real-Time Folio Calculation'), findsOneWidget);

      // Verify Sliders & Presets are rendered
      expect(find.text('Manager Discount (5% - 100%)'), findsOneWidget);
      expect(find.text('Manual Extra Charges (5% - 100%)'), findsOneWidget);
      expect(find.byType(Slider), findsWidgets);

      // Tap 25% discount preset chip
      final chip25 = find.widgetWithText(ChoiceChip, '25%');
      expect(chip25, findsOneWidget);
      await tester.tap(chip25);
      await tester.pumpAndSettle();

      // Verify updated calculation appears
      expect(find.textContaining('-25%'), findsWidgets);

      // Verify Reset button exists
      expect(find.text('Reset to 0%'), findsOneWidget);

      // Verify Apply & Save button exists
      expect(find.text('Apply & Save Adjustments'), findsOneWidget);
    });

    testWidgets('FolioDetailDialog contains Manager Adjustments button and opens slider dialog', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => HotelProvider()),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
          ],
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  final provider = context.watch<HotelProvider>();
                  if (provider.isLoading || provider.folios.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return FolioDetailDialog(folioId: provider.folios.first.id);
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find the Manager Adjustments button in the bottom action bar
      final adjustButton = find.widgetWithText(OutlinedButton, 'Manager Discount & Extra Charges');
      expect(adjustButton, findsOneWidget);

      // Tap the button
      await tester.tap(adjustButton);
      await tester.pumpAndSettle();

      // Verify ManagerAdjustmentSliderDialog opens
      expect(find.byType(ManagerAdjustmentSliderDialog), findsOneWidget);
      expect(find.text('Real-Time Folio Calculation'), findsOneWidget);

      // Close the slider dialog
      await tester.tap(find.byIcon(Icons.close).last);
      await tester.pumpAndSettle();

      expect(find.byType(ManagerAdjustmentSliderDialog), findsNothing);
    });
  });

  group('Global / Bulk Hotel-Wide Discount & Surcharge Campaigns Tests', () {
    test('GlobalCampaign model creation, scope calculations, and serialization', () {
      final now = DateTime.now();

      // 1. Create a 15% discount campaign for rooms only
      final roomDiscount = GlobalCampaign.create(
        id: 'camp_test_1',
        title: 'Arbaeen 15% Off Rooms',
        titleAr: 'تخفيض الأربعين 15% على الغرف',
        type: CampaignType.discount,
        percentage: 15.0,
        scope: CampaignScope.roomsOnly,
        startDate: now.subtract(const Duration(days: 1)),
        endDate: now.add(const Duration(days: 10)),
        isActive: true,
        createdBy: 'Owner',
      );

      expect(roomDiscount.appliesToRooms, isTrue);
      expect(roomDiscount.appliesToDining, isFalse);
      expect(roomDiscount.appliesToTransportation, isFalse);
      expect(roomDiscount.isCurrentlyActive(), isTrue);
      expect(roomDiscount.isScheduled(), isFalse);
      expect(roomDiscount.isExpired(), isFalse);

      // Create dummy folio with stay and transactions
      final dummyFolio = Folio(
        id: 'fol_test_1',
        roomNumber: '201',
        guestName: 'Hassan Ali',
        checkInDate: now.subtract(const Duration(days: 2)),
        nightlyRate: 100.0,
        invoiceNumber: 'INV-201',
        createdAt: now.subtract(const Duration(days: 2)),
        transactions: [
          FolioTransaction(
            id: 'tx_food_1',
            folioId: 'fol_test_1',
            title: 'Kebab Dinner',
            category: TransactionCategory.foodBeverage,
            amount: 50.0,
            timestamp: now,
          ),
          FolioTransaction(
            id: 'tx_trans_1',
            folioId: 'fol_test_1',
            title: 'Airport Van',
            category: TransactionCategory.transportation,
            amount: 60.0,
            timestamp: now,
          ),
        ],
      );

      // Stay total: 2 nights * $100 = $200. Food: $50. Transport: $60.
      expect(dummyFolio.roomStayTotal, equals(200.0));
      expect(dummyFolio.foodBeverageTotal, equals(50.0));
      expect(dummyFolio.transportationTotal, equals(60.0));

      // Applicable base for roomsOnly should be exactly $200
      expect(roomDiscount.calculateApplicableBase(dummyFolio), equals(200.0));
      // 15% of $200 = $30.0
      expect(roomDiscount.calculateAdjustmentAmount(dummyFolio), equals(30.0));

      // 2. Entire Hotel Scope with 10% Surcharge
      final entireSurcharge = GlobalCampaign.create(
        id: 'camp_test_2',
        title: 'Peak Weekend 10% Surcharge',
        titleAr: 'زيادة الذروة 10%',
        type: CampaignType.surcharge,
        percentage: 10.0,
        scope: CampaignScope.entireHotel,
        startDate: now.subtract(const Duration(days: 1)),
        endDate: now.add(const Duration(days: 3)),
        isActive: true,
        createdBy: 'Owner',
      );

      expect(entireSurcharge.appliesToRooms, isTrue);
      expect(entireSurcharge.appliesToDining, isTrue);
      expect(entireSurcharge.appliesToTransportation, isTrue);

      // Applicable base for entireHotel: $200 + $50 + $60 = $310.0
      expect(entireSurcharge.calculateApplicableBase(dummyFolio), equals(310.0));
      // 10% of $310 = $31.0
      expect(entireSurcharge.calculateAdjustmentAmount(dummyFolio), equals(31.0));

      // 3. Custom Scope: dining + transport
      final customCampaign = GlobalCampaign.create(
        id: 'camp_test_3',
        title: 'Dining and Transport 20% Discount',
        type: CampaignType.discount,
        percentage: 20.0,
        scope: CampaignScope.custom,
        appliesToRooms: false,
        appliesToDining: true,
        appliesToTransportation: true,
        startDate: now.subtract(const Duration(days: 1)),
        endDate: now.add(const Duration(days: 5)),
        isActive: true,
        createdBy: 'Manager',
      );

      // Applicable base: $50 + $60 = $110.0
      expect(customCampaign.calculateApplicableBase(dummyFolio), equals(110.0));
      // 20% of $110 = $22.0
      expect(customCampaign.calculateAdjustmentAmount(dummyFolio), equals(22.0));

      // 4. JSON Serialization & Deserialization
      final json = roomDiscount.toJson();
      final fromJson = GlobalCampaign.fromJson(json);
      expect(fromJson.id, equals(roomDiscount.id));
      expect(fromJson.title, equals(roomDiscount.title));
      expect(fromJson.percentage, equals(roomDiscount.percentage));
      expect(fromJson.scope, equals(roomDiscount.scope));
      expect(fromJson.type, equals(roomDiscount.type));
      expect(fromJson.isActive, equals(roomDiscount.isActive));
    });

    test('Folio model incorporates global campaign discounts and surcharges into grand total', () {
      final now = DateTime.now();
      final folio = Folio(
        id: 'fol_calc_test',
        roomNumber: '305',
        guestName: 'Ali Karbala',
        checkInDate: now.subtract(const Duration(days: 1)),
        nightlyRate: 100.0,
        invoiceNumber: 'INV-305',
        createdAt: now.subtract(const Duration(days: 1)),
        campaignDiscountAmount: 20.0,
        campaignSurchargeAmount: 10.0,
        appliedCampaignTitle: 'Arbaeen Discount, Peak Surcharge',
      );

      // Base charges: 1 night * $100 = $100.0
      expect(folio.baseCharges, equals(100.0));
      // Surcharge: $10.0 -> Subtotal = $100 + $10 = $110.0
      expect(folio.totalExtraCharges, equals(10.0));
      expect(folio.subtotal, equals(110.0));
      // Discount: $20.0 -> Taxable = $110 - $20 = $90.0
      expect(folio.effectiveDiscountAmount, equals(20.0));
      expect(folio.taxableAmount, equals(90.0));
      // Tax: 5% of $90 = $4.50. Service charge: 5% of $90 = $4.50
      expect(folio.taxAmount, closeTo(4.50, 0.01));
      expect(folio.serviceChargeAmount, closeTo(4.50, 0.01));
      // Grand total = $90 + $4.5 + $4.5 = $99.0
      expect(folio.grandTotal, closeTo(99.0, 0.01));
      expect(folio.balanceDue, closeTo(99.0, 0.01));

      // Serialization preserves campaign amounts
      final json = folio.toJson();
      final fromJson = Folio.fromJson(json);
      expect(fromJson.campaignDiscountAmount, equals(20.0));
      expect(fromJson.campaignSurchargeAmount, equals(10.0));
      expect(fromJson.appliedCampaignTitle, equals('Arbaeen Discount, Peak Surcharge'));
    });

    test('HotelProvider loads seed campaigns and synchronizes with active folios', () async {
      final provider = HotelProvider();
      await Future.delayed(const Duration(milliseconds: 100));

      expect(provider.campaigns.isNotEmpty, isTrue);
      // Seed data includes Pilgrimage Welcome 10% Room Discount which is currently active
      final active = provider.activeCampaigns;
      expect(active.isNotEmpty, isTrue);

      // Verify that active folios have synchronized with the active campaign
      final activeFolios = provider.activeFolios;
      expect(activeFolios.isNotEmpty, isTrue);
      final folioWithDiscount = activeFolios.firstWhere((f) => f.campaignDiscountAmount > 0);
      expect(folioWithDiscount.campaignDiscountAmount, greaterThan(0.0));
      expect(folioWithDiscount.appliedCampaignTitle, isNotNull);
    });

    test('Adding and toggling campaigns immediately recalculates active folio balances', () async {
      final provider = HotelProvider();
      await Future.delayed(const Duration(milliseconds: 100));

      final now = DateTime.now();
      // Add a 20% surcharge campaign on rooms
      final surgeCampaign = GlobalCampaign.create(
        id: 'camp_surge_test',
        title: 'Rush Surge 20%',
        type: CampaignType.surcharge,
        percentage: 20.0,
        scope: CampaignScope.roomsOnly,
        startDate: now.subtract(const Duration(days: 1)),
        endDate: now.add(const Duration(days: 5)),
        isActive: true,
        createdBy: 'Owner',
      );

      await provider.addCampaign(surgeCampaign);

      // Surcharges collected should now be positive across active folios
      expect(provider.totalCampaignSurchargesCollected, greaterThan(0.0));
      final activeFolios = provider.activeFolios;
      final roomWithSurcharge = activeFolios.firstWhere((f) => f.campaignSurchargeAmount > 0);
      expect(roomWithSurcharge.campaignSurchargeAmount, greaterThan(0.0));

      // Toggle surge campaign to inactive
      await provider.toggleCampaignActive('camp_surge_test', false);

      // The surcharge should be reverted
      final afterDeactivate = provider.getActiveFolioForRoom(roomWithSurcharge.roomNumber);
      expect(afterDeactivate?.campaignSurchargeAmount ?? 0.0, equals(0.0));

      // Delete the campaign
      await provider.deleteCampaign('camp_surge_test');
      expect(provider.campaigns.any((c) => c.id == 'camp_surge_test'), isFalse);
    });

    test('New guest check-in automatically receives active campaign discounts', () async {
      final provider = HotelProvider();
      await Future.delayed(const Duration(milliseconds: 100));

      // Find an empty room
      final emptyRoom = provider.allRooms.firstWhere((r) => r.isEmpty);

      final guest = Guest(
        name: 'Mustafa Al-Najafi',
        phone: '+964 770 123 4567',
        idNumber: 'P-992211',
        checkInDate: DateTime.now(),
        adultCount: 2,
      );

      final success = await provider.checkInGuest(roomId: emptyRoom.id, guest: guest);
      expect(success, isTrue);

      final activeFolio = provider.getActiveFolioForRoom(emptyRoom.roomNumber);
      expect(activeFolio, isNotNull);
      // Because active 10% room discount campaign is in effect, new folio should have campaign discount applied
      expect(activeFolio!.campaignDiscountAmount, greaterThan(0.0));
    });

    testWidgets('CampaignEditorDialog renders step slider, presets, scope dropdown, and date pickers', (tester) async {
      final authProvider = AuthProvider();
      final hotelProvider = HotelProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: hotelProvider),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: CampaignEditorDialog(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Check title and labels
      expect(find.text('New Campaign'), findsOneWidget);
      expect(find.text('Bulk Discount'), findsOneWidget);
      expect(find.text('Bulk Surcharge'), findsOneWidget);
      expect(find.text('Campaign Title'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);

      // Verify step preset chips: 5%, 10%, 15%, 20%, 25%, 50%
      expect(find.widgetWithText(ChoiceChip, '5%'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '10%'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '15%'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '20%'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '25%'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '50%'), findsOneWidget);

      // Tap 25% chip
      await tester.tap(find.widgetWithText(ChoiceChip, '25%'));
      await tester.pumpAndSettle();
      expect(find.text('-25%'), findsOneWidget);

      // Tap Surcharge mode
      await tester.tap(find.text('Bulk Surcharge'));
      await tester.pumpAndSettle();
      expect(find.text('+25%'), findsOneWidget);
    });

    testWidgets('ExecutiveDashboardScreen renders 5th Tab and displays Campaign management view', (tester) async {
      final authProvider = AuthProvider();
      final hotelProvider = HotelProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: hotelProvider),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (ctx) {
                final hp = ctx.watch<HotelProvider>();
                if (hp.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                return const ExecutiveDashboardScreen();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify that TabBar has 5 tabs
      expect(find.byType(Tab), findsNWidgets(5));
      expect(find.text('Pricing & Campaigns'), findsOneWidget);

      // Switch to the 5th Tab
      await tester.tap(find.text('Pricing & Campaigns'));
      await tester.pumpAndSettle();

      // Verify that the campaigns management view is displayed
      expect(find.text('Global Campaigns'), findsOneWidget);
      expect(find.text('New Campaign'), findsOneWidget);
      expect(find.text('Active Campaigns'), findsWidgets);
      expect(find.text('Active Discounts Applied'), findsOneWidget);
      expect(find.text('Active Surcharges Collected'), findsOneWidget);
    });
  });

  group('Production Readiness & Audit Polish Tests', () {
    test('updateOrderQuantity and removeOrderItem sync active Folio transactions and campaigns', () async {
      final provider = HotelProvider();
      await Future.delayed(const Duration(milliseconds: 100));

      final emptyRoom = provider.allRooms.firstWhere((r) => r.isEmpty);
      await provider.checkInGuest(
        roomId: emptyRoom.id,
        guest: Guest(
          name: 'Zainab Hadi',
          phone: '+964 780 111 2222',
          checkInDate: DateTime.now(),
        ),
      );

      // Add a restaurant order campaign (20% off dining) so campaign recalculation is exercised
      final now = DateTime.now();
      await provider.addCampaign(
        GlobalCampaign.create(
          id: 'camp_dining_sync',
          title: 'Dining 20% Off',
          type: CampaignType.discount,
          percentage: 20.0,
          scope: CampaignScope.restaurantOnly,
          startDate: now.subtract(const Duration(days: 1)),
          endDate: now.add(const Duration(days: 2)),
          isActive: true,
          createdBy: 'Owner',
        ),
      );

      final order = OrderItem(
        id: 'ord_sync_1',
        title: 'Grilled Kebab',
        titleAr: 'كباب مشوي',
        category: OrderCategory.food,
        unitPrice: 25.0,
        quantity: 2,
        timestamp: now,
      );

      await provider.addOrderItem(emptyRoom.id, order);
      var folio = provider.getActiveFolioForRoom(emptyRoom.roomNumber)!;
      expect(folio.foodBeverageTotal, equals(50.0));
      final initialCampaignDiscount = folio.campaignDiscountAmount;
      expect(initialCampaignDiscount, greaterThan(0.0));

      // Increase quantity to 4 -> $100 dining
      await provider.updateOrderQuantity(emptyRoom.id, 'ord_sync_1', 4);
      folio = provider.getActiveFolioForRoom(emptyRoom.roomNumber)!;
      expect(folio.foodBeverageTotal, equals(100.0));
      expect(folio.campaignDiscountAmount, greaterThan(initialCampaignDiscount));

      // Remove order -> $0 dining and campaign discount drops accordingly
      await provider.removeOrderItem(emptyRoom.id, 'ord_sync_1');
      folio = provider.getActiveFolioForRoom(emptyRoom.roomNumber)!;
      expect(folio.foodBeverageTotal, equals(0.0));
      expect(folio.campaignDiscountAmount, lessThan(initialCampaignDiscount));
    });

    test('deleteRoom blocks deleting occupied rooms or rooms with unsettled folios', () async {
      final provider = HotelProvider();
      await Future.delayed(const Duration(milliseconds: 100));

      final occupiedRoom = provider.allRooms.firstWhere((r) => r.isOccupied);
      final deleteOccupiedResult = await provider.deleteRoom(occupiedRoom.id);
      expect(deleteOccupiedResult, isFalse);
      expect(provider.getRoomById(occupiedRoom.id), isNotNull);

      final emptyRoom = provider.allRooms.firstWhere(
        (r) => r.isEmpty && provider.getActiveFolioForRoom(r.roomNumber) == null,
      );
      final deleteEmptyResult = await provider.deleteRoom(emptyRoom.id);
      expect(deleteEmptyResult, isTrue);
      expect(provider.getRoomById(emptyRoom.id), isNull);
    });

    test('AuthProvider production mode (enableDemoMode: false) starts locked and blocks immediate switch', () async {
      final prodAuth = AuthProvider(enableDemoMode: false);
      while (prodAuth.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      expect(prodAuth.isDemoModeEnabled, isFalse);
      expect(prodAuth.isAuthenticated, isFalse);
      expect(prodAuth.hasPermission(AppPermission.viewDashboard), isFalse);

      // Immediate switch without PIN must fail in production mode
      final ownerUser = prodAuth.allUsers.firstWhere((u) => u.isOwner);
      final immediateResult = await prodAuth.switchUserImmediate(ownerUser);
      expect(immediateResult, isFalse);
      expect(prodAuth.isAuthenticated, isFalse);

      // Valid PIN unlocks session cleanly
      final pinSuccess = await prodAuth.loginWithPin(ownerUser.id, ownerUser.pin);
      expect(pinSuccess, isTrue);
      expect(prodAuth.isAuthenticated, isTrue);
      expect(prodAuth.hasPermission(AppPermission.manageCampaigns), isTrue);
    });

    testWidgets('AuthSwitchUserDialog and ManagerAuthDialog hide demo PIN helpers when demo mode disabled', (tester) async {
      final prodAuth = AuthProvider(enableDemoMode: false);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: prodAuth,
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: AuthSwitchUserDialog(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Demo PINs:'), findsNothing);
      expect(find.textContaining('Quick Auth (PIN:'), findsNothing);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: prodAuth,
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: ManagerAuthDialog(actionTitle: 'Test Audit Action'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PIN: 1111'), findsNothing);
    });

    testWidgets('ManagerAdjustmentSliderDialog preview includes active global campaign discount and surcharge', (tester) async {
      final now = DateTime.now();
      final folio = Folio(
        id: 'fol_preview_camp',
        roomNumber: '404',
        guestName: 'Karim Najaf',
        checkInDate: now.subtract(const Duration(days: 1)),
        nightlyRate: 200.0,
        invoiceNumber: 'INV-404',
        createdAt: now.subtract(const Duration(days: 1)),
        campaignDiscountAmount: 20.0,
        campaignSurchargeAmount: 10.0,
      );

      final hotelProvider = HotelProvider();
      final authProvider = AuthProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: hotelProvider),
            ChangeNotifierProvider.value(value: authProvider),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: ManagerAdjustmentSliderDialog(folio: folio),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Campaign Surcharge'), findsOneWidget);
      expect(find.text('Campaign Discount'), findsOneWidget);
      expect(find.text('Adjusted Subtotal'), findsOneWidget);
      // Initial dialog enables 10% manual discount ($20) + Campaign Surcharge ($10) + Campaign Discount ($20)
      // Base $200 + $10 = $210; Taxable = $210 - $40 = $170; +10% tax/svc ($17) = $187.00
      expect(find.text('\$187.00'), findsWidgets);

      // Disable manual discount switch to verify campaign-only preview math ($209.00)
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(find.text('\$209.00'), findsWidgets);
    });
  });

  group('LAN Server Sync, Offline Replay & WebSocket Push Tests', () {
    final directOverrides = _DirectHttpOverrides();

    test('BackendSyncService normalizes URLs, queues offline operations, and replays on reconnect', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final receivedPaths = <String>[];
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() async => server.close(force: true));

        server.listen((HttpRequest req) async {
          if (req.uri.path == '/ws' && WebSocketTransformer.isUpgradeRequest(req)) {
            final ws = await WebSocketTransformer.upgrade(req);
            ws.add(jsonEncode({
              'type': 'connected',
              'timestamp': DateTime.now().toIso8601String(),
              'payload': {'activeConnections': 2},
            }));
            // Broadcast a simulated room update from Desktop-2
            ws.add(jsonEncode({
              'type': 'room_updated',
              'entityId': '101',
              'originTerminalId': 'desktop-2',
              'timestamp': DateTime.now().toIso8601String(),
              'payload': {
                'id': 'room_101',
                'roomNumber': '101',
                'floor': 1,
                'bedCount': 1,
                'type': 'single',
                'status': 'occupied',
                'nightlyRate': 85.0,
                'orders': [],
              },
            }));
            return;
          }

          receivedPaths.add('${req.method} ${req.uri.path}');
          if (req.uri.path == '/health') {
            req.response
              ..statusCode = 200
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'status': 'ok', 'wsConnections': 2}))
              ..close();
          } else {
            req.response
              ..statusCode = 200
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'ok': true}))
              ..close();
          }
        });

        final sync = BackendSyncService(
          initialServerUrl: '127.0.0.1:${server.port}/',
        );
        addTearDown(sync.dispose);
        expect(sync.serverUrl, equals('http://127.0.0.1:${server.port}'));

        // Queue operation while offline
        sync.setNetworkOnline(false);
        await sync.sendOperation(
          method: 'POST',
          path: '/api/rooms/101/clean',
          type: SyncEventType.roomStatusChanged,
          entityId: '101',
        );
        expect(sync.pendingQueueCount, equals(1));

        // Listen for incoming WS event from desktop-2
        final remoteEvents = <LanWsMessage>[];
        final sub = sync.onRemoteEvent.listen(remoteEvents.add);
        addTearDown(sub.cancel);

        // Turn online & flush queue
        sync.setNetworkOnline(true);
        await sync.syncNow();
        await Future.delayed(const Duration(milliseconds: 100));

        expect(sync.isConnected, isTrue);
        expect(sync.isWebSocketConnected, isTrue);
        expect(sync.pendingQueueCount, equals(0));
        expect(receivedPaths, contains('POST /api/rooms/101/clean'));
        expect(remoteEvents.any((e) => e.type == 'room_updated' && e.entityId == '101'), isTrue);
      }, directOverrides);
    });

    test('HotelProvider applies WebSocket room and KDS updates in real time and rejects 409 check-in conflicts', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() async => server.close(force: true));

        WebSocket? connectedWs;
        server.listen((HttpRequest req) async {
          if (req.uri.path == '/ws' && WebSocketTransformer.isUpgradeRequest(req)) {
            connectedWs = await WebSocketTransformer.upgrade(req);
            connectedWs!.add(jsonEncode({
              'type': 'connected',
              'timestamp': DateTime.now().toIso8601String(),
              'payload': {'activeConnections': 2},
            }));
            return;
          }
          if (req.uri.path == '/health') {
            req.response
              ..statusCode = 200
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'status': 'ok', 'wsConnections': 2}))
              ..close();
          } else if (req.uri.path == '/api/bootstrap') {
            req.response
              ..statusCode = 200
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({
                'rooms': SeedData.generate80Rooms().map((r) => r.toJson()).toList(),
                'folios': [],
                'kitchenOrders': [],
                'transportationTrips': [],
                'accountingAudits': [],
                'expenses': [],
                'campaigns': [],
              }))
              ..close();
          } else if (req.uri.path.endsWith('/check-in')) {
            req.response
              ..statusCode = 409
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'error': 'Room 101 is already occupied by another terminal.'}))
              ..close();
          } else {
            req.response
              ..statusCode = 200
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'ok': true}))
              ..close();
          }
        });

        final sync = BackendSyncService(initialServerUrl: 'http://127.0.0.1:${server.port}');
        final provider = HotelProvider(syncService: sync);
        addTearDown(provider.dispose);

        while (provider.isLoading) {
          await Future.delayed(const Duration(milliseconds: 10));
        }
        await provider.connectAndBootstrapLan();
        await Future.delayed(const Duration(milliseconds: 80));

        // 1. Simulate remote KDS order arriving via WebSocket from Desktop-2
        final remoteOrder = KitchenOrder(
          id: 'kds_remote_99',
          roomNumber: '104',
          itemName: 'Masgouf Fish Platter',
          category: OrderCategory.food,
          unitPrice: 32.0,
          quantity: 1,
          status: KitchenOrderStatus.pending,
          timestamp: DateTime.now(),
        );
        connectedWs?.add(jsonEncode({
          'type': 'kds_order_updated',
          'entityId': remoteOrder.id,
          'originTerminalId': 'desktop-2',
          'timestamp': DateTime.now().toIso8601String(),
          'payload': remoteOrder.toJson(),
        }));
        await Future.delayed(const Duration(milliseconds: 80));
        expect(provider.kitchenOrders.any((o) => o.id == 'kds_remote_99'), isTrue);

        // 2. Simulate concurrent 409 Conflict check-in rejection from PostgreSQL
        final room101 = provider.getRoomByNumber('101')!;
        final checkInSuccess = await provider.checkInGuest(
          roomId: room101.id,
          guest: Guest(name: 'Concurrent Guest', checkInDate: DateTime.now()),
        );
        expect(checkInSuccess, isFalse);
        expect(provider.lastSyncConflict, contains('already occupied'));
      }, directOverrides);
    });

    testWidgets('ServerSettingsDialog renders LAN connection status, URL field, and preset IPs', (tester) async {
      final hotelProvider = HotelProvider();
      final authProvider = AuthProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: hotelProvider),
            ChangeNotifierProvider.value(value: authProvider),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: ServerSettingsDialog(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('LAN Server Connection Settings'), findsOneWidget);
      expect(find.text('LAN Server IP / URL'), findsOneWidget);
      expect(find.text('localhost:3000'), findsOneWidget);
      expect(find.text('192.168.1.100:3000'), findsOneWidget);
      expect(find.text('Save & Reconnect'), findsOneWidget);
      expect(find.text('Sync & Pull Snapshot'), findsOneWidget);
    });
  });

  group('Advance Deposits & Unified Folio Checkout Tests', () {
    test('checkInGuest with initialDeposit and checkOutGuest settles only remaining balanceDue', () async {
      final provider = HotelProvider();
      addTearDown(provider.dispose);
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final emptyRoom = provider.allRooms.firstWhere((r) => r.isEmpty);
      final singleRate = emptyRoom.nightlyRate; // default room e.g. 85.0

      final checkedIn = await provider.checkInGuest(
        roomId: emptyRoom.id,
        guest: Guest(name: 'Tariq Hassan', checkInDate: DateTime.now()),
        initialDeposit: singleRate,
        paymentMethod: 'Cash USD',
      );
      expect(checkedIn, isTrue);

      var folio = provider.getActiveFolioForRoom(emptyRoom.roomNumber)!;
      expect(folio.paidAmount, closeTo(singleRate, 0.01));
      expect(folio.transactions.where((t) => t.category == TransactionCategory.payment).length, equals(1));

      // Add $124.00 charge -> if stay is $85, subtotal = $209, tax 5% + service 5% = $229.90
      await provider.addOrderItem(
        emptyRoom.id,
        OrderItem(
          id: 'ord_dep_1',
          title: 'VIP Banquet',
          category: OrderCategory.food,
          unitPrice: 124.0,
          quantity: 1,
          timestamp: DateTime.now(),
        ),
      );

      folio = provider.getActiveFolioForRoom(emptyRoom.roomNumber)!;
      final expectedGrandTotal = folio.grandTotal;
      final expectedRemaining = expectedGrandTotal - singleRate;
      expect(folio.balanceDue, closeTo(expectedRemaining, 0.01));

      await provider.checkOutGuest(emptyRoom.id, paymentMethod: 'POS / Visa / Mastercard');

      final settledFolio = provider.folios.firstWhere((f) => f.id == folio.id);
      expect(settledFolio.isSettled, isTrue);
      expect(settledFolio.paidAmount, closeTo(expectedGrandTotal, 0.01));
      final payments = settledFolio.transactions.where((t) => t.category == TransactionCategory.payment).toList();
      expect(payments.length, equals(2));
      expect(payments[0].amount, closeTo(singleRate, 0.01));
      expect(payments[1].amount, closeTo(expectedRemaining, 0.01));
    });

    test('reserveRoom deposit carries over to checkInGuest without double-counting', () async {
      final provider = HotelProvider();
      addTearDown(provider.dispose);
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      final emptyRoom = provider.allRooms.firstWhere((r) => r.isEmpty);
      await provider.reserveRoom(
        roomId: emptyRoom.id,
        guest: Guest(name: 'Muntazar', checkInDate: DateTime.now().add(const Duration(hours: 2)), depositAmount: 50.0),
        depositAmount: 50.0,
      );

      final reserved = provider.getRoomByNumber(emptyRoom.roomNumber)!;
      expect(reserved.status, equals(RoomStatus.reserved));
      expect(reserved.guest?.depositAmount, closeTo(50.0, 0.01));

      // Check in with guest carrying depositAmount: 50.0 plus $35 extra check-in deposit -> total $85 (NOT $135)
      await provider.checkInGuest(
        roomId: reserved.id,
        guest: reserved.guest!.copyWith(checkInDate: DateTime.now()),
        initialDeposit: 35.0,
        paymentMethod: 'Cash USD',
      );

      final folio = provider.getActiveFolioForRoom(reserved.roomNumber)!;
      expect(folio.paidAmount, closeTo(85.0, 0.01));
      final payments = folio.transactions.where((t) => t.category == TransactionCategory.payment).toList();
      expect(payments.length, equals(2));
      expect(payments[0].amount, closeTo(50.0, 0.01));
      expect(payments[1].amount, closeTo(35.0, 0.01));
    });

    testWidgets('CheckInDialog shows reservation deposit badge and 1-Night quick initial deposit button', (tester) async {
      final offlineSync = BackendSyncService()..setNetworkOnline(false);
      final provider = HotelProvider(syncService: offlineSync);
      addTearDown(provider.dispose);
      await tester.runAsync(() async {
        while (provider.isLoading) {
          await Future.delayed(const Duration(milliseconds: 10));
        }
        final emptyRoom = provider.allRooms.firstWhere((r) => r.isEmpty);
        await provider.reserveRoom(
          roomId: emptyRoom.id,
          guest: Guest(name: 'Layla Karim', checkInDate: DateTime.now(), depositAmount: 40.0),
          depositAmount: 40.0,
        );
      });

      final reservedRoom = provider.allRooms.firstWhere((r) => r.isReserved && (r.guest?.depositAmount ?? 0) == 40.0);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => showDialog(
                    context: ctx,
                    builder: (_) => CheckInDialog(room: reservedRoom),
                  ),
                  child: const Text('OpenCheckIn'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('OpenCheckIn'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Reservation Deposit Carried Over: \$40.00'), findsOneWidget);
      expect(find.text('Initial Check-In Deposit (\$)'), findsOneWidget);

      // Tap 1-Night quick-fill button
      await tester.tap(find.textContaining('1 Night'));
      await tester.pumpAndSettle();

      // Submit check-in
      await tester.ensureVisible(find.text('Check-In Guest'));
      await tester.tap(find.text('Check-In Guest'));
      await tester.pumpAndSettle();

      final checkedInFolio = provider.getActiveFolioForRoom(reservedRoom.roomNumber)!;
      expect(checkedInFolio.paidAmount, closeTo(40.0 + reservedRoom.nightlyRate, 0.01));
    });

    testWidgets('ReserveRoomDialog saves optional reservation depositAmount', (tester) async {
      final offlineSync = BackendSyncService()..setNetworkOnline(false);
      final provider = HotelProvider(syncService: offlineSync);
      addTearDown(provider.dispose);
      await tester.runAsync(() async {
        while (provider.isLoading) {
          await Future.delayed(const Duration(milliseconds: 10));
        }
      });

      final emptyRoom = provider.allRooms.firstWhere((r) => r.isEmpty);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => showDialog(
                    context: ctx,
                    builder: (_) => ReserveRoomDialog(room: emptyRoom),
                  ),
                  child: const Text('OpenReserve'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('OpenReserve'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'Sajjad Hadi');
      await tester.enterText(find.byType(TextFormField).at(2), '65');
      await tester.ensureVisible(find.text('Reserve Room'));
      await tester.tap(find.text('Reserve Room'));
      await tester.pumpAndSettle();

      final updated = provider.getRoomByNumber(emptyRoom.roomNumber)!;
      expect(updated.status, equals(RoomStatus.reserved));
      expect(updated.guest?.depositAmount, closeTo(65.0, 0.01));
    });

    test('BackendSyncService resolves wss:// for https cloud URLs and ws:// for local LAN URLs', () {
      expect(
        BackendSyncService.normalizeServerUrl('https://grand-oasis.onrender.com/'),
        equals('https://grand-oasis.onrender.com'),
      );
      expect(
        BackendSyncService.normalizeWsUrl('https://grand-oasis.onrender.com'),
        equals('wss://grand-oasis.onrender.com/ws'),
      );

      final cloudSync = BackendSyncService(
        initialServerUrl: 'https://grand-oasis.onrender.com',
      );
      addTearDown(cloudSync.dispose);
      expect(
        cloudSync.resolvedWebSocketUri.toString(),
        equals('wss://grand-oasis.onrender.com/ws'),
      );

      final lanSync = BackendSyncService(
        initialServerUrl: 'http://192.168.1.100:3000',
      );
      addTearDown(lanSync.dispose);
      expect(
        lanSync.resolvedWebSocketUri.toString(),
        equals('ws://192.168.1.100:3000/ws'),
      );
    });

    testWidgets('InvoiceDialog renders Folio subtotal, tax, service charge, paidAmount, and balanceDue', (tester) async {
      final offlineSync = BackendSyncService()..setNetworkOnline(false);
      final provider = HotelProvider(syncService: offlineSync);
      addTearDown(provider.dispose);
      late Room targetRoom;
      await tester.runAsync(() async {
        while (provider.isLoading) {
          await Future.delayed(const Duration(milliseconds: 10));
        }
        targetRoom = provider.allRooms.firstWhere((r) => r.isEmpty && (r.nightlyRate - 85.0).abs() < 0.01);
        await provider.checkInGuest(
          roomId: targetRoom.id,
          guest: Guest(name: 'Jafar Al-Nouri', checkInDate: DateTime.now()),
          initialDeposit: 85.0,
        );
        await provider.addOrderItem(
          targetRoom.id,
          OrderItem(
            id: 'ord_inv_1',
            title: 'Dinner Service',
            category: OrderCategory.food,
            unitPrice: 124.0,
            quantity: 1,
            timestamp: DateTime.now(),
          ),
        );
      });

      final updatedRoom = provider.getRoomByNumber(targetRoom.roomNumber)!;
      final activeFolio = provider.getActiveFolioForRoom(targetRoom.roomNumber)!;

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(body: InvoiceDialog(room: updatedRoom, isCheckoutAction: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Subtotal'), findsOneWidget);
      expect(find.text('\$${activeFolio.subtotal.toStringAsFixed(2)}'), findsOneWidget);
      expect(find.text('\$${activeFolio.taxAmount.toStringAsFixed(2)}'), findsAtLeastNWidgets(2));
      expect(find.text('Grand Total'), findsOneWidget);
      expect(find.text('\$${activeFolio.grandTotal.toStringAsFixed(2)}'), findsOneWidget);
      expect(find.text('Paid / Deposits'), findsOneWidget);
      expect(find.text('Remaining Balance Due'), findsOneWidget);
      expect(find.text('\$${activeFolio.balanceDue.toStringAsFixed(2)}'), findsOneWidget);
      expect(
        find.textContaining('Settle Balance & Check Out (\$${activeFolio.balanceDue.toStringAsFixed(2)})'),
        findsOneWidget,
      );
    });
  });

  group('Dynamic Floors, Bulk Rooms & Centralized Pricing Control Tests', () {
    test('Supports expanding floors dynamically up to 22+ floors and protects non-empty floor deletion', () async {
      final provider = HotelProvider(syncService: BackendSyncService()..setNetworkOnline(false));
      addTearDown(provider.dispose);
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      expect(provider.availableFloors, equals([1, 2, 3, 4]));

      await provider.expandFloorsTo(22);
      expect(provider.availableFloors.length, equals(22));
      expect(provider.availableFloors.last, equals(22));

      // Cannot delete Floor 1 because rooms exist on Floor 1
      expect(await provider.deleteFloor(1), isFalse);

      // Can delete empty Floor 22
      expect(await provider.deleteFloor(22), isTrue);
      expect(provider.availableFloors.contains(22), isFalse);
    });

    test('bulkCreateRooms validates duplicates and protects reserved rooms when skipDuplicates is enabled', () async {
      final provider = HotelProvider(syncService: BackendSyncService()..setNetworkOnline(false));
      addTearDown(provider.dispose);
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      // Create reserved room 2101 on Floor 21 first
      await provider.addRoom(
        roomNumber: '2101',
        floor: 21,
        bedCount: 1,
        type: RoomType.single,
        nightlyRate: 85.0,
      );
      final r2101 = provider.getRoomByNumber('2101')!;
      await provider.reserveRoom(
        roomId: r2101.id,
        guest: Guest(name: 'Reserved VIP', checkInDate: DateTime.now().add(const Duration(hours: 2))),
      );

      // Strict mode rejects duplicate range 2101..2105
      final strictRes = await provider.bulkCreateRooms(
        floor: 21,
        startNumber: 2101,
        endNumber: 2105,
        roomType: RoomType.single,
        bedCount: 1,
        skipDuplicates: false,
      );
      expect(strictRes.success, isFalse);

      // skipDuplicates: true skips reserved 2101 safely and creates 2102..2105
      final skipRes = await provider.bulkCreateRooms(
        floor: 21,
        startNumber: 2101,
        endNumber: 2105,
        roomType: RoomType.single,
        bedCount: 1,
        skipDuplicates: true,
      );
      expect(skipRes.success, isTrue);
      expect(skipRes.createdRooms.length, equals(4));
      expect(skipRes.skippedRoomNumbers, equals(['2101']));
      expect(skipRes.protectedRoomNumbers, equals(['2101']));
      expect(provider.getRoomByNumber('2101')!.isReserved, isTrue);
      expect(provider.getRoomByNumber('2105')!.floor, equals(21));
    });

    test('Centralized pricing updates future bookings by default, opts in for unbooked rooms, and preserves existing invoices', () async {
      final provider = HotelProvider(syncService: BackendSyncService()..setNetworkOnline(false));
      addTearDown(provider.dispose);
      while (provider.isLoading) {
        await Future.delayed(const Duration(milliseconds: 10));
      }

      // Capture an existing active single-room folio BEFORE price update (e.g., Room 108 on Floor 1)
      final existingFolio = provider.getActiveFolioForRoom('108')!;
      final originalSnapshotRate = existingFolio.nightlyRate;

      final preview = provider.previewRoomTypePriceUpdate(RoomType.single);
      expect(preview.unbookedCount, greaterThan(0));
      expect(preview.protectedOccupiedCount, greaterThan(0));

      // 1. Default update: applyToUnbookedRooms = false ($85 -> $60 for future/new bookings)
      final emptySingle = provider.allRooms.firstWhere((r) => r.isEmpty && r.type == RoomType.single);
      final originalCardRate = emptySingle.nightlyRate;

      final defaultUpdate = await provider.updateRoomTypePricing(
        roomType: RoomType.single,
        newRate: 60.0,
        applyToUnbookedRooms: false,
      );
      expect(defaultUpdate.success, isTrue);
      expect(defaultUpdate.updatedRoomCount, equals(0));
      // Unbooked room card unchanged unless opted in, historical folio unchanged
      expect(provider.getRoomByNumber(emptySingle.roomNumber)!.nightlyRate, equals(originalCardRate));
      expect(provider.getActiveFolioForRoom('108')!.nightlyRate, equals(originalSnapshotRate));

      // Future check-in uses new centralized tariff ($60)
      await provider.checkInGuest(
        roomId: emptySingle.id,
        guest: Guest(name: 'Future CheckIn', checkInDate: DateTime.now()),
      );
      expect(provider.getActiveFolioForRoom(emptySingle.roomNumber)!.nightlyRate, equals(60.0));

      // 2. Opt-in update: applyToUnbookedRooms = true ($60 -> $55) updates unbooked singles only
      final optInUpdate = await provider.updateRoomTypePricing(
        roomType: RoomType.single,
        newRate: 55.0,
        applyToUnbookedRooms: true,
      );
      expect(optInUpdate.success, isTrue);
      expect(optInUpdate.updatedRoomCount, greaterThan(0));
      expect(provider.getActiveFolioForRoom('108')!.nightlyRate, equals(originalSnapshotRate));
      expect(provider.getActiveFolioForRoom(emptySingle.roomNumber)!.nightlyRate, equals(60.0));

      // 3. Add-on service price update affects new service catalog entries only
      final shuttle = provider.serviceCatalog.firstWhere((s) => s.resolvedId == 'srv_airport_vip_transfer');
      await provider.upsertServiceCatalogItem(shuttle.copyWith(defaultPrice: 40.0));
      expect(
        provider.serviceCatalog.firstWhere((s) => s.resolvedId == 'srv_airport_vip_transfer').defaultPrice,
        equals(40.0),
      );
    });

    testWidgets('ManageFloorsDialog, BulkAddRoomsDialog, and PricingManagementScreen render and function cleanly', (tester) async {
      final provider = HotelProvider(syncService: BackendSyncService()..setNetworkOnline(false));
      final authProvider = AuthProvider(enableDemoMode: true);
      addTearDown(provider.dispose);
      addTearDown(authProvider.dispose);
      await tester.runAsync(() async {
        while (provider.isLoading) {
          await Future.delayed(const Duration(milliseconds: 10));
        }
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider),
            ChangeNotifierProvider.value(value: authProvider),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: PricingManagementScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Centralized Pricing'), findsOneWidget);
      expect(find.text('Room Type Rates'), findsOneWidget);
      expect(find.text('Add-On Services & Menu'), findsOneWidget);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider),
            ChangeNotifierProvider.value(value: authProvider),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(body: BulkAddRoomsDialog()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bulk Add Rooms'), findsAtLeastNWidgets(1));
      expect(find.textContaining('Generation Preview: 501 .. 520 (20)'), findsOneWidget);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider),
            ChangeNotifierProvider.value(value: authProvider),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(body: ManageFloorsDialog()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Manage Floors'), findsOneWidget);
      expect(find.text('Expand Hotel Floors'), findsOneWidget);
    });
  });
}

class _DirectHttpOverrides extends HttpOverrides {}
