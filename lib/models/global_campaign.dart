import 'folio.dart';

/// Campaign pricing adjustment type: discount or extra surcharge
enum CampaignType {
  discount,
  surcharge,
}

/// Scope of hotel operations the campaign applies to
enum CampaignScope {
  entireHotel,
  roomsOnly,
  restaurantOnly,
  custom,
}

/// Target departments for custom campaign scopes
enum CampaignDepartment {
  rooms,
  dining,
  transportation,
}

/// Represents a hotel-wide pricing policy or promotional campaign.
/// Managed by hotel owner or authorized manager with step-based percentage control.
class GlobalCampaign {
  final String id;
  final String title;
  final String? titleAr;
  final CampaignType type;
  final double percentage; // 5.0 to 100.0 in 5% increments
  final CampaignScope scope;
  final bool appliesToRooms;
  final bool appliesToDining;
  final bool appliesToTransportation;
  final DateTime startDate;
  final DateTime endDate;
  final bool isActive;
  final String createdBy;
  final String? description;
  final String? descriptionAr;
  final DateTime createdAt;

  const GlobalCampaign({
    required this.id,
    required this.title,
    this.titleAr,
    required this.type,
    required this.percentage,
    required this.scope,
    this.appliesToRooms = true,
    this.appliesToDining = true,
    this.appliesToTransportation = true,
    required this.startDate,
    required this.endDate,
    this.isActive = true,
    required this.createdBy,
    this.description,
    this.descriptionAr,
    required this.createdAt,
  });

  /// Factory constructor to ensure consistent department flags based on scope
  factory GlobalCampaign.create({
    required String id,
    required String title,
    String? titleAr,
    required CampaignType type,
    required double percentage,
    required CampaignScope scope,
    bool appliesToRooms = true,
    bool appliesToDining = true,
    bool appliesToTransportation = true,
    required DateTime startDate,
    required DateTime endDate,
    bool isActive = true,
    required String createdBy,
    String? description,
    String? descriptionAr,
    DateTime? createdAt,
  }) {
    bool rooms = appliesToRooms;
    bool dining = appliesToDining;
    bool transport = appliesToTransportation;

    switch (scope) {
      case CampaignScope.entireHotel:
        rooms = true;
        dining = true;
        transport = true;
        break;
      case CampaignScope.roomsOnly:
        rooms = true;
        dining = false;
        transport = false;
        break;
      case CampaignScope.restaurantOnly:
        rooms = false;
        dining = true;
        transport = false;
        break;
      case CampaignScope.custom:
        // Use supplied flags, ensure at least one is selected
        if (!rooms && !dining && !transport) {
          rooms = true;
        }
        break;
    }

    return GlobalCampaign(
      id: id,
      title: title,
      titleAr: titleAr,
      type: type,
      percentage: percentage.clamp(5.0, 100.0),
      scope: scope,
      appliesToRooms: rooms,
      appliesToDining: dining,
      appliesToTransportation: transport,
      startDate: startDate,
      endDate: endDate,
      isActive: isActive,
      createdBy: createdBy,
      description: description,
      descriptionAr: descriptionAr,
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  /// Localized title
  String localizedTitle(String langCode) {
    if (langCode == 'ar' && titleAr != null && titleAr!.trim().isNotEmpty) {
      return titleAr!;
    }
    return title;
  }

  /// Localized description
  String? localizedDescription(String langCode) {
    if (langCode == 'ar' && descriptionAr != null && descriptionAr!.trim().isNotEmpty) {
      return descriptionAr;
    }
    return description;
  }

  /// Localized scope label
  String localizedScopeLabel(String langCode) {
    switch (scope) {
      case CampaignScope.entireHotel:
        return langCode == 'ar' ? 'كامل الفندق (إقامة، مطعم، نقل)' : 'Entire Hotel (Stay, Dining, Transport)';
      case CampaignScope.roomsOnly:
        return langCode == 'ar' ? 'الإقامة والغرف فقط' : 'Rooms Only';
      case CampaignScope.restaurantOnly:
        return langCode == 'ar' ? 'المطعم و KDS فقط' : 'Restaurant & KDS Only';
      case CampaignScope.custom:
        final parts = <String>[];
        if (appliesToRooms) parts.add(langCode == 'ar' ? 'غرف' : 'Rooms');
        if (appliesToDining) parts.add(langCode == 'ar' ? 'مطعم' : 'Dining');
        if (appliesToTransportation) parts.add(langCode == 'ar' ? 'نقل' : 'Transport');
        return parts.join(' + ');
    }
  }

  /// Localized campaign type label
  String localizedTypeLabel(String langCode) {
    switch (type) {
      case CampaignType.discount:
        return langCode == 'ar' ? 'تخفيض شامل' : 'Bulk Discount';
      case CampaignType.surcharge:
        return langCode == 'ar' ? 'رسوم إضافية شاملة' : 'Bulk Surcharge';
    }
  }

  /// Checks if this campaign is valid and in effect at [at] (defaults to current time)
  bool isCurrentlyActive([DateTime? at]) {
    if (!isActive) return false;
    final now = at ?? DateTime.now();
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999);
    return (now.isAfter(start) || now.isAtSameMomentAs(start)) &&
        (now.isBefore(end) || now.isAtSameMomentAs(end));
  }

  /// Checks if campaign is scheduled for a future date
  bool isScheduled([DateTime? at]) {
    if (!isActive) return false;
    final now = at ?? DateTime.now();
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    return now.isBefore(start);
  }

  /// Checks if campaign date has passed
  bool isExpired([DateTime? at]) {
    final now = at ?? DateTime.now();
    final end = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999);
    return now.isAfter(end);
  }

  /// Compute the monetary base from a folio that this campaign applies to
  double calculateApplicableBase(Folio folio) {
    double applicable = 0.0;
    if (appliesToRooms) applicable += folio.roomStayTotal;
    if (appliesToDining) applicable += folio.foodBeverageTotal;
    if (appliesToTransportation) applicable += folio.transportationTotal;
    return applicable;
  }

  /// Monetary adjustment (discount or extra charge) for a specific folio
  double calculateAdjustmentAmount(Folio folio) {
    final base = calculateApplicableBase(folio);
    if (base <= 0) return 0.0;
    return base * (percentage / 100.0);
  }

  GlobalCampaign copyWith({
    String? id,
    String? title,
    String? titleAr,
    CampaignType? type,
    double? percentage,
    CampaignScope? scope,
    bool? appliesToRooms,
    bool? appliesToDining,
    bool? appliesToTransportation,
    DateTime? startDate,
    DateTime? endDate,
    bool? isActive,
    String? createdBy,
    String? description,
    String? descriptionAr,
    DateTime? createdAt,
  }) {
    return GlobalCampaign(
      id: id ?? this.id,
      title: title ?? this.title,
      titleAr: titleAr ?? this.titleAr,
      type: type ?? this.type,
      percentage: percentage ?? this.percentage,
      scope: scope ?? this.scope,
      appliesToRooms: appliesToRooms ?? this.appliesToRooms,
      appliesToDining: appliesToDining ?? this.appliesToDining,
      appliesToTransportation: appliesToTransportation ?? this.appliesToTransportation,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isActive: isActive ?? this.isActive,
      createdBy: createdBy ?? this.createdBy,
      description: description ?? this.description,
      descriptionAr: descriptionAr ?? this.descriptionAr,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'titleAr': titleAr,
    'type': type.name,
    'percentage': percentage,
    'scope': scope.name,
    'appliesToRooms': appliesToRooms,
    'appliesToDining': appliesToDining,
    'appliesToTransportation': appliesToTransportation,
    'startDate': startDate.toIso8601String(),
    'endDate': endDate.toIso8601String(),
    'isActive': isActive,
    'createdBy': createdBy,
    'description': description,
    'descriptionAr': descriptionAr,
    'createdAt': createdAt.toIso8601String(),
  };

  factory GlobalCampaign.fromJson(Map<String, dynamic> json) {
    return GlobalCampaign(
      id: json['id'] as String,
      title: json['title'] as String,
      titleAr: json['titleAr'] as String?,
      type: CampaignType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => CampaignType.discount,
      ),
      percentage: (json['percentage'] as num?)?.toDouble() ?? 10.0,
      scope: CampaignScope.values.firstWhere(
        (s) => s.name == json['scope'],
        orElse: () => CampaignScope.entireHotel,
      ),
      appliesToRooms: json['appliesToRooms'] as bool? ?? true,
      appliesToDining: json['appliesToDining'] as bool? ?? true,
      appliesToTransportation: json['appliesToTransportation'] as bool? ?? true,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      isActive: json['isActive'] as bool? ?? true,
      createdBy: json['createdBy'] as String? ?? 'General Manager',
      description: json['description'] as String?,
      descriptionAr: json['descriptionAr'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
    );
  }
}
