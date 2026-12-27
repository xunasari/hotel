import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_user.dart';

class AuthProvider extends ChangeNotifier {
  static const String _activeUserKey = 'hotel_active_user_id_v1';
  static const String _authenticatedKey = 'hotel_is_authenticated_v1';

  /// Demo mode is enabled automatically only in debug/test builds (`kDebugMode`).
  /// Release/production builds start locked and hide demo PIN helpers.
  static const bool defaultDemoMode = kDebugMode;

  final bool _enableDemoMode;
  final List<AppUser> _users = List.from(AppUser.defaultUsers);
  late AppUser _currentUser;
  late bool _isAuthenticated;
  bool _isLoading = true;

  AuthProvider({bool? enableDemoMode})
      : _enableDemoMode = enableDemoMode ?? defaultDemoMode {
    _isAuthenticated = _enableDemoMode;
    _currentUser = _enableDemoMode
        ? _users.first // Debug/demo convenience: General Manager
        : _users.firstWhere(
            (u) => u.isReceptionist,
            orElse: () => _users.first,
          );
    _loadSession();
  }

  // Getters
  bool get isDemoModeEnabled => _enableDemoMode;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _isAuthenticated;
  AppUser get currentUser => _currentUser;
  List<AppUser> get allUsers => List.unmodifiable(_users);

  // Role shortcuts
  bool get isOwner => _currentUser.isOwner;
  bool get isReceptionist => _currentUser.isReceptionist;
  bool get isCashier => _currentUser.isCashier;
  bool get isKitchen => _currentUser.isKitchen;

  /// Check if the currently authenticated user possesses a specific permission
  bool hasPermission(AppPermission permission) {
    if (!_isAuthenticated) return false;
    return _currentUser.hasPermission(permission);
  }

  /// Initialize user session from storage
  Future<void> _loadSession() async {
    _isLoading = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUserId = prefs.getString(_activeUserKey);
      final savedAuth = prefs.getBool(_authenticatedKey);

      if (savedUserId != null) {
        final match = _users.firstWhere(
          (u) => u.id == savedUserId,
          orElse: () => _users.first,
        );
        _currentUser = match;
      }
      if (savedAuth != null) {
        _isAuthenticated = savedAuth;
      }
    } catch (e) {
      debugPrint('Error loading auth session: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Authenticate with 4-digit PIN for a specified user
  Future<bool> loginWithPin(String userId, String pin) async {
    final user = _users.firstWhere(
      (u) => u.id == userId,
      orElse: () => _currentUser,
    );

    if (user.pin == pin.trim()) {
      _currentUser = user;
      _isAuthenticated = true;
      await _saveSession();
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Quick profile switch for staff handover (requires PIN validation)
  Future<bool> switchUserWithPin(AppUser newUser, String pin) async {
    return loginWithPin(newUser.id, pin);
  }

  /// Quick profile switch without PIN (available only in debug/demo mode)
  Future<bool> switchUserImmediate(AppUser newUser) async {
    if (!_enableDemoMode) return false;
    _currentUser = newUser;
    _isAuthenticated = true;
    await _saveSession();
    notifyListeners();
    return true;
  }

  /// Verify if an entered PIN matches ANY user with the `owner` role (manager authorization override)
  bool validateManagerPin(String pin) {
    final trimmed = pin.trim();
    return _users.any((u) => u.isOwner && u.pin == trimmed);
  }

  /// Log out current user (locks terminal)
  Future<void> logout() async {
    _isAuthenticated = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_authenticatedKey, false);
    notifyListeners();
  }

  /// Save session state to SharedPreferences
  Future<void> _saveSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeUserKey, _currentUser.id);
      await prefs.setBool(_authenticatedKey, _isAuthenticated);
    } catch (e) {
      debugPrint('Error saving auth session: $e');
    }
  }
}
