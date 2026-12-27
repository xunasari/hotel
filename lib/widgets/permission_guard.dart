import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/app_user.dart';
import '../providers/auth_provider.dart';
import 'manager_auth_dialog.dart';

enum GuardBehavior {
  hide,
  disable,
}

class PermissionGuard extends StatelessWidget {
  final AppPermission permission;
  final Widget child;
  final Widget? fallback;
  final GuardBehavior behavior;

  const PermissionGuard({
    super.key,
    required this.permission,
    required this.child,
    this.fallback,
    this.behavior = GuardBehavior.hide,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final hasPerm = auth.hasPermission(permission);

    if (hasPerm) {
      return child;
    }

    if (fallback != null) {
      return fallback!;
    }

    if (behavior == GuardBehavior.disable) {
      return Opacity(
        opacity: 0.45,
        child: AbsorbPointer(
          absorbing: true,
          child: child,
        ),
      );
    }

    return const SizedBox.shrink();
  }

  /// Helper to check permission imperatively in event handlers.
  /// If unauthorized, displays an Access Denied message or offers Manager PIN authorization.
  static Future<bool> verifyOrPromptManager(
    BuildContext context, {
    required AppPermission permission,
    required String actionTitle,
  }) async {
    final auth = context.read<AuthProvider>();
    final loc = AppLocalizations.of(context);

    if (auth.hasPermission(permission)) {
      return true;
    }

    // Attempt Manager Override
    final authorized = await ManagerAuthDialog.prompt(
      context,
      actionTitle: actionTitle,
    );

    if (authorized && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.verified_user_rounded, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${loc.translate('actionAuthorized')}: $actionTitle',
                ),
              ),
            ],
          ),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return true;
    }

    return false;
  }
}
