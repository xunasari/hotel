import 'order_item.dart';

class MenuItemCatalog {
  final String id;
  final String title;
  final String titleAr;
  final OrderCategory category;
  final double defaultPrice;
  final String iconCode;
  final bool isActive;
  final String? updatedBy;
  final DateTime? updatedAt;

  const MenuItemCatalog({
    String? id,
    required this.title,
    required this.titleAr,
    required this.category,
    required this.defaultPrice,
    required this.iconCode,
    this.isActive = true,
    this.updatedBy,
    this.updatedAt,
  }) : id = id ?? '';

  String get resolvedId {
    if (id.isNotEmpty) return id;
    final slug = title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    return 'srv_$slug';
  }

  String localizedTitle(String langCode) {
    if (langCode == 'ar' && titleAr.trim().isNotEmpty) return titleAr;
    return title;
  }

  MenuItemCatalog copyWith({
    String? id,
    String? title,
    String? titleAr,
    OrderCategory? category,
    double? defaultPrice,
    String? iconCode,
    bool? isActive,
    String? updatedBy,
    DateTime? updatedAt,
  }) {
    return MenuItemCatalog(
      id: id ?? resolvedId,
      title: title ?? this.title,
      titleAr: titleAr ?? this.titleAr,
      category: category ?? this.category,
      defaultPrice: defaultPrice ?? this.defaultPrice,
      iconCode: iconCode ?? this.iconCode,
      isActive: isActive ?? this.isActive,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': resolvedId,
        'title': title,
        'titleAr': titleAr,
        'category': category.name,
        'defaultPrice': defaultPrice,
        'iconCode': iconCode,
        'isActive': isActive,
        'updatedBy': updatedBy,
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory MenuItemCatalog.fromJson(Map<String, dynamic> json) {
    final catName = json['category'] as String? ?? 'service';
    final category = OrderCategory.values.firstWhere(
      (c) => c.name == catName,
      orElse: () => OrderCategory.service,
    );
    return MenuItemCatalog(
      id: json['id'] as String?,
      title: json['title'] as String? ?? '',
      titleAr: json['titleAr'] as String? ?? (json['title'] as String? ?? ''),
      category: category,
      defaultPrice: (json['defaultPrice'] as num?)?.toDouble() ?? 0.0,
      iconCode: json['iconCode'] as String? ?? 'service',
      isActive: json['isActive'] as bool? ?? true,
      updatedBy: json['updatedBy'] as String?,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }

  OrderItem toOrderItem({int quantity = 1, String? notes}) {
    return OrderItem(
      id: 'ord_${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      titleAr: titleAr,
      category: category,
      unitPrice: defaultPrice,
      quantity: quantity,
      timestamp: DateTime.now(),
      notes: notes,
    );
  }
}

class DefaultHotelMenu {
  static const List<MenuItemCatalog> items = [
    // --- Food ---
    MenuItemCatalog(
      id: 'srv_club_sandwich',
      title: 'Club Sandwich & Fries',
      titleAr: 'كلوب ساندوتش وبطاطس',
      category: OrderCategory.food,
      defaultPrice: 14.0,
      iconCode: 'sandwich',
    ),
    MenuItemCatalog(
      id: 'srv_continental_breakfast',
      title: 'Continental Breakfast',
      titleAr: 'إفطار كونتيننتال فاخر',
      category: OrderCategory.food,
      defaultPrice: 18.0,
      iconCode: 'breakfast',
    ),
    MenuItemCatalog(
      id: 'srv_arabic_mezze',
      title: 'Arabic Mezze Platter',
      titleAr: 'مقبلات عربية مشكلة',
      category: OrderCategory.food,
      defaultPrice: 20.0,
      iconCode: 'mezze',
    ),
    MenuItemCatalog(
      id: 'srv_grilled_beef_steak',
      title: 'Grilled Beef Steak',
      titleAr: 'ستيك لحم بقري مشوي',
      category: OrderCategory.food,
      defaultPrice: 32.0,
      iconCode: 'steak',
    ),
    MenuItemCatalog(
      id: 'srv_pizza_margherita',
      title: 'Pizza Margherita',
      titleAr: 'بيتزا مارغريتا إيطالية',
      category: OrderCategory.food,
      defaultPrice: 16.0,
      iconCode: 'pizza',
    ),
    MenuItemCatalog(
      id: 'srv_chicken_caesar_salad',
      title: 'Chicken Caesar Salad',
      titleAr: 'سلطة سيزر بالدجاج',
      category: OrderCategory.food,
      defaultPrice: 15.0,
      iconCode: 'salad',
    ),
    MenuItemCatalog(
      id: 'srv_fresh_fruit_bowl',
      title: 'Seasonal Fresh Fruit Bowl',
      titleAr: 'طبق فواكه طازجة مشكلة',
      category: OrderCategory.food,
      defaultPrice: 12.0,
      iconCode: 'fruit',
    ),
    MenuItemCatalog(
      id: 'srv_gourmet_beef_burger',
      title: 'Gourmet Beef Burger',
      titleAr: 'برجر لحم فاخر',
      category: OrderCategory.food,
      defaultPrice: 17.0,
      iconCode: 'burger',
    ),

    // --- Drinks ---
    MenuItemCatalog(
      id: 'srv_espresso_double',
      title: 'Espresso Double',
      titleAr: 'إسبريسو دبل',
      category: OrderCategory.drink,
      defaultPrice: 5.0,
      iconCode: 'coffee',
    ),
    MenuItemCatalog(
      id: 'srv_arabic_coffee',
      title: 'Traditional Arabic Coffee',
      titleAr: 'قهوة عربية أصيلة مع تمر',
      category: OrderCategory.drink,
      defaultPrice: 6.0,
      iconCode: 'arabic_coffee',
    ),
    MenuItemCatalog(
      id: 'srv_orange_juice',
      title: 'Freshly Squeezed Orange Juice',
      titleAr: 'عصير برتقال طبيعي طازج',
      category: OrderCategory.drink,
      defaultPrice: 6.5,
      iconCode: 'orange_juice',
    ),
    MenuItemCatalog(
      id: 'srv_mint_lemonade',
      title: 'Fresh Mint Lemonade',
      titleAr: 'ليموناضة بالنعناع المنعش',
      category: OrderCategory.drink,
      defaultPrice: 6.0,
      iconCode: 'lemonade',
    ),
    MenuItemCatalog(
      id: 'srv_mineral_water',
      title: 'Mineral Water (750ml)',
      titleAr: 'مياه معدنية طبيعية (750 مل)',
      category: OrderCategory.drink,
      defaultPrice: 3.0,
      iconCode: 'water',
    ),
    MenuItemCatalog(
      id: 'srv_soft_drink',
      title: 'Soft Drink (Cola / Sprite)',
      titleAr: 'مشروب غازي مع ثلج',
      category: OrderCategory.drink,
      defaultPrice: 4.0,
      iconCode: 'soda',
    ),
    MenuItemCatalog(
      id: 'srv_moroccan_tea',
      title: 'Moroccan Mint Tea Pot',
      titleAr: 'إبريق شاي مغربي بالنعناع',
      category: OrderCategory.drink,
      defaultPrice: 7.0,
      iconCode: 'tea',
    ),

    // --- Hotel Services ---
    MenuItemCatalog(
      id: 'srv_express_laundry',
      title: 'Express Laundry & Pressing',
      titleAr: 'غسيل وكوي سريع ومستعجل',
      category: OrderCategory.service,
      defaultPrice: 28.0,
      iconCode: 'laundry',
    ),
    MenuItemCatalog(
      id: 'srv_dry_cleaning',
      title: 'Dry Cleaning (Suit / Dress)',
      titleAr: 'تنظيف جاف (بدلة / فستان)',
      category: OrderCategory.service,
      defaultPrice: 24.0,
      iconCode: 'dry_clean',
    ),
    MenuItemCatalog(
      id: 'srv_extra_bed',
      title: 'Extra Rollaway Bed',
      titleAr: 'سرير إضافي ومفارش فاخرة',
      category: OrderCategory.service,
      defaultPrice: 35.0,
      iconCode: 'extra_bed',
    ),
    MenuItemCatalog(
      id: 'srv_airport_vip_transfer',
      title: 'Airport VIP Transfer',
      titleAr: 'توصيل كبار الشخصيات للمطار',
      category: OrderCategory.service,
      defaultPrice: 50.0,
      iconCode: 'shuttle',
    ),
    MenuItemCatalog(
      id: 'srv_late_checkout',
      title: 'Late Check-out Fee',
      titleAr: 'رسوم تمديد المغادرة المتأخرة',
      category: OrderCategory.service,
      defaultPrice: 40.0,
      iconCode: 'late_checkout',
    ),
  ];
}
