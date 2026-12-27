import 'package:flutter/material.dart';

enum UserRole {
  owner,
  receptionist,
  cashier,
  kitchen,
}

enum AppPermission {
  viewDashboard,
  manageRooms,
  deleteRoom,
  resetDatabase,
  checkInGuest,
  checkOutGuest,
  reserveRoom,
  orderFoodAndServices,
  bookTransportation,
  viewFolios,
  settlePayments,
  applyDiscounts,
  overrideSeasonalPricing,
  manageCampaigns,
  modifyBilledOrders,
  viewExecutiveDashboard,
  reconcileDrawer,
  runNightAudit,
  recordExpense,
  deleteExpense,
  accessKds,
  updateKdsStatus,
}

class AppUser {
  final String id;
  final String username;
  final String displayName;
  final String displayNameAr;
  final UserRole role;
  final String pin; // 4-digit PIN for quick terminal authentication
  final String? avatarInitials;
  final Color badgeColor;

  const AppUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.displayNameAr,
    required this.role,
    required this.pin,
    this.avatarInitials,
    this.badgeColor = const Color(0xFF1E3A8A),
  });

  String localizedName(String languageCode) {
    return languageCode == 'ar' ? displayNameAr : displayName;
  }

  String localizedRole(String languageCode) {
    switch (role) {
      case UserRole.owner:
        return languageCode == 'ar' ? 'المدير العام / المالك' : 'General Manager / Owner';
      case UserRole.receptionist:
        return languageCode == 'ar' ? 'موظف الاستقبال' : 'Front Desk Receptionist';
      case UserRole.cashier:
        return languageCode == 'ar' ? 'أمين الصندوق / المحاسب' : 'Cashier & Accountant';
      case UserRole.kitchen:
        return languageCode == 'ar' ? 'شيف / طاقم المطبخ' : 'Kitchen Chef & Staff';
    }
  }

  IconData get roleIcon {
    switch (role) {
      case UserRole.owner:
        return Icons.workspace_premium_rounded;
      case UserRole.receptionist:
        return Icons.badge_rounded;
      case UserRole.cashier:
        return Icons.point_of_sale_rounded;
      case UserRole.kitchen:
        return Icons.restaurant_rounded;
    }
  }

  bool get isOwner => role == UserRole.owner;
  bool get isReceptionist => role == UserRole.receptionist;
  bool get isCashier => role == UserRole.cashier;
  bool get isKitchen => role == UserRole.kitchen;

  /// Check whether this user has a specific permission
  bool hasPermission(AppPermission permission) {
    // Owner has unrestricted access to everything
    if (role == UserRole.owner) return true;

    switch (permission) {
      case AppPermission.viewDashboard:
        return role != UserRole.kitchen;

      case AppPermission.manageRooms:
      case AppPermission.deleteRoom:
      case AppPermission.resetDatabase:
      case AppPermission.overrideSeasonalPricing:
      case AppPermission.manageCampaigns:
      case AppPermission.modifyBilledOrders:
      case AppPermission.deleteExpense:
        // Exclusive to General Manager / Owner
        return role == UserRole.owner;

      case AppPermission.checkInGuest:
      case AppPermission.reserveRoom:
      case AppPermission.bookTransportation:
        return role == UserRole.receptionist || role == UserRole.owner;

      case AppPermission.checkOutGuest:
        return role == UserRole.receptionist ||
            role == UserRole.cashier ||
            role == UserRole.owner;

      case AppPermission.orderFoodAndServices:
      case AppPermission.viewFolios:
        return role == UserRole.receptionist ||
            role == UserRole.cashier ||
            role == UserRole.owner;

      case AppPermission.settlePayments:
      case AppPermission.applyDiscounts:
      case AppPermission.reconcileDrawer:
      case AppPermission.recordExpense:
        return role == UserRole.cashier || role == UserRole.owner;

      case AppPermission.viewExecutiveDashboard:
        return role == UserRole.owner || role == UserRole.cashier;

      case AppPermission.runNightAudit:
        // By default, Night Audit closeout is owner-restricted (or cashier with manager override)
        return role == UserRole.owner;

      case AppPermission.accessKds:
        return true; // All staff can inspect kitchen status

      case AppPermission.updateKdsStatus:
        return role == UserRole.kitchen || role == UserRole.owner;
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'displayName': displayName,
        'displayNameAr': displayNameAr,
        'role': role.name,
        'pin': pin,
        'avatarInitials': avatarInitials,
        'badgeColor': badgeColor.toARGB32(),
      };

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      username: json['username'] as String,
      displayName: json['displayName'] as String,
      displayNameAr: json['displayNameAr'] as String,
      role: UserRole.values.firstWhere(
        (r) => r.name == json['role'],
        orElse: () => UserRole.receptionist,
      ),
      pin: json['pin'] as String,
      avatarInitials: json['avatarInitials'] as String?,
      badgeColor: Color(json['badgeColor'] as int? ?? 0xFF1E3A8A),
    );
  }

  AppUser copyWith({
    String? id,
    String? username,
    String? displayName,
    String? displayNameAr,
    UserRole? role,
    String? pin,
    String? avatarInitials,
    Color? badgeColor,
  }) {
    return AppUser(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      displayNameAr: displayNameAr ?? this.displayNameAr,
      role: role ?? this.role,
      pin: pin ?? this.pin,
      avatarInitials: avatarInitials ?? this.avatarInitials,
      badgeColor: badgeColor ?? this.badgeColor,
    );
  }

  /// Default seed user profiles for Karbala Grand Oasis Hotel
  static List<AppUser> get defaultUsers => const [
        AppUser(
          id: 'usr_owner_01',
          username: 'gm_murtadha',
          displayName: 'Sayyid Murtadha (General Manager)',
          displayNameAr: 'السيد مرتضى الحسيني (المدير العام)',
          role: UserRole.owner,
          pin: '1111',
          avatarInitials: 'SM',
          badgeColor: Color(0xFFD97706), // Gold / Amber
        ),
        AppUser(
          id: 'usr_rec_01',
          username: 'rec_ahmad',
          displayName: 'Ahmad Al-Khafaji (Reception Lead)',
          displayNameAr: 'أحمد الخفاجي (مسؤول الاستقبال)',
          role: UserRole.receptionist,
          pin: '2222',
          avatarInitials: 'AK',
          badgeColor: Color(0xFF2563EB), // Blue
        ),
        AppUser(
          id: 'usr_rec_02',
          username: 'rec_sarah',
          displayName: 'Sarah Al-Asadi (Front Desk)',
          displayNameAr: 'سارة الأسدي (موظفة استقبال)',
          role: UserRole.receptionist,
          pin: '2223',
          avatarInitials: 'SA',
          badgeColor: Color(0xFF0284C7), // Sky Blue
        ),
        AppUser(
          id: 'usr_cashier_01',
          username: 'cash_mustafa',
          displayName: 'Mustafa Al-Bayati (Head Cashier)',
          displayNameAr: 'مصطفى البياتي (أمين الصندوق)',
          role: UserRole.cashier,
          pin: '3333',
          avatarInitials: 'MB',
          badgeColor: Color(0xFF059669), // Emerald Green
        ),
        AppUser(
          id: 'usr_kitchen_01',
          username: 'chef_haidar',
          displayName: 'Chef Haidar (Executive Chef)',
          displayNameAr: 'الشيف حيدر (رئيس الطهاة)',
          role: UserRole.kitchen,
          pin: '4444',
          avatarInitials: 'CH',
          badgeColor: Color(0xFFEA580C), // Orange Red
        ),
      ];
}
