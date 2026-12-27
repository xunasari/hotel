import 'order_item.dart';

class MenuItemCatalog {
  final String title;
  final String titleAr;
  final OrderCategory category;
  final double defaultPrice;
  final String iconCode;

  const MenuItemCatalog({
    required this.title,
    required this.titleAr,
    required this.category,
    required this.defaultPrice,
    required this.iconCode,
  });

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
      title: 'Club Sandwich & Fries',
      titleAr: 'كلوب ساندوتش وبطاطس',
      category: OrderCategory.food,
      defaultPrice: 14.0,
      iconCode: 'sandwich',
    ),
    MenuItemCatalog(
      title: 'Continental Breakfast',
      titleAr: 'إفطار كونتيننتال فاخر',
      category: OrderCategory.food,
      defaultPrice: 18.0,
      iconCode: 'breakfast',
    ),
    MenuItemCatalog(
      title: 'Arabic Mezze Platter',
      titleAr: 'مقبلات عربية مشكلة',
      category: OrderCategory.food,
      defaultPrice: 20.0,
      iconCode: 'mezze',
    ),
    MenuItemCatalog(
      title: 'Grilled Beef Steak',
      titleAr: 'ستيك لحم بقري مشوي',
      category: OrderCategory.food,
      defaultPrice: 32.0,
      iconCode: 'steak',
    ),
    MenuItemCatalog(
      title: 'Pizza Margherita',
      titleAr: 'بيتزا مارغريتا إيطالية',
      category: OrderCategory.food,
      defaultPrice: 16.0,
      iconCode: 'pizza',
    ),
    MenuItemCatalog(
      title: 'Chicken Caesar Salad',
      titleAr: 'سلطة سيزر بالدجاج',
      category: OrderCategory.food,
      defaultPrice: 15.0,
      iconCode: 'salad',
    ),
    MenuItemCatalog(
      title: 'Seasonal Fresh Fruit Bowl',
      titleAr: 'طبق فواكه طازجة مشكلة',
      category: OrderCategory.food,
      defaultPrice: 12.0,
      iconCode: 'fruit',
    ),
    MenuItemCatalog(
      title: 'Gourmet Beef Burger',
      titleAr: 'برجر لحم فاخر',
      category: OrderCategory.food,
      defaultPrice: 17.0,
      iconCode: 'burger',
    ),

    // --- Drinks ---
    MenuItemCatalog(
      title: 'Espresso Double',
      titleAr: 'إسبريسو دبل',
      category: OrderCategory.drink,
      defaultPrice: 5.0,
      iconCode: 'coffee',
    ),
    MenuItemCatalog(
      title: 'Traditional Arabic Coffee',
      titleAr: 'قهوة عربية أصيلة مع تمر',
      category: OrderCategory.drink,
      defaultPrice: 6.0,
      iconCode: 'arabic_coffee',
    ),
    MenuItemCatalog(
      title: 'Freshly Squeezed Orange Juice',
      titleAr: 'عصير برتقال طبيعي طازج',
      category: OrderCategory.drink,
      defaultPrice: 6.5,
      iconCode: 'orange_juice',
    ),
    MenuItemCatalog(
      title: 'Fresh Mint Lemonade',
      titleAr: 'ليموناضة بالنعناع المنعش',
      category: OrderCategory.drink,
      defaultPrice: 6.0,
      iconCode: 'lemonade',
    ),
    MenuItemCatalog(
      title: 'Mineral Water (750ml)',
      titleAr: 'مياه معدنية طبيعية (750 مل)',
      category: OrderCategory.drink,
      defaultPrice: 3.0,
      iconCode: 'water',
    ),
    MenuItemCatalog(
      title: 'Soft Drink (Cola / Sprite)',
      titleAr: 'مشروب غازي مع ثلج',
      category: OrderCategory.drink,
      defaultPrice: 4.0,
      iconCode: 'soda',
    ),
    MenuItemCatalog(
      title: 'Moroccan Mint Tea Pot',
      titleAr: 'إبريق شاي مغربي بالنعناع',
      category: OrderCategory.drink,
      defaultPrice: 7.0,
      iconCode: 'tea',
    ),

    // --- Hotel Services ---
    MenuItemCatalog(
      title: 'Express Laundry & Pressing',
      titleAr: 'غسيل وكوي سريع ومستعجل',
      category: OrderCategory.service,
      defaultPrice: 28.0,
      iconCode: 'laundry',
    ),
    MenuItemCatalog(
      title: 'Dry Cleaning (Suit / Dress)',
      titleAr: 'تنظيف جاف (بدلة / فستان)',
      category: OrderCategory.service,
      defaultPrice: 24.0,
      iconCode: 'dry_clean',
    ),
    MenuItemCatalog(
      title: 'Extra Rollaway Bed',
      titleAr: 'سرير إضافي ومفارش فاخرة',
      category: OrderCategory.service,
      defaultPrice: 35.0,
      iconCode: 'extra_bed',
    ),
    MenuItemCatalog(
      title: 'Airport VIP Transfer',
      titleAr: 'توصيل كبار الشخصيات للمطار',
      category: OrderCategory.service,
      defaultPrice: 50.0,
      iconCode: 'shuttle',
    ),
    MenuItemCatalog(
      title: 'Late Check-out Fee',
      titleAr: 'رسوم تمديد المغادرة المتأخرة',
      category: OrderCategory.service,
      defaultPrice: 40.0,
      iconCode: 'late_checkout',
    ),
  ];
}
