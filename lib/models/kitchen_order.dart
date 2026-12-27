import 'order_item.dart';

enum KitchenOrderStatus {
  pending,
  preparing,
  ready,
  delivered,
  cancelled,
}

class KitchenOrder {
  final String id;
  final String roomNumber;
  final String itemName;
  final String? itemNameAr;
  final OrderCategory category;
  final double unitPrice;
  final int quantity;
  final KitchenOrderStatus status;
  final DateTime timestamp;
  final String? notes;

  const KitchenOrder({
    required this.id,
    required this.roomNumber,
    required this.itemName,
    this.itemNameAr,
    required this.category,
    required this.unitPrice,
    required this.quantity,
    this.status = KitchenOrderStatus.pending,
    required this.timestamp,
    this.notes,
  });

  double get totalPrice => unitPrice * quantity;

  String localizedName(String langCode) {
    if (langCode == 'ar' && itemNameAr != null && itemNameAr!.trim().isNotEmpty) {
      return itemNameAr!;
    }
    return itemName;
  }

  KitchenOrder copyWith({
    String? id,
    String? roomNumber,
    String? itemName,
    String? itemNameAr,
    OrderCategory? category,
    double? unitPrice,
    int? quantity,
    KitchenOrderStatus? status,
    DateTime? timestamp,
    String? notes,
  }) {
    return KitchenOrder(
      id: id ?? this.id,
      roomNumber: roomNumber ?? this.roomNumber,
      itemName: itemName ?? this.itemName,
      itemNameAr: itemNameAr ?? this.itemNameAr,
      category: category ?? this.category,
      unitPrice: unitPrice ?? this.unitPrice,
      quantity: quantity ?? this.quantity,
      status: status ?? this.status,
      timestamp: timestamp ?? this.timestamp,
      notes: notes ?? this.notes,
    );
  }

  OrderItem toOrderItem() {
    return OrderItem(
      id: id,
      title: itemName,
      titleAr: itemNameAr,
      category: category,
      unitPrice: unitPrice,
      quantity: quantity,
      timestamp: timestamp,
      notes: notes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'roomNumber': roomNumber,
      'itemName': itemName,
      'itemNameAr': itemNameAr,
      'category': category.name,
      'unitPrice': unitPrice,
      'quantity': quantity,
      'status': status.name,
      'timestamp': timestamp.toIso8601String(),
      'notes': notes,
    };
  }

  factory KitchenOrder.fromJson(Map<String, dynamic> json) {
    return KitchenOrder(
      id: json['id'] as String,
      roomNumber: json['roomNumber'] as String,
      itemName: json['itemName'] as String,
      itemNameAr: json['itemNameAr'] as String?,
      category: OrderCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => OrderCategory.food,
      ),
      unitPrice: (json['unitPrice'] as num).toDouble(),
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      status: KitchenOrderStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => KitchenOrderStatus.pending,
      ),
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
      notes: json['notes'] as String?,
    );
  }
}
