class TransportationTrip {
  final String id;
  final String roomNumber;
  final String guestName;
  final String driverName;
  final String vehiclePlate;
  final String route;
  final String? routeAr;
  final double cost;
  final bool paidByRoom;
  final DateTime timestamp;
  final String? notes;

  const TransportationTrip({
    required this.id,
    required this.roomNumber,
    required this.guestName,
    required this.driverName,
    required this.vehiclePlate,
    required this.route,
    this.routeAr,
    required this.cost,
    this.paidByRoom = true,
    required this.timestamp,
    this.notes,
  });

  String localizedRoute(String langCode) {
    if (langCode == 'ar' && routeAr != null && routeAr!.trim().isNotEmpty) {
      return routeAr!;
    }
    return route;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'roomNumber': roomNumber,
      'guestName': guestName,
      'driverName': driverName,
      'vehiclePlate': vehiclePlate,
      'route': route,
      'routeAr': routeAr,
      'cost': cost,
      'paidByRoom': paidByRoom,
      'timestamp': timestamp.toIso8601String(),
      'notes': notes,
    };
  }

  factory TransportationTrip.fromJson(Map<String, dynamic> json) {
    return TransportationTrip(
      id: json['id'] as String,
      roomNumber: json['roomNumber'] as String,
      guestName: json['guestName'] as String,
      driverName: json['driverName'] as String,
      vehiclePlate: json['vehiclePlate'] as String? ?? 'KRB-7788',
      route: json['route'] as String,
      routeAr: json['routeAr'] as String?,
      cost: (json['cost'] as num).toDouble(),
      paidByRoom: json['paidByRoom'] as bool? ?? true,
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
      notes: json['notes'] as String?,
    );
  }
}
