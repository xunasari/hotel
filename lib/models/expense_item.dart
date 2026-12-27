enum ExpenseCategory {
  foodInventory('Food & Kitchen Inventory', 'المؤونة والمواد الغذائية للمطبخ'),
  utilitiesMaintenance('Utilities & Facility Maintenance', 'الصيانة والكهرباء والخدمات'),
  staffSalaries('Staff Salaries & Shift Allowances', 'رواتب وأجور الموظفين والعمال'),
  pettyCashMisc('Petty Cash & Miscellaneous', 'النثريات والمصروفات اليومية'),
  transportationFuel('Shuttle Fuel & Fleet Maintenance', 'وقود وصيانة حافلات النقل');

  final String labelEn;
  final String labelAr;

  const ExpenseCategory(this.labelEn, this.labelAr);

  String localizedLabel(String langCode) => langCode == 'ar' ? labelAr : labelEn;
}

enum ExpensePaymentMethod {
  cash('Cash Drawer (Petty Cash)', 'نقداً من الصندوق (نثريات)'),
  bankTransfer('Bank Transfer / Corporate Account', 'تحويل بنكي / حساب مصرفي'),
  companyCard('Company Credit Card', 'بطاقة ائتمان الشركة');

  final String labelEn;
  final String labelAr;

  const ExpensePaymentMethod(this.labelEn, this.labelAr);

  String localizedLabel(String langCode) => langCode == 'ar' ? labelAr : labelEn;
}

class ExpenseItem {
  final String id;
  final double amount;
  final ExpenseCategory category;
  final ExpensePaymentMethod paymentMethod;
  final String recordedBy;
  final String title;
  final String? titleAr;
  final String? description;
  final DateTime timestamp;
  final String? shiftId;
  final String? receiptNumber;

  const ExpenseItem({
    required this.id,
    required this.amount,
    required this.category,
    required this.paymentMethod,
    required this.recordedBy,
    required this.title,
    this.titleAr,
    this.description,
    required this.timestamp,
    this.shiftId,
    this.receiptNumber,
  });

  bool get isPaidInCash => paymentMethod == ExpensePaymentMethod.cash;

  String localizedTitle(String langCode) {
    if (langCode == 'ar' && titleAr != null && titleAr!.trim().isNotEmpty) {
      return titleAr!;
    }
    return title;
  }

  ExpenseItem copyWith({
    String? id,
    double? amount,
    ExpenseCategory? category,
    ExpensePaymentMethod? paymentMethod,
    String? recordedBy,
    String? title,
    String? titleAr,
    String? description,
    DateTime? timestamp,
    String? shiftId,
    String? receiptNumber,
  }) {
    return ExpenseItem(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      recordedBy: recordedBy ?? this.recordedBy,
      title: title ?? this.title,
      titleAr: titleAr ?? this.titleAr,
      description: description ?? this.description,
      timestamp: timestamp ?? this.timestamp,
      shiftId: shiftId ?? this.shiftId,
      receiptNumber: receiptNumber ?? this.receiptNumber,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'amount': amount,
    'category': category.name,
    'paymentMethod': paymentMethod.name,
    'recordedBy': recordedBy,
    'title': title,
    'titleAr': titleAr,
    'description': description,
    'timestamp': timestamp.toIso8601String(),
    'shiftId': shiftId,
    'receiptNumber': receiptNumber,
  };

  factory ExpenseItem.fromJson(Map<String, dynamic> json) => ExpenseItem(
    id: json['id'] as String,
    amount: (json['amount'] as num).toDouble(),
    category: ExpenseCategory.values.firstWhere(
      (c) => c.name == json['category'],
      orElse: () => ExpenseCategory.pettyCashMisc,
    ),
    paymentMethod: ExpensePaymentMethod.values.firstWhere(
      (m) => m.name == json['paymentMethod'],
      orElse: () => ExpensePaymentMethod.cash,
    ),
    recordedBy: json['recordedBy'] as String? ?? 'Cashier',
    title: json['title'] as String,
    titleAr: json['titleAr'] as String?,
    description: json['description'] as String?,
    timestamp: json['timestamp'] != null
        ? DateTime.parse(json['timestamp'] as String)
        : DateTime.now(),
    shiftId: json['shiftId'] as String?,
    receiptNumber: json['receiptNumber'] as String?,
  );
}
