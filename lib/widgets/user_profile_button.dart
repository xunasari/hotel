import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../providers/auth_provider.dart';
import 'auth_switch_user_dialog.dart';

class UserProfileButton extends StatelessWidget {
  final bool isCompact;

  const UserProfileButton({
    super.key,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final loc = AppLocalizations.of(context);
    final user = auth.currentUser;
    final langCode = loc.locale.languageCode;
    final isLocked = !auth.isAuthenticated;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compactMode = isCompact || screenWidth < 1100;

    return Tooltip(
      message: isLocked
          ? loc.translate('terminalLocked')
          : '${loc.translate('staffProfile')}: ${user.localizedName(langCode)} (${user.localizedRole(langCode)})',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => AuthSwitchUserDialog.show(context),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          padding: EdgeInsets.symmetric(
            horizontal: compactMode ? 8 : 10,
            vertical: 2,
          ),
          decoration: BoxDecoration(
            color: isLocked
                ? Colors.red.withAlpha(30)
                : user.badgeColor.withAlpha(25),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isLocked
                  ? Colors.redAccent
                  : user.badgeColor.withAlpha(120),
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLocked)
                const Icon(Icons.lock_rounded, size: 16, color: Colors.redAccent)
              else
                CircleAvatar(
                  radius: 10,
                  backgroundColor: user.badgeColor,
                  foregroundColor: Colors.white,
                  child: Text(
                    user.avatarInitials ?? user.displayName[0],
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                ),
              const SizedBox(width: 6),
              if (!compactMode) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isLocked ? loc.translate('lockTerminal') : user.localizedName(langCode),
                        style: TextStyle(
                          fontSize: 10.5,
                          height: 1.1,
                          fontWeight: FontWeight.bold,
                          color: isLocked ? Colors.redAccent : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        isLocked ? loc.translate('unlock') : user.localizedRole(langCode),
                        style: TextStyle(
                          fontSize: 9,
                          height: 1.1,
                          fontWeight: FontWeight.w500,
                          color: isLocked ? Colors.redAccent : user.badgeColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Icon(
                Icons.swap_horiz_rounded,
                size: 14,
                color: isLocked ? Colors.redAccent : user.badgeColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
