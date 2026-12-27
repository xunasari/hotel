import '../models/accounting_audit.dart';
import '../models/expense_item.dart';
import '../models/folio.dart';
import '../models/global_campaign.dart';
import '../models/guest.dart';
import '../models/kitchen_order.dart';
import '../models/order_item.dart';
import '../models/room.dart';
import '../models/transportation_trip.dart';

class SeedData {
  static List<Room> generate80Rooms() {
    final List<Room> rooms = [];

    // Floor 1: Rooms 101 - 120 (20 rooms: standard singles & doubles)
    for (int i = 1; i <= 20; i++) {
      final roomNum = 100 + i;
      final isEven = i % 2 == 0;
      final bedCount = isEven ? 2 : 1;
      final type = isEven ? RoomType.doubleRoom : RoomType.single;
      final rate = isEven ? 110.0 : 85.0;

      // Seed some occupied rooms with real orders
      if (roomNum == 104) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 1,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.occupied,
          nightlyRate: rate,
          guest: Guest(
            name: 'Alexander Wright',
            phone: '+1 555-0192',
            idNumber: 'P-984210',
            checkInDate: DateTime.now().subtract(const Duration(days: 2, hours: 3)),
            adultCount: 2,
            notes: 'High floor preferred next stay',
          ),
          orders: [
            OrderItem(
              id: 'ord_104_1',
              title: 'Club Sandwich & Fries',
              titleAr: 'كلوب ساندوتش وبطاطس',
              category: OrderCategory.food,
              unitPrice: 14.0,
              quantity: 2,
              timestamp: DateTime.now().subtract(const Duration(hours: 18)),
            ),
            OrderItem(
              id: 'ord_104_2',
              title: 'Freshly Squeezed Orange Juice',
              titleAr: 'عصير برتقال طبيعي طازج',
              category: OrderCategory.drink,
              unitPrice: 6.5,
              quantity: 2,
              timestamp: DateTime.now().subtract(const Duration(hours: 18)),
            ),
          ],
        ));
      } else if (roomNum == 106) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 1,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.reserved,
          nightlyRate: rate,
          guest: Guest(
            name: 'Omar Farooq',
            phone: '+966 50 777 1234',
            checkInDate: DateTime.now().add(const Duration(hours: 4)),
            notes: 'Arriving tonight at 6 PM - reserved by phone',
          ),
        ));
      } else if (roomNum == 108) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 1,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.occupied,
          nightlyRate: rate,
          guest: Guest(
            name: 'Layla Al-Mansour',
            phone: '+971 50 123 4567',
            idNumber: 'EID-784-1992',
            checkInDate: DateTime.now().subtract(const Duration(days: 1, hours: 6)),
            adultCount: 1,
            notes: 'Needs extra feather pillows',
          ),
          orders: [
            OrderItem(
              id: 'ord_108_1',
              title: 'Arabic Mezze Platter',
              titleAr: 'مقبلات عربية مشكلة',
              category: OrderCategory.food,
              unitPrice: 20.0,
              quantity: 1,
              timestamp: DateTime.now().subtract(const Duration(hours: 8)),
            ),
            OrderItem(
              id: 'ord_108_2',
              title: 'Traditional Arabic Coffee',
              titleAr: 'قهوة عربية أصيلة مع تمر',
              category: OrderCategory.drink,
              unitPrice: 6.0,
              quantity: 1,
              timestamp: DateTime.now().subtract(const Duration(hours: 8)),
            ),
            OrderItem(
              id: 'ord_108_3',
              title: 'Express Laundry & Pressing',
              titleAr: 'غسيل وكوي سريع ومستعجل',
              category: OrderCategory.service,
              unitPrice: 28.0,
              quantity: 1,
              timestamp: DateTime.now().subtract(const Duration(hours: 4)),
            ),
          ],
        ));
      } else if (roomNum == 115) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 1,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.cleaning,
          nightlyRate: rate,
        ));
      } else {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 1,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.empty,
          nightlyRate: rate,
        ));
      }
    }

    // Floor 2: Rooms 201 - 220 (20 rooms: Deluxe singles & doubles)
    for (int i = 1; i <= 20; i++) {
      final roomNum = 200 + i;
      final isEven = i % 2 == 0;
      final bedCount = isEven ? 2 : 1;
      final type = isEven ? RoomType.doubleRoom : RoomType.single;
      final rate = isEven ? 145.0 : 120.0;

      if (roomNum == 203) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 2,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.occupied,
          nightlyRate: rate,
          guest: Guest(
            name: 'Sophie Dupont',
            phone: '+33 6 12 34 56 78',
            idNumber: 'FR-88390',
            checkInDate: DateTime.now().subtract(const Duration(days: 3, hours: 1)),
            adultCount: 1,
          ),
          orders: [
            OrderItem(
              id: 'ord_203_1',
              title: 'Continental Breakfast',
              titleAr: 'إفطار كونتيننتال فاخر',
              category: OrderCategory.food,
              unitPrice: 18.0,
              quantity: 3,
              timestamp: DateTime.now().subtract(const Duration(hours: 5)),
            ),
            OrderItem(
              id: 'ord_203_2',
              title: 'Espresso Double',
              titleAr: 'إسبريسو دبل',
              category: OrderCategory.drink,
              unitPrice: 5.0,
              quantity: 4,
              timestamp: DateTime.now().subtract(const Duration(hours: 5)),
            ),
          ],
        ));
      } else if (roomNum == 210) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 2,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.occupied,
          nightlyRate: rate,
          guest: Guest(
            name: 'Tariq Al-Hashimi',
            phone: '+966 54 888 9911',
            idNumber: 'SA-102938',
            checkInDate: DateTime.now().subtract(const Duration(hours: 14)),
            adultCount: 2,
          ),
          orders: [
            OrderItem(
              id: 'ord_210_1',
              title: 'Gourmet Beef Burger',
              titleAr: 'برجر لحم فاخر',
              category: OrderCategory.food,
              unitPrice: 17.0,
              quantity: 2,
              timestamp: DateTime.now().subtract(const Duration(hours: 3)),
            ),
            OrderItem(
              id: 'ord_210_2',
              title: 'Fresh Mint Lemonade',
              titleAr: 'ليموناضة بالنعناع المنعش',
              category: OrderCategory.drink,
              unitPrice: 6.0,
              quantity: 2,
              timestamp: DateTime.now().subtract(const Duration(hours: 3)),
            ),
          ],
        ));
      } else if (roomNum == 218) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 2,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.cleaning,
          nightlyRate: rate,
        ));
      } else {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 2,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.empty,
          nightlyRate: rate,
        ));
      }
    }

    // Floor 3: Rooms 301 - 320 (20 rooms: Twin & Junior Executive Suites)
    for (int i = 1; i <= 20; i++) {
      final roomNum = 300 + i;
      final isEven = i % 2 == 0;
      final bedCount = isEven ? 2 : 2;
      final type = isEven ? RoomType.suite : RoomType.twin;
      final rate = isEven ? 210.0 : 160.0;

      if (roomNum == 305) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 3,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.occupied,
          nightlyRate: rate,
          guest: Guest(
            name: 'Michael & Sarah Brown',
            phone: '+44 7911 123456',
            idNumber: 'GB-449102',
            checkInDate: DateTime.now().subtract(const Duration(days: 2, hours: 8)),
            adultCount: 2,
          ),
          orders: [
            OrderItem(
              id: 'ord_305_1',
              title: 'Pizza Margherita',
              titleAr: 'بيتزا مارغريتا إيطالية',
              category: OrderCategory.food,
              unitPrice: 16.0,
              quantity: 1,
              timestamp: DateTime.now().subtract(const Duration(hours: 12)),
            ),
            OrderItem(
              id: 'ord_305_2',
              title: 'Grilled Beef Steak',
              titleAr: 'ستيك لحم بقري مشوي',
              category: OrderCategory.food,
              unitPrice: 32.0,
              quantity: 1,
              timestamp: DateTime.now().subtract(const Duration(hours: 12)),
            ),
            OrderItem(
              id: 'ord_305_3',
              title: 'Mineral Water (750ml)',
              titleAr: 'مياه معدنية طبيعية (750 مل)',
              category: OrderCategory.drink,
              unitPrice: 3.0,
              quantity: 2,
              timestamp: DateTime.now().subtract(const Duration(hours: 12)),
            ),
          ],
        ));
      } else if (roomNum == 308) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 3,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.reserved,
          nightlyRate: rate,
          guest: Guest(
            name: 'Helena Lindqvist',
            phone: '+46 70 123 4567',
            checkInDate: DateTime.now().add(const Duration(hours: 6)),
            notes: 'Late arrival tonight - airport transfer requested',
          ),
        ));
      } else if (roomNum == 312) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 3,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.occupied,
          nightlyRate: rate,
          guest: Guest(
            name: 'Hassan Mahmoud',
            phone: '+965 99 876 543',
            idNumber: 'KW-991283',
            checkInDate: DateTime.now().subtract(const Duration(days: 1)),
            adultCount: 2,
          ),
          orders: [
            OrderItem(
              id: 'ord_312_1',
              title: 'Airport VIP Transfer',
              titleAr: 'توصيل كبار الشخصيات للمطار',
              category: OrderCategory.service,
              unitPrice: 50.0,
              quantity: 1,
              timestamp: DateTime.now().subtract(const Duration(hours: 10)),
            ),
          ],
        ));
      } else {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 3,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.empty,
          nightlyRate: rate,
        ));
      }
    }

    // Floor 4: Rooms 401 - 420 (20 rooms: Family & Royal Suites)
    for (int i = 1; i <= 20; i++) {
      final roomNum = 400 + i;
      final isRoyal = i >= 15;
      final bedCount = isRoyal ? 3 : (i % 2 == 0 ? 3 : 2);
      final type = isRoyal ? RoomType.executiveSuite : RoomType.familySuite;
      final rate = isRoyal ? 380.0 : 260.0;

      if (roomNum == 402) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 4,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.occupied,
          nightlyRate: rate,
          guest: Guest(
            name: 'Dr. Emily Watson & Family',
            phone: '+1 415-555-2671',
            idNumber: 'US-778899',
            checkInDate: DateTime.now().subtract(const Duration(days: 4, hours: 2)),
            adultCount: 4,
            notes: 'Requires daily linen change and late checkout',
          ),
          orders: [
            OrderItem(
              id: 'ord_402_1',
              title: 'Extra Rollaway Bed',
              titleAr: 'سرير إضافي ومفارش فاخرة',
              category: OrderCategory.service,
              unitPrice: 35.0,
              quantity: 1,
              timestamp: DateTime.now().subtract(const Duration(days: 3)),
            ),
            OrderItem(
              id: 'ord_402_2',
              title: 'Continental Breakfast',
              titleAr: 'إفطار كونتيننتال فاخر',
              category: OrderCategory.food,
              unitPrice: 18.0,
              quantity: 4,
              timestamp: DateTime.now().subtract(const Duration(hours: 4)),
            ),
            OrderItem(
              id: 'ord_402_3',
              title: 'Seasonal Fresh Fruit Bowl',
              titleAr: 'طبق فواكه طازجة مشكلة',
              category: OrderCategory.food,
              unitPrice: 12.0,
              quantity: 2,
              timestamp: DateTime.now().subtract(const Duration(hours: 4)),
            ),
          ],
        ));
      } else if (roomNum == 419) {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 4,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.occupied,
          nightlyRate: rate,
          guest: Guest(
            name: 'Sheikh Fahad Al-Sabah',
            phone: '+965 55 112 233',
            idNumber: 'KW-P-00129',
            checkInDate: DateTime.now().subtract(const Duration(days: 1, hours: 10)),
            adultCount: 2,
            notes: 'VIP guest - direct manager service',
          ),
          orders: [
            OrderItem(
              id: 'ord_419_1',
              title: 'Moroccan Mint Tea Pot',
              titleAr: 'إبريق شاي مغربي بالنعناع',
              category: OrderCategory.drink,
              unitPrice: 7.0,
              quantity: 2,
              timestamp: DateTime.now().subtract(const Duration(hours: 7)),
            ),
            OrderItem(
              id: 'ord_419_2',
              title: 'Arabic Mezze Platter',
              titleAr: 'مقبلات عربية مشكلة',
              category: OrderCategory.food,
              unitPrice: 20.0,
              quantity: 2,
              timestamp: DateTime.now().subtract(const Duration(hours: 7)),
            ),
            OrderItem(
              id: 'ord_419_3',
              title: 'Airport VIP Transfer',
              titleAr: 'توصيل كبار الشخصيات للمطار',
              category: OrderCategory.service,
              unitPrice: 50.0,
              quantity: 1,
              timestamp: DateTime.now().subtract(const Duration(hours: 2)),
            ),
          ],
        ));
      } else {
        rooms.add(Room(
          id: 'room_$roomNum',
          roomNumber: '$roomNum',
          floor: 4,
          bedCount: bedCount,
          type: type,
          status: RoomStatus.empty,
          nightlyRate: rate,
        ));
      }
    }

    return rooms;
  }

  static List<TransportationTrip> generateSeedTrips() {
    return [
      TransportationTrip(
        id: 'trip_01',
        roomNumber: '419',
        guestName: 'Sheikh Fahad Al-Sabah',
        driverName: 'Haider Al-Karbalai',
        vehiclePlate: 'KRB-9901',
        route: 'Najaf Int. Airport to Grand Oasis Hotel',
        routeAr: 'من مطار النجف الدولي إلى فندق جراند أويسس',
        cost: 65.0,
        paidByRoom: true,
        timestamp: DateTime.now().subtract(const Duration(hours: 6)),
        notes: 'VIP GMC Suburban - Shrine route',
      ),
      TransportationTrip(
        id: 'trip_02',
        roomNumber: '104',
        guestName: 'Alexander Wright',
        driverName: 'Murtadha Jassem',
        vehiclePlate: 'KRB-4412',
        route: 'Holy Shrine VIP Shuttle (Round Trip)',
        routeAr: 'توصيل العتبات المقدسة (ذهاب وإياب)',
        cost: 18.0,
        paidByRoom: true,
        timestamp: DateTime.now().subtract(const Duration(hours: 3)),
        notes: 'Waiting time 1 hour at Bab Baghdad',
      ),
      TransportationTrip(
        id: 'trip_03',
        roomNumber: '402',
        guestName: 'Dr. Emily Watson & Family',
        driverName: 'Karrar Hussein',
        vehiclePlate: 'KRB-7720',
        route: 'Baghdad Int. Airport VIP Van',
        routeAr: 'توصيل مطار بغداد الدولي فان عائلي',
        cost: 120.0,
        paidByRoom: true,
        timestamp: DateTime.now().subtract(const Duration(days: 1, hours: 2)),
        notes: 'Family luggage 8 suitcases',
      ),
    ];
  }

  static List<KitchenOrder> generateSeedKitchenOrders() {
    return [
      KitchenOrder(
        id: 'kds_01',
        roomNumber: '104',
        itemName: 'Iraqi Masgouf Fish Special',
        itemNameAr: 'سمك مسكوف عراقي فاخر',
        category: OrderCategory.food,
        unitPrice: 28.0,
        quantity: 1,
        status: KitchenOrderStatus.preparing,
        timestamp: DateTime.now().subtract(const Duration(minutes: 18)),
        notes: 'With tanoor bread, amba, and pickles',
      ),
      KitchenOrder(
        id: 'kds_02',
        roomNumber: '210',
        itemName: 'Traditional Gheimeh Najafi',
        itemNameAr: 'قيمة نجفية أصلية مع تمن عنبر',
        category: OrderCategory.food,
        unitPrice: 18.0,
        quantity: 2,
        status: KitchenOrderStatus.ready,
        timestamp: DateTime.now().subtract(const Duration(minutes: 25)),
        notes: 'Deliver hot with fresh mint',
      ),
      KitchenOrder(
        id: 'kds_03',
        roomNumber: '305',
        itemName: 'Arabic Breakfast & Honey Cream',
        itemNameAr: 'إفطار عربي وقيمر سدة مع عسل',
        category: OrderCategory.food,
        unitPrice: 16.0,
        quantity: 1,
        status: KitchenOrderStatus.delivered,
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      KitchenOrder(
        id: 'kds_04',
        roomNumber: '419',
        itemName: 'Cardamom Iraqi Tea Pot & Dates',
        itemNameAr: 'قوري چاي عراقي مهيل مع كليجة وتمر',
        category: OrderCategory.drink,
        unitPrice: 8.0,
        quantity: 2,
        status: KitchenOrderStatus.pending,
        timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
        notes: 'Extra cardamom in pot',
      ),
    ];
  }

  static List<AccountingAudit> generateSeedAudits() {
    final now = DateTime.now();
    return [
      AccountingAudit(
        id: 'audit_today_m',
        shiftId: 'SH-${now.year}-${now.month}-${now.day}-M',
        shiftType: ShiftType.morning,
        cashierId: 'CASHIER-01',
        cashierName: 'Ahmad Al-Khafaji',
        openingCash: 500.0,
        roomRevenue: 4850.0,
        restaurantRevenue: 1420.0,
        transportRevenue: 650.0,
        laundryRevenue: 280.0,
        expenses: 350.0,
        cashCollected: 4600.0,
        cardCollected: 2250.0,
        actualCashCount: 4750.0, // Expected: 500 + 4600 - 350 = 4750 (Zero discrepancy)
        isNightAudit: false,
        status: AuditStatus.closed,
        timestamp: now.subtract(const Duration(hours: 2)),
        notes: 'Arbaeen peak morning shift - heavy check-ins and airport shuttles. Drawer balanced.',
      ),
      AccountingAudit(
        id: 'audit_yesterday_e',
        shiftId: 'SH-2026-11-05-E',
        shiftType: ShiftType.evening,
        cashierId: 'CASHIER-02',
        cashierName: 'Mustafa Al-Bayati',
        openingCash: 600.0,
        roomRevenue: 6200.0,
        restaurantRevenue: 2150.0,
        transportRevenue: 890.0,
        laundryRevenue: 340.0,
        expenses: 520.0,
        cashCollected: 5850.0,
        cardCollected: 3210.0,
        actualCashCount: 5930.0, // Expected: 600 + 5850 - 520 = 5930 (Zero discrepancy)
        isNightAudit: false,
        status: AuditStatus.closed,
        timestamp: now.subtract(const Duration(days: 1, hours: 8)),
        notes: 'Full restaurant capacity, dinner banquet for pilgrimage delegation. Balanced.',
      ),
      AccountingAudit(
        id: 'audit_yesterday_night_master',
        shiftId: 'NA-2026-11-05',
        shiftType: ShiftType.night,
        cashierId: 'AUDITOR-NIGHT',
        cashierName: 'Zaid Al-Husseini (Night Auditor)',
        openingCash: 400.0,
        roomRevenue: 8300.0,
        restaurantRevenue: 2630.0,
        transportRevenue: 1210.0,
        laundryRevenue: 450.0,
        expenses: 660.0,
        cashCollected: 7700.0,
        cardCollected: 4230.0,
        actualCashCount: 7440.0, // Expected: 400 + 7700 - 660 = 7440 (Balanced)
        isNightAudit: true,
        status: AuditStatus.reconciled,
        timestamp: now.subtract(const Duration(days: 1, hours: 14)),
        notes: 'Night Audit master run: all 80 room nights posted, guest ledger reconciled, no billing variances.',
      ),
    ];
  }

  static List<Folio> generateSeedFolios() {
    final now = DateTime.now();
    return [
      Folio(
        id: 'fol_104',
        roomNumber: '104',
        guestId: 'P-984210',
        guestName: 'Alexander Wright',
        guestPhone: '+1 555-0192',
        checkInDate: now.subtract(const Duration(days: 2, hours: 3)),
        expectedCheckOutDate: now.add(const Duration(days: 1)),
        nightlyRate: 110.0,
        season: DynamicSeason.arbaeenPeak, // 1.5x dynamic rate = $165.00/night
        discountAmount: 20.0, // Pilgrimage loyalty discount
        taxRate: 0.05,
        serviceChargeRate: 0.05,
        paidAmount: 200.0, // Advance deposit
        isSettled: false,
        paymentMethod: 'Credit Card / Visa',
        invoiceNumber: 'INV-2026-104-001',
        createdAt: now.subtract(const Duration(days: 2, hours: 3)),
        transactions: [
          FolioTransaction(
            id: 'tx_104_1',
            folioId: 'fol_104',
            title: 'Club Sandwich & Fries',
            titleAr: 'كلوب ساندوتش وبطاطس',
            category: TransactionCategory.foodBeverage,
            amount: 28.0,
            timestamp: now.subtract(const Duration(hours: 18)),
          ),
          FolioTransaction(
            id: 'tx_104_2',
            folioId: 'fol_104',
            title: 'Freshly Squeezed Orange Juice',
            titleAr: 'عصير برتقال طبيعي طازج',
            category: TransactionCategory.foodBeverage,
            amount: 13.0,
            timestamp: now.subtract(const Duration(hours: 18)),
          ),
          FolioTransaction(
            id: 'tx_104_3',
            folioId: 'fol_104',
            title: 'Najaf Int. Airport VIP Shuttle',
            titleAr: 'نقل مطار النجف الأشرف الدولي',
            category: TransactionCategory.transportation,
            amount: 45.0,
            timestamp: now.subtract(const Duration(hours: 24)),
          ),
        ],
      ),
      Folio(
        id: 'fol_108',
        roomNumber: '108',
        guestId: 'EID-784-1992',
        guestName: 'Layla Al-Mansour',
        guestPhone: '+971 50 123 4567',
        checkInDate: now.subtract(const Duration(days: 1, hours: 6)),
        expectedCheckOutDate: now.add(const Duration(days: 2)),
        nightlyRate: 110.0,
        season: DynamicSeason.standard,
        discountAmount: 0.0,
        taxRate: 0.05,
        serviceChargeRate: 0.05,
        paidAmount: 110.0, // First night deposit
        isSettled: false,
        paymentMethod: 'Cash USD',
        invoiceNumber: 'INV-2026-108-002',
        createdAt: now.subtract(const Duration(days: 1, hours: 6)),
        transactions: [
          FolioTransaction(
            id: 'tx_108_1',
            folioId: 'fol_108',
            title: 'Arabic Mezze Platter',
            titleAr: 'مقبلات عربية مشكلة',
            category: TransactionCategory.foodBeverage,
            amount: 20.0,
            timestamp: now.subtract(const Duration(hours: 8)),
          ),
          FolioTransaction(
            id: 'tx_108_2',
            folioId: 'fol_108',
            title: 'Traditional Arabic Coffee',
            titleAr: 'قهوة عربية أصيلة مع تمر',
            category: TransactionCategory.foodBeverage,
            amount: 6.0,
            timestamp: now.subtract(const Duration(hours: 8)),
          ),
          FolioTransaction(
            id: 'tx_108_3',
            folioId: 'fol_108',
            title: 'Pilgrim Abaya Laundry & Pressing',
            titleAr: 'غسيل وكوي عباءة إسلامية',
            category: TransactionCategory.laundry,
            amount: 15.0,
            timestamp: now.subtract(const Duration(hours: 4)),
          ),
        ],
      ),
      Folio(
        id: 'fol_305_settled',
        roomNumber: '305',
        guestId: 'IQ-449102',
        guestName: 'Sayyid Ali Al-Hilli',
        guestPhone: '+964 781 999 8877',
        checkInDate: now.subtract(const Duration(days: 3)),
        expectedCheckOutDate: now.subtract(const Duration(hours: 4)),
        actualCheckOutDate: now.subtract(const Duration(hours: 4)),
        nightlyRate: 180.0, // Executive Suite
        season: DynamicSeason.arbaeenPeak,
        discountAmount: 50.0,
        taxRate: 0.05,
        serviceChargeRate: 0.05,
        paidAmount: 890.0, // Paid in full
        isSettled: true,
        paymentMethod: 'POS Card / Mastercard',
        invoiceNumber: 'INV-2026-305-PAID',
        createdAt: now.subtract(const Duration(days: 3)),
        settledAt: now.subtract(const Duration(hours: 4)),
        transactions: [
          FolioTransaction(
            id: 'tx_305_1',
            folioId: 'fol_305_settled',
            title: 'Masgouf Fish Dinner for 4',
            titleAr: 'عشاء سمك مسكوف عراقي لأربعة أشخاص',
            category: TransactionCategory.foodBeverage,
            amount: 65.0,
            timestamp: now.subtract(const Duration(days: 2)),
          ),
          FolioTransaction(
            id: 'tx_305_2',
            folioId: 'fol_305_settled',
            title: 'Shrine Shuttles (4 trips)',
            titleAr: 'نقل العتبات المقدسة (4 رحلات)',
            category: TransactionCategory.transportation,
            amount: 40.0,
            timestamp: now.subtract(const Duration(days: 1)),
          ),
        ],
      ),
    ];
  }

  static List<ExpenseItem> generateSeedExpenses() {
    final now = DateTime.now();
    return [
      ExpenseItem(
        id: 'exp_01',
        amount: 350.0,
        category: ExpenseCategory.foodInventory,
        paymentMethod: ExpensePaymentMethod.cash,
        recordedBy: 'Ahmad Al-Khafaji (Cashier)',
        title: 'Fresh Lamb & Amber Rice for Restaurant',
        titleAr: 'لحم ضأن طازج وتمن عنبر لمطبخ الفندق',
        description: 'Morning procurement from Karbala central market for Arbaeen lunch buffet',
        timestamp: now.subtract(const Duration(hours: 3)),
        shiftId: 'SH-${now.year}-${now.month}-${now.day}-M',
        receiptNumber: 'RCP-KRB-8812',
      ),
      ExpenseItem(
        id: 'exp_02',
        amount: 220.0,
        category: ExpenseCategory.utilitiesMaintenance,
        paymentMethod: ExpensePaymentMethod.cash,
        recordedBy: 'Ahmad Al-Khafaji (Cashier)',
        title: 'Diesel Fuel for Backup Power Generators',
        titleAr: 'وقود ديزل (كاز) لمولدات الكهرباء الاحتياطية',
        description: 'Emergency generator refueling during peak pilgrimage power load',
        timestamp: now.subtract(const Duration(hours: 4)),
        shiftId: 'SH-${now.year}-${now.month}-${now.day}-M',
        receiptNumber: 'RCP-DSL-4401',
      ),
      ExpenseItem(
        id: 'exp_03',
        amount: 140.0,
        category: ExpenseCategory.transportationFuel,
        paymentMethod: ExpensePaymentMethod.companyCard,
        recordedBy: 'Mustafa Al-Bayati (Shift Lead)',
        title: 'VIP Airport Van Oil Change & Tire Inspection',
        titleAr: 'تبديل زيت وفحص إطارات حافلات نقل المطار VIP',
        description: 'Routine safety inspection for Najaf airport shuttle fleet',
        timestamp: now.subtract(const Duration(days: 1, hours: 5)),
        shiftId: 'SH-2026-11-05-E',
        receiptNumber: 'CARD-AUT-9910',
      ),
      ExpenseItem(
        id: 'exp_04',
        amount: 180.0,
        category: ExpenseCategory.pettyCashMisc,
        paymentMethod: ExpensePaymentMethod.cash,
        recordedBy: 'Zaid Al-Husseini (Night Auditor)',
        title: 'Housekeeping Amenity Packs & Cardamom Tea',
        titleAr: 'مستلزمات نظافة وضيافة شاي هيل للنزلاء',
        description: 'Petty cash purchase for reception welcome refreshments',
        timestamp: now.subtract(const Duration(days: 1, hours: 10)),
        shiftId: 'SH-2026-11-05-N',
        receiptNumber: 'PETTY-0082',
      ),
      ExpenseItem(
        id: 'exp_05',
        amount: 520.0,
        category: ExpenseCategory.staffSalaries,
        paymentMethod: ExpensePaymentMethod.bankTransfer,
        recordedBy: 'Hotel General Manager',
        title: 'Extra Housekeeping & Porter Shift Wages',
        titleAr: 'مكافآت وأجور إضافية لكادر الخدمة وحمل الأمتعة',
        description: 'Overtime shift compensation during intense pilgrimage turnover',
        timestamp: now.subtract(const Duration(days: 1, hours: 12)),
        receiptNumber: 'BANK-SAL-1029',
      ),
    ];
  }

  static List<GlobalCampaign> generateSeedCampaigns() {
    final now = DateTime.now();
    return [
      GlobalCampaign.create(
        id: 'camp_pilgrimage_promo',
        title: 'Pilgrimage Welcome 10% Room Discount',
        titleAr: 'تخفيض موسم الزيارة والضيافة 10% على الغرف',
        type: CampaignType.discount,
        percentage: 10.0,
        scope: CampaignScope.roomsOnly,
        startDate: now.subtract(const Duration(days: 3)),
        endDate: now.add(const Duration(days: 30)),
        isActive: true,
        createdBy: 'Hotel General Manager',
        description: 'Special 10% accommodation discount for holy shrine pilgrims.',
        descriptionAr: 'تخفيض ترويجي 10% على إقامة الغرف لضيوف وزوار العتبات المقدسة.',
      ),
      GlobalCampaign.create(
        id: 'camp_restaurant_promo',
        title: 'KDS Dining & Restaurant 15% Discount',
        titleAr: 'خصم مطعم الفندق و KDS بنسبة 15%',
        type: CampaignType.discount,
        percentage: 15.0,
        scope: CampaignScope.restaurantOnly,
        startDate: now.subtract(const Duration(days: 1)),
        endDate: now.add(const Duration(days: 14)),
        isActive: false,
        createdBy: 'Hotel General Manager',
        description: '15% discount on all food & beverage orders from KDS kitchen.',
        descriptionAr: 'خصم 15% على جميع طلبات الأطعمة والمشروبات من مطبخ الفندق.',
      ),
      GlobalCampaign.create(
        id: 'camp_weekend_surge',
        title: 'Weekend Pilgrimage Surcharge 10%',
        titleAr: 'رسوم ذروة عطلة نهاية الأسبوع 10%',
        type: CampaignType.surcharge,
        percentage: 10.0,
        scope: CampaignScope.entireHotel,
        startDate: now.add(const Duration(days: 2)),
        endDate: now.add(const Duration(days: 5)),
        isActive: false,
        createdBy: 'Hotel General Manager',
        description: 'Peak surge adjustment covering accommodation, dining, and transportation.',
        descriptionAr: 'زيادة ذروة موسمية تغطي الإقامة والمطعم وخدمات النقل.',
      ),
    ];
  }
}
