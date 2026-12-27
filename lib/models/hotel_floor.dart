class HotelFloor {
  final int floorNumber;
  final String label;
  final String? labelAr;
  final bool isActive;
  final int? totalRooms;
  final int? emptyRooms;
  final int? occupiedRooms;
  final int? reservedRooms;
  final int? cleaningRooms;

  const HotelFloor({
    required this.floorNumber,
    required this.label,
    this.labelAr,
    this.isActive = true,
    this.totalRooms,
    this.emptyRooms,
    this.occupiedRooms,
    this.reservedRooms,
    this.cleaningRooms,
  });

  String localizedLabel(String langCode) {
    if (langCode == 'ar') {
      if (labelAr != null && labelAr!.trim().isNotEmpty) return labelAr!;
      return 'الطابق $floorNumber';
    }
    return label.trim().isNotEmpty ? label : 'Floor $floorNumber';
  }

  HotelFloor copyWith({
    int? floorNumber,
    String? label,
    String? labelAr,
    bool? isActive,
    int? totalRooms,
    int? emptyRooms,
    int? occupiedRooms,
    int? reservedRooms,
    int? cleaningRooms,
  }) {
    return HotelFloor(
      floorNumber: floorNumber ?? this.floorNumber,
      label: label ?? this.label,
      labelAr: labelAr ?? this.labelAr,
      isActive: isActive ?? this.isActive,
      totalRooms: totalRooms ?? this.totalRooms,
      emptyRooms: emptyRooms ?? this.emptyRooms,
      occupiedRooms: occupiedRooms ?? this.occupiedRooms,
      reservedRooms: reservedRooms ?? this.reservedRooms,
      cleaningRooms: cleaningRooms ?? this.cleaningRooms,
    );
  }

  Map<String, dynamic> toJson() => {
        'floorNumber': floorNumber,
        'label': label,
        'labelAr': labelAr,
        'isActive': isActive,
      };

  factory HotelFloor.fromJson(Map<String, dynamic> json) {
    final floorNum = (json['floorNumber'] as num?)?.toInt() ?? 1;
    return HotelFloor(
      floorNumber: floorNum,
      label: (json['label'] as String?) ?? 'Floor $floorNum',
      labelAr: (json['labelAr'] as String?) ?? 'الطابق $floorNum',
      isActive: json['isActive'] as bool? ?? true,
      totalRooms: (json['totalRooms'] as num?)?.toInt(),
      emptyRooms: (json['emptyRooms'] as num?)?.toInt(),
      occupiedRooms: (json['occupiedRooms'] as num?)?.toInt(),
      reservedRooms: (json['reservedRooms'] as num?)?.toInt(),
      cleaningRooms: (json['cleaningRooms'] as num?)?.toInt(),
    );
  }

  static List<HotelFloor> defaultFloors() => List.generate(
        4,
        (i) => HotelFloor(
          floorNumber: i + 1,
          label: 'Floor ${i + 1}',
          labelAr: 'الطابق ${i + 1}',
        ),
      );
}
