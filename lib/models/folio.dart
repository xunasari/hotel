enum DynamicSeason {
  standard(1.0, 'Standard Season', 'الموسم الاعتيادي'),
  arbaeenPeak(1.5, 'Arbaeen Pilgrimage Peak (+50%)', 'ذروة زيارة الأربعين (+50%)'),
  ashuraPeak(1.35, 'Ashura Pilgrimage (+35%)', 'موسم عاشوراء (+35%)'),
  ramadan(1.25, 'Holy Ramadan (+25%)', 'شهر رمضان المبارك (+25%)'),
  lowSeason(0.85, 'Low Season Discount (-15%)', 'الموسم الهادئ تخفيض (-15%)');

  final double multiplier;
  final String labelEn;
  final String labelAr;

  const DynamicSeason(this.multiplier, this.labelEn, this.labelAr);

  String localizedLabel(String langCode) => langCode == 'ar' ? labelAr : labelEn;
}

enum TransactionCategory {
  roomStay,
  foodBeverage,
  transportation,
  laundry,
  extraFee,
  payment,
  discount,
}

class FolioTransaction {
  final String id;
  final String folioId;
  final String title;
  final String? titleAr;
  final TransactionCategory category;
  final double amount;
  final String? paymentMethod;
  final DateTime timestamp;
  final String? notes;

  const FolioTransaction({
    required this.id,
    required this.folioId,
    required this.title,
    this.titleAr,
    required this.category,
    required this.amount,
    this.paymentMethod,
    required this.timestamp,
    this.notes,
  });

  String localizedTitle(String langCode) {
    if (langCode == 'ar' && titleAr != null && titleAr!.trim().isNotEmpty) {
      return titleAr!;
    }
    return title;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'folioId': folioId,
    'title': title,
    'titleAr': titleAr,
    'category': category.name,
    'amount': amount,
    'paymentMethod': paymentMethod,
    'timestamp': timestamp.toIso8601String(),
    'notes': notes,
  };

  factory FolioTransaction.fromJson(Map<String, dynamic> json) => FolioTransaction(
    id: json['id'] as String,
    folioId: json['folioId'] as String,
    title: json['title'] as String,
    titleAr: json['titleAr'] as String?,
    category: TransactionCategory.values.firstWhere(
      (c) => c.name == json['category'],
      orElse: () => TransactionCategory.extraFee,
    ),
    amount: (json['amount'] as num).toDouble(),
    paymentMethod: json['paymentMethod'] as String?,
    timestamp: json['timestamp'] != null
        ? DateTime.parse(json['timestamp'] as String)
        : DateTime.now(),
    notes: json['notes'] as String?,
  );
}

class Folio {
  final String id;
  final String roomNumber;
  final String? guestId;
  final String guestName;
  final String? guestPhone;
  final DateTime checkInDate;
  final DateTime? expectedCheckOutDate;
  final DateTime? actualCheckOutDate;
  final double nightlyRate;
  final DynamicSeason season;
  final double discountAmount;
  final double discountPercentage;
  final double extraChargePercentage;
  final String? extraChargeReason;
  final double campaignDiscountAmount;
  final double campaignSurchargeAmount;
  final String? appliedCampaignTitle;
  final double taxRate;
  final double serviceChargeRate;
  final double paidAmount;
  final bool isSettled;
  final String? paymentMethod;
  final String invoiceNumber;
  final List<FolioTransaction> transactions;
  final DateTime createdAt;
  final DateTime? settledAt;

  const Folio({
    required this.id,
    required this.roomNumber,
    this.guestId,
    required this.guestName,
    this.guestPhone,
    required this.checkInDate,
    this.expectedCheckOutDate,
    this.actualCheckOutDate,
    required this.nightlyRate,
    this.season = DynamicSeason.standard,
    this.discountAmount = 0.0,
    this.discountPercentage = 0.0,
    this.extraChargePercentage = 0.0,
    this.extraChargeReason,
    this.campaignDiscountAmount = 0.0,
    this.campaignSurchargeAmount = 0.0,
    this.appliedCampaignTitle,
    this.taxRate = 0.05, // 5% Municipal/VAT
    this.serviceChargeRate = 0.05, // 5% Hotel Service Charge
    this.paidAmount = 0.0,
    this.isSettled = false,
    this.paymentMethod,
    required this.invoiceNumber,
    this.transactions = const [],
    required this.createdAt,
    this.settledAt,
  });

  /// Stay nights count
  int get stayNights {
    final end = actualCheckOutDate ?? DateTime.now();
    final difference = end.difference(checkInDate).inHours;
    if (difference <= 0) return 1;
    final calculated = (difference / 24).ceil();
    return calculated < 1 ? 1 : calculated;
  }

  /// Nightly rate after applying dynamic seasonal pricing
  double get effectiveNightlyRate => nightlyRate * season.multiplier;

  /// Room accommodation charge
  double get roomStayTotal => stayNights * effectiveNightlyRate;

  /// Aggregated Food & Beverage from transactions
  double get foodBeverageTotal => transactions
      .where((t) => t.category == TransactionCategory.foodBeverage)
      .fold(0.0, (sum, t) => sum + t.amount);

  /// Aggregated Pilgrimage Transportation from transactions
  double get transportationTotal => transactions
      .where((t) => t.category == TransactionCategory.transportation)
      .fold(0.0, (sum, t) => sum + t.amount);

  /// Aggregated Laundry & Amenities
  double get laundryTotal => transactions
      .where((t) => t.category == TransactionCategory.laundry)
      .fold(0.0, (sum, t) => sum + t.amount);

  /// Itemized extra fees from transactions
  double get extraFeesTotal => transactions
      .where((t) => t.category == TransactionCategory.extraFee)
      .fold(0.0, (sum, t) => sum + t.amount);

  /// Base folio charges before manager percentage adjustments
  double get baseCharges =>
      roomStayTotal + foodBeverageTotal + transportationTotal + laundryTotal + extraFeesTotal;

  /// Manual extra charge dollar amount computed from extraChargePercentage
  double get manualExtraChargeAmount =>
      extraChargePercentage > 0 ? (baseCharges * (extraChargePercentage / 100)) : 0.0;

  /// Combined extra charges (manual manager surcharge + global campaign surcharge)
  double get totalExtraCharges => manualExtraChargeAmount + campaignSurchargeAmount;

  /// Subtotal including room stay, dining, transport, services, manual surcharges, and campaign surcharges
  double get subtotal => baseCharges + totalExtraCharges;

  /// Effective discount amount in currency (manual manager discount + global campaign discount).
  /// If discountPercentage > 0, calculates percentage of base charges plus manual extra charges.
  /// Otherwise falls back to stored flat discount amount, plus campaign discount.
  double get effectiveDiscountAmount {
    double manual = 0.0;
    if (discountPercentage > 0) {
      manual = (baseCharges + manualExtraChargeAmount) * (discountPercentage / 100);
    } else {
      manual = discountAmount;
    }
    return manual + campaignDiscountAmount;
  }

  /// Taxable amount after deducting discount
  double get taxableAmount => (subtotal - effectiveDiscountAmount).clamp(0.0, double.infinity);

  /// Tax amount (Municipal / VAT)
  double get taxAmount => taxableAmount * taxRate;

  /// Hotel service charge amount
  double get serviceChargeAmount => taxableAmount * serviceChargeRate;

  /// Grand Total
  double get grandTotal {
    return taxableAmount + taxAmount + serviceChargeAmount;
  }

  /// Balance Due to be collected
  double get balanceDue => (grandTotal - paidAmount).clamp(0.0, double.infinity);

  /// Whether the folio is fully paid
  bool get isFullyPaid => balanceDue <= 0.01;

  Folio copyWith({
    String? id,
    String? roomNumber,
    String? guestId,
    String? guestName,
    String? guestPhone,
    DateTime? checkInDate,
    DateTime? expectedCheckOutDate,
    DateTime? actualCheckOutDate,
    double? nightlyRate,
    DynamicSeason? season,
    double? discountAmount,
    double? discountPercentage,
    double? extraChargePercentage,
    String? extraChargeReason,
    double? campaignDiscountAmount,
    double? campaignSurchargeAmount,
    String? appliedCampaignTitle,
    double? taxRate,
    double? serviceChargeRate,
    double? paidAmount,
    bool? isSettled,
    String? paymentMethod,
    String? invoiceNumber,
    List<FolioTransaction>? transactions,
    DateTime? createdAt,
    DateTime? settledAt,
  }) {
    return Folio(
      id: id ?? this.id,
      roomNumber: roomNumber ?? this.roomNumber,
      guestId: guestId ?? this.guestId,
      guestName: guestName ?? this.guestName,
      guestPhone: guestPhone ?? this.guestPhone,
      checkInDate: checkInDate ?? this.checkInDate,
      expectedCheckOutDate: expectedCheckOutDate ?? this.expectedCheckOutDate,
      actualCheckOutDate: actualCheckOutDate ?? this.actualCheckOutDate,
      nightlyRate: nightlyRate ?? this.nightlyRate,
      season: season ?? this.season,
      discountAmount: discountAmount ?? this.discountAmount,
      discountPercentage: discountPercentage ?? this.discountPercentage,
      extraChargePercentage: extraChargePercentage ?? this.extraChargePercentage,
      extraChargeReason: extraChargeReason ?? this.extraChargeReason,
      campaignDiscountAmount: campaignDiscountAmount ?? this.campaignDiscountAmount,
      campaignSurchargeAmount: campaignSurchargeAmount ?? this.campaignSurchargeAmount,
      appliedCampaignTitle: appliedCampaignTitle ?? this.appliedCampaignTitle,
      taxRate: taxRate ?? this.taxRate,
      serviceChargeRate: serviceChargeRate ?? this.serviceChargeRate,
      paidAmount: paidAmount ?? this.paidAmount,
      isSettled: isSettled ?? this.isSettled,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      transactions: transactions ?? this.transactions,
      createdAt: createdAt ?? this.createdAt,
      settledAt: settledAt ?? this.settledAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'roomNumber': roomNumber,
    'guestId': guestId,
    'guestName': guestName,
    'guestPhone': guestPhone,
    'checkInDate': checkInDate.toIso8601String(),
    'expectedCheckOutDate': expectedCheckOutDate?.toIso8601String(),
    'actualCheckOutDate': actualCheckOutDate?.toIso8601String(),
    'nightlyRate': nightlyRate,
    'season': season.name,
    'discountAmount': discountAmount,
    'discountPercentage': discountPercentage,
    'extraChargePercentage': extraChargePercentage,
    'extraChargeReason': extraChargeReason,
    'campaignDiscountAmount': campaignDiscountAmount,
    'campaignSurchargeAmount': campaignSurchargeAmount,
    'appliedCampaignTitle': appliedCampaignTitle,
    'taxRate': taxRate,
    'serviceChargeRate': serviceChargeRate,
    'paidAmount': paidAmount,
    'isSettled': isSettled,
    'paymentMethod': paymentMethod,
    'invoiceNumber': invoiceNumber,
    'transactions': transactions.map((t) => t.toJson()).toList(),
    'createdAt': createdAt.toIso8601String(),
    'settledAt': settledAt?.toIso8601String(),
  };

  factory Folio.fromJson(Map<String, dynamic> json) => Folio(
    id: json['id'] as String,
    roomNumber: json['roomNumber'] as String,
    guestId: json['guestId'] as String?,
    guestName: json['guestName'] as String,
    guestPhone: json['guestPhone'] as String?,
    checkInDate: DateTime.parse(json['checkInDate'] as String),
    expectedCheckOutDate: json['expectedCheckOutDate'] != null
        ? DateTime.parse(json['expectedCheckOutDate'] as String)
        : null,
    actualCheckOutDate: json['actualCheckOutDate'] != null
        ? DateTime.parse(json['actualCheckOutDate'] as String)
        : null,
    nightlyRate: (json['nightlyRate'] as num).toDouble(),
    season: DynamicSeason.values.firstWhere(
      (s) => s.name == json['season'],
      orElse: () => DynamicSeason.standard,
    ),
    discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
    discountPercentage: (json['discountPercentage'] as num?)?.toDouble() ?? 0.0,
    extraChargePercentage: (json['extraChargePercentage'] as num?)?.toDouble() ?? 0.0,
    extraChargeReason: json['extraChargeReason'] as String?,
    campaignDiscountAmount: (json['campaignDiscountAmount'] as num?)?.toDouble() ?? 0.0,
    campaignSurchargeAmount: (json['campaignSurchargeAmount'] as num?)?.toDouble() ?? 0.0,
    appliedCampaignTitle: json['appliedCampaignTitle'] as String?,
    taxRate: (json['taxRate'] as num?)?.toDouble() ?? 0.05,
    serviceChargeRate: (json['serviceChargeRate'] as num?)?.toDouble() ?? 0.05,
    paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0.0,
    isSettled: json['isSettled'] as bool? ?? false,
    paymentMethod: json['paymentMethod'] as String?,
    invoiceNumber: json['invoiceNumber'] as String,
    transactions: json['transactions'] != null
        ? (json['transactions'] as List)
              .map((t) => FolioTransaction.fromJson(t as Map<String, dynamic>))
              .toList()
        : const [],
    createdAt: json['createdAt'] != null
        ? DateTime.parse(json['createdAt'] as String)
        : DateTime.now(),
    settledAt: json['settledAt'] != null ? DateTime.parse(json['settledAt'] as String) : null,
  );
}
