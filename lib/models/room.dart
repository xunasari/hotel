import 'guest.dart';
import 'order_item.dart';

enum RoomStatus {
  empty,
  occupied,
  reserved,
  cleaning,
}

enum RoomType {
  single,
  doubleRoom,
  twin,
  suite,
  familySuite,
  executiveSuite,
}

class Room {
  final String id;
  final String roomNumber;
  final int floor;
  final int bedCount;
  final RoomType type;
  final RoomStatus status;
  final double nightlyRate;
  final Guest? guest;
  final List<OrderItem> orders;

  const Room({
    required this.id,
    required this.roomNumber,
    required this.floor,
    required this.bedCount,
    this.type = RoomType.single,
    this.status = RoomStatus.empty,
    this.nightlyRate = 100.0,
    this.guest,
    this.orders = const [],
  });

  bool get isOccupied => status == RoomStatus.occupied;
  bool get isEmpty => status == RoomStatus.empty;
  bool get isReserved => status == RoomStatus.reserved;
  bool get isCleaning => status == RoomStatus.cleaning;

  /// Calculate the number of nights stayed based on guest check-in date
  int get stayNights {
    if (guest == null || !isOccupied) return 0;
    final now = DateTime.now();
    final difference = now.difference(guest!.checkInDate).inHours;
    if (difference <= 0) return 1;
    final calculated = (difference / 24).ceil();
    return calculated < 1 ? 1 : calculated;
  }

  /// Base room charge (nights * nightlyRate)
  double get roomStayCost {
    if (!isOccupied) return 0.0;
    return stayNights * nightlyRate;
  }

  /// Total of all food items ordered
  double get foodTotal {
    return orders
        .where((o) => o.category == OrderCategory.food)
        .fold(0.0, (sum, o) => sum + o.totalPrice);
  }

  /// Total of all drink items ordered
  double get drinksTotal {
    return orders
        .where((o) => o.category == OrderCategory.drink)
        .fold(0.0, (sum, o) => sum + o.totalPrice);
  }

  /// Total of all services ordered
  double get servicesTotal {
    return orders
        .where((o) => o.category == OrderCategory.service || o.category == OrderCategory.other)
        .fold(0.0, (sum, o) => sum + o.totalPrice);
  }

  /// Total of all orders
  double get ordersTotal {
    return orders.fold(0.0, (sum, o) => sum + o.totalPrice);
  }

  /// Current running bill total (Room stay + consumed items/services)
  double get runningBillTotal {
    if (!isOccupied && orders.isEmpty) return 0.0;
    return roomStayCost + ordersTotal;
  }

  Room copyWith({
    String? id,
    String? roomNumber,
    int? floor,
    int? bedCount,
    RoomType? type,
    RoomStatus? status,
    double? nightlyRate,
    Guest? guest,
    bool clearGuest = false,
    List<OrderItem>? orders,
  }) {
    return Room(
      id: id ?? this.id,
      roomNumber: roomNumber ?? this.roomNumber,
      floor: floor ?? this.floor,
      bedCount: bedCount ?? this.bedCount,
      type: type ?? this.type,
      status: status ?? this.status,
      nightlyRate: nightlyRate ?? this.nightlyRate,
      guest: clearGuest ? null : (guest ?? this.guest),
      orders: orders ?? this.orders,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'roomNumber': roomNumber,
      'floor': floor,
      'bedCount': bedCount,
      'type': type.name,
      'status': status.name,
      'nightlyRate': nightlyRate,
      'guest': guest?.toJson(),
      'orders': orders.map((o) => o.toJson()).toList(),
    };
  }

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      id: json['id'] as String,
      roomNumber: json['roomNumber'] as String,
      floor: (json['floor'] as num?)?.toInt() ?? 1,
      bedCount: (json['bedCount'] as num?)?.toInt() ?? 1,
      type: RoomType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => RoomType.single,
      ),
      status: RoomStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => RoomStatus.empty,
      ),
      nightlyRate: (json['nightlyRate'] as num?)?.toDouble() ?? 100.0,
      guest: json['guest'] != null ? Guest.fromJson(json['guest'] as Map<String, dynamic>) : null,
      orders: json['orders'] != null
          ? (json['orders'] as List)
              .map((o) => OrderItem.fromJson(o as Map<String, dynamic>))
              .toList()
          : const [],
    );
  }
}
