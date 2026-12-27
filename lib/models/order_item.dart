enum OrderCategory { food, drink, service, other }

class OrderItem {
  final String id;
  final String title;
  final String? titleAr;
  final OrderCategory category;
  final double unitPrice;
  final int quantity;
  final DateTime timestamp;
  final String? notes;

  const OrderItem({
    required this.id,
    required this.title,
    this.titleAr,
    required this.category,
    required this.unitPrice,
    required this.quantity,
    required this.timestamp,
    this.notes,
  });

  double get totalPrice => unitPrice * quantity;

  String localizedTitle(String langCode) {
    if (langCode == 'ar' && titleAr != null && titleAr!.trim().isNotEmpty) {
      return titleAr!;
    }
    return title;
  }

  OrderItem copyWith({
    String? id,
    String? title,
    String? titleAr,
    OrderCategory? category,
    double? unitPrice,
    int? quantity,
    DateTime? timestamp,
    String? notes,
  }) {
    return OrderItem(
      id: id ?? this.id,
      title: title ?? this.title,
      titleAr: titleAr ?? this.titleAr,
      category: category ?? this.category,
      unitPrice: unitPrice ?? this.unitPrice,
      quantity: quantity ?? this.quantity,
      timestamp: timestamp ?? this.timestamp,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'titleAr': titleAr,
      'category': category.name,
      'unitPrice': unitPrice,
      'quantity': quantity,
      'timestamp': timestamp.toIso8601String(),
      'notes': notes,
    };
  }

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: json['id'] as String,
      title: json['title'] as String,
      titleAr: json['titleAr'] as String?,
      category: OrderCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => OrderCategory.other,
      ),
      unitPrice: (json['unitPrice'] as num).toDouble(),
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
      notes: json['notes'] as String?,
    );
  }
}
