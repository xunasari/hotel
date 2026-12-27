class Guest {
  final String name;
  final String? phone;
  final String? idNumber;
  final DateTime checkInDate;
  final DateTime? expectedCheckOutDate;
  final int adultCount;
  final String? notes;
  final double depositAmount;
  final double? quotedNightlyRate;

  const Guest({
    required this.name,
    this.phone,
    this.idNumber,
    required this.checkInDate,
    this.expectedCheckOutDate,
    this.adultCount = 1,
    this.notes,
    this.depositAmount = 0.0,
    this.quotedNightlyRate,
  });

  Guest copyWith({
    String? name,
    String? phone,
    String? idNumber,
    DateTime? checkInDate,
    DateTime? expectedCheckOutDate,
    int? adultCount,
    String? notes,
    double? depositAmount,
    double? quotedNightlyRate,
  }) {
    return Guest(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      idNumber: idNumber ?? this.idNumber,
      checkInDate: checkInDate ?? this.checkInDate,
      expectedCheckOutDate: expectedCheckOutDate ?? this.expectedCheckOutDate,
      adultCount: adultCount ?? this.adultCount,
      notes: notes ?? this.notes,
      depositAmount: depositAmount ?? this.depositAmount,
      quotedNightlyRate: quotedNightlyRate ?? this.quotedNightlyRate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'phone': phone,
      'idNumber': idNumber,
      'checkInDate': checkInDate.toIso8601String(),
      'expectedCheckOutDate': expectedCheckOutDate?.toIso8601String(),
      'adultCount': adultCount,
      'notes': notes,
      'depositAmount': depositAmount,
      if (quotedNightlyRate != null) 'quotedNightlyRate': quotedNightlyRate,
    };
  }

  factory Guest.fromJson(Map<String, dynamic> json) {
    return Guest(
      name: json['name'] as String,
      phone: json['phone'] as String?,
      idNumber: json['idNumber'] as String?,
      checkInDate: json['checkInDate'] != null
          ? DateTime.parse(json['checkInDate'] as String)
          : DateTime.now(),
      expectedCheckOutDate: json['expectedCheckOutDate'] != null
          ? DateTime.parse(json['expectedCheckOutDate'] as String)
          : null,
      adultCount: (json['adultCount'] as num?)?.toInt() ?? 1,
      notes: json['notes'] as String?,
      depositAmount: (json['depositAmount'] as num?)?.toDouble() ?? 0.0,
      quotedNightlyRate: (json['quotedNightlyRate'] as num?)?.toDouble(),
    );
  }
}
