import 'room.dart';

class RoomTypePricing {
  final RoomType roomType;
  final double defaultRate;
  final int defaultBedCount;
  final bool hasOverride;
  final String? updatedBy;
  final DateTime? updatedAt;

  const RoomTypePricing({
    required this.roomType,
    required this.defaultRate,
    this.defaultBedCount = 1,
    this.hasOverride = false,
    this.updatedBy,
    this.updatedAt,
  });

  RoomTypePricing copyWith({
    RoomType? roomType,
    double? defaultRate,
    int? defaultBedCount,
    bool? hasOverride,
    String? updatedBy,
    DateTime? updatedAt,
  }) {
    return RoomTypePricing(
      roomType: roomType ?? this.roomType,
      defaultRate: defaultRate ?? this.defaultRate,
      defaultBedCount: defaultBedCount ?? this.defaultBedCount,
      hasOverride: hasOverride ?? this.hasOverride,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'roomType': roomType.name,
        'defaultRate': defaultRate,
        'defaultBedCount': defaultBedCount,
        'hasOverride': hasOverride,
        'updatedBy': updatedBy,
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory RoomTypePricing.fromJson(Map<String, dynamic> json) {
    final typeName = json['roomType'] as String? ?? 'single';
    final parsedType = RoomType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => RoomType.single,
    );
    return RoomTypePricing(
      roomType: parsedType,
      defaultRate: (json['defaultRate'] as num?)?.toDouble() ?? 100.0,
      defaultBedCount: (json['defaultBedCount'] as num?)?.toInt() ?? 1,
      hasOverride: json['hasOverride'] as bool? ?? false,
      updatedBy: json['updatedBy'] as String?,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }

  static List<RoomTypePricing> defaultList() => const [
        RoomTypePricing(roomType: RoomType.single, defaultRate: 85.0, defaultBedCount: 1),
        RoomTypePricing(roomType: RoomType.doubleRoom, defaultRate: 110.0, defaultBedCount: 2),
        RoomTypePricing(roomType: RoomType.twin, defaultRate: 120.0, defaultBedCount: 2),
        RoomTypePricing(roomType: RoomType.suite, defaultRate: 180.0, defaultBedCount: 2),
        RoomTypePricing(roomType: RoomType.familySuite, defaultRate: 260.0, defaultBedCount: 3),
        RoomTypePricing(roomType: RoomType.executiveSuite, defaultRate: 380.0, defaultBedCount: 3),
      ];
}

class RoomTypePricePreview {
  final RoomType roomType;
  final int unbookedCount;
  final int protectedOccupiedCount;
  final int protectedReservedCount;
  final int totalCount;

  const RoomTypePricePreview({
    required this.roomType,
    required this.unbookedCount,
    required this.protectedOccupiedCount,
    required this.protectedReservedCount,
    required this.totalCount,
  });

  int get protectedTotalCount => protectedOccupiedCount + protectedReservedCount;

  factory RoomTypePricePreview.fromJson(Map<String, dynamic> json) {
    final typeName = json['roomType'] as String? ?? 'single';
    final parsedType = RoomType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => RoomType.single,
    );
    return RoomTypePricePreview(
      roomType: parsedType,
      unbookedCount: (json['unbookedCount'] as num?)?.toInt() ?? 0,
      protectedOccupiedCount: (json['protectedOccupiedCount'] as num?)?.toInt() ?? 0,
      protectedReservedCount: (json['protectedReservedCount'] as num?)?.toInt() ?? 0,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class BulkRoomCreationResult {
  final bool success;
  final String? errorMessage;
  final List<Room> createdRooms;
  final List<String> skippedRoomNumbers;
  final List<String> protectedRoomNumbers;

  const BulkRoomCreationResult({
    required this.success,
    this.errorMessage,
    this.createdRooms = const [],
    this.skippedRoomNumbers = const [],
    this.protectedRoomNumbers = const [],
  });
}

class RoomTypePricingUpdateResult {
  final bool success;
  final String? errorMessage;
  final RoomTypePricing pricing;
  final int updatedRoomCount;
  final int skippedProtectedCount;

  const RoomTypePricingUpdateResult({
    required this.success,
    this.errorMessage,
    required this.pricing,
    this.updatedRoomCount = 0,
    this.skippedProtectedCount = 0,
  });
}
