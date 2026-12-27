enum ShiftType { morning, evening, night }

enum AuditStatus { open, closed, reconciled }

class AccountingAudit {
  final String id;
  final String shiftId;
  final ShiftType shiftType;
  final String cashierId;
  final String cashierName;
  final double openingCash;
  final double roomRevenue;
  final double restaurantRevenue;
  final double transportRevenue;
  final double laundryRevenue;
  final double expenses;
  final double cashCollected;
  final double cardCollected;
  final double? actualCashCount;
  final bool isNightAudit;
  final AuditStatus status;
  final DateTime timestamp;
  final String? notes;

  const AccountingAudit({
    required this.id,
    required this.shiftId,
    required this.shiftType,
    required this.cashierId,
    required this.cashierName,
    required this.openingCash,
    required this.roomRevenue,
    required this.restaurantRevenue,
    required this.transportRevenue,
    required this.laundryRevenue,
    required this.expenses,
    required this.cashCollected,
    required this.cardCollected,
    this.actualCashCount,
    this.isNightAudit = false,
    this.status = AuditStatus.closed,
    required this.timestamp,
    this.notes,
  });

  /// Total gross revenue earned during this shift
  double get grossRevenue =>
      roomRevenue + restaurantRevenue + transportRevenue + laundryRevenue;

  /// Net income after deducting shift operating expenses
  double get netIncome => grossRevenue - expenses;

  /// Expected physical cash in drawer: opening float + cash collections - cash expenses
  double get expectedCash => openingCash + cashCollected - expenses;

  /// Cash variance / discrepancy between actual count and expected drawer cash
  double get discrepancy =>
      actualCashCount != null ? actualCashCount! - expectedCash : 0.0;

  /// Whether there is a discrepancy in the drawer cash count
  bool get hasDiscrepancy => discrepancy.abs() > 0.01;

  String localizedShiftName(String langCode) {
    if (langCode == 'ar') {
      if (isNightAudit) return 'التدقيق الليلي الإجمالي (Night Audit)';
      switch (shiftType) {
        case ShiftType.morning:
          return 'وردية صباحية (07:00 - 15:00)';
        case ShiftType.evening:
          return 'وردية مسائية (15:00 - 23:00)';
        case ShiftType.night:
          return 'وردية ليلية (23:00 - 07:00)';
      }
    } else {
      if (isNightAudit) return 'Master Night Audit & Daily Closeout';
      switch (shiftType) {
        case ShiftType.morning:
          return 'Morning Shift (07:00 - 15:00)';
        case ShiftType.evening:
          return 'Evening Shift (15:00 - 23:00)';
        case ShiftType.night:
          return 'Night Shift (23:00 - 07:00)';
      }
    }
  }

  AccountingAudit copyWith({
    String? id,
    String? shiftId,
    ShiftType? shiftType,
    String? cashierId,
    String? cashierName,
    double? openingCash,
    double? roomRevenue,
    double? restaurantRevenue,
    double? transportRevenue,
    double? laundryRevenue,
    double? expenses,
    double? cashCollected,
    double? cardCollected,
    double? actualCashCount,
    bool? isNightAudit,
    AuditStatus? status,
    DateTime? timestamp,
    String? notes,
  }) {
    return AccountingAudit(
      id: id ?? this.id,
      shiftId: shiftId ?? this.shiftId,
      shiftType: shiftType ?? this.shiftType,
      cashierId: cashierId ?? this.cashierId,
      cashierName: cashierName ?? this.cashierName,
      openingCash: openingCash ?? this.openingCash,
      roomRevenue: roomRevenue ?? this.roomRevenue,
      restaurantRevenue: restaurantRevenue ?? this.restaurantRevenue,
      transportRevenue: transportRevenue ?? this.transportRevenue,
      laundryRevenue: laundryRevenue ?? this.laundryRevenue,
      expenses: expenses ?? this.expenses,
      cashCollected: cashCollected ?? this.cashCollected,
      cardCollected: cardCollected ?? this.cardCollected,
      actualCashCount: actualCashCount ?? this.actualCashCount,
      isNightAudit: isNightAudit ?? this.isNightAudit,
      status: status ?? this.status,
      timestamp: timestamp ?? this.timestamp,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'shiftId': shiftId,
      'shiftType': shiftType.name,
      'cashierId': cashierId,
      'cashierName': cashierName,
      'openingCash': openingCash,
      'roomRevenue': roomRevenue,
      'restaurantRevenue': restaurantRevenue,
      'transportRevenue': transportRevenue,
      'laundryRevenue': laundryRevenue,
      'expenses': expenses,
      'cashCollected': cashCollected,
      'cardCollected': cardCollected,
      'actualCashCount': actualCashCount,
      'isNightAudit': isNightAudit,
      'status': status.name,
      'timestamp': timestamp.toIso8601String(),
      'notes': notes,
    };
  }

  factory AccountingAudit.fromJson(Map<String, dynamic> json) {
    return AccountingAudit(
      id: json['id'] as String,
      shiftId: json['shiftId'] as String,
      shiftType: ShiftType.values.firstWhere(
        (s) => s.name == json['shiftType'],
        orElse: () => ShiftType.morning,
      ),
      cashierId: json['cashierId'] as String,
      cashierName: json['cashierName'] as String,
      openingCash: (json['openingCash'] as num?)?.toDouble() ?? 0.0,
      roomRevenue: (json['roomRevenue'] as num?)?.toDouble() ?? 0.0,
      restaurantRevenue: (json['restaurantRevenue'] as num?)?.toDouble() ?? 0.0,
      transportRevenue: (json['transportRevenue'] as num?)?.toDouble() ?? 0.0,
      laundryRevenue: (json['laundryRevenue'] as num?)?.toDouble() ?? 0.0,
      expenses: (json['expenses'] as num?)?.toDouble() ?? 0.0,
      cashCollected: (json['cashCollected'] as num?)?.toDouble() ?? 0.0,
      cardCollected: (json['cardCollected'] as num?)?.toDouble() ?? 0.0,
      actualCashCount: (json['actualCashCount'] as num?)?.toDouble(),
      isNightAudit: json['isNightAudit'] as bool? ?? false,
      status: AuditStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => AuditStatus.closed,
      ),
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
      notes: json['notes'] as String?,
    );
  }
}
