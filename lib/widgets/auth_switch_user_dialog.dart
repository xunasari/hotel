import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/app_user.dart';
import '../providers/auth_provider.dart';

class AuthSwitchUserDialog extends StatefulWidget {
  const AuthSwitchUserDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      builder: (_) => const AuthSwitchUserDialog(),
    );
  }

  @override
  State<AuthSwitchUserDialog> createState() => _AuthSwitchUserDialogState();
}

class _AuthSwitchUserDialogState extends State<AuthSwitchUserDialog> {
  AppUser? _selectedUser;
  String _enteredPin = '';
  String? _errorMessage;
  bool _showPermissionsInfo = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _selectedUser = auth.currentUser;
  }

  void _onDigitPressed(String digit) {
    if (_enteredPin.length < 4) {
      setState(() {
        _enteredPin += digit;
        _errorMessage = null;
      });

      if (_enteredPin.length == 4) {
        _submitPin();
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
        _errorMessage = null;
      });
    }
  }

  void _onClear() {
    setState(() {
      _enteredPin = '';
      _errorMessage = null;
    });
  }

  Future<void> _submitPin() async {
    if (_selectedUser == null) return;
    final auth = context.read<AuthProvider>();
    final loc = AppLocalizations.of(context);

    final success = await auth.loginWithPin(_selectedUser!.id, _enteredPin);
    if (success) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(_selectedUser!.roleIcon, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${loc.translate('loginSuccess')}: ${_selectedUser!.localizedName(loc.locale.languageCode)} (${_selectedUser!.localizedRole(loc.locale.languageCode)})',
                  ),
                ),
              ],
            ),
            backgroundColor: _selectedUser!.badgeColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else {
      setState(() {
        _errorMessage = loc.translate('pinIncorrect');
        _enteredPin = '';
      });
    }
  }

  void _quickFillUserPin() {
    if (_selectedUser != null) {
      setState(() {
        _enteredPin = _selectedUser!.pin;
      });
      _submitPin();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final langCode = loc.locale.languageCode;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withAlpha(25),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.manage_accounts_rounded,
                          color: theme.colorScheme.primary,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('staffProfile'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            loc.translate('staffHandover'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 14),

              // Content Area: Split into Staff List on left, PIN Pad on right (or stacked on mobile)
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 540;

                    if (isWide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left: Staff Profiles List
                          Expanded(
                            flex: 5,
                            child: _buildStaffList(auth, langCode),
                          ),
                          const SizedBox(width: 16),
                          const VerticalDivider(width: 1),
                          const SizedBox(width: 16),

                          // Right: PIN Keypad & Permissions
                          Expanded(
                            flex: 5,
                            child: _buildPinPadSection(loc, theme, langCode),
                          ),
                        ],
                      );
                    } else {
                      // Stacked for narrow dialogs
                      return SingleChildScrollView(
                        child: Column(
                          children: [
                            _buildStaffList(auth, langCode),
                            const Divider(height: 24),
                            _buildPinPadSection(loc, theme, langCode),
                          ],
                        ),
                      );
                    }
                  },
                ),
              ),

              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),

              // Footer: Quick Demo Hint (debug/demo only) & Terminal Lock Button
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (auth.isDemoModeEnabled)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.info_outline, size: 14, color: Colors.grey),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              loc.translate('quickPinDemoHint'),
                              style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Colors.redAccent),
                    ),
                    icon: const Icon(Icons.lock_outline_rounded, size: 14),
                    label: Text(
                      loc.translate('lockTerminal'),
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () {
                      auth.logout();
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(loc.translate('terminalLocked')),
                          backgroundColor: Colors.blueGrey.shade800,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStaffList(AuthProvider auth, String langCode) {
    final activeUser = auth.currentUser;

    return ListView.builder(
      shrinkWrap: true,
      itemCount: auth.allUsers.length,
      itemBuilder: (context, index) {
        final user = auth.allUsers[index];
        final isSelected = _selectedUser?.id == user.id;
        final isActive = activeUser.id == user.id;

        return Card(
          elevation: isSelected ? 2 : 0,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: isSelected ? user.badgeColor : Colors.grey.withAlpha(40),
              width: isSelected ? 2 : 1,
            ),
          ),
          color: isSelected
              ? user.badgeColor.withAlpha(20)
              : Theme.of(context).cardColor,
          child: ListTile(
            dense: true,
            leading: CircleAvatar(
              backgroundColor: user.badgeColor,
              foregroundColor: Colors.white,
              child: Text(
                user.avatarInitials ?? user.displayName[0],
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    user.localizedName(langCode),
                    style: TextStyle(
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isActive)
                  Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.green.withAlpha(30),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'ACTIVE',
                      style: TextStyle(
                        color: Colors.green,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            subtitle: Row(
              children: [
                Icon(user.roleIcon, size: 12, color: user.badgeColor),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    user.localizedRole(langCode),
                    style: TextStyle(
                      fontSize: 11,
                      color: user.badgeColor,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            trailing: isSelected
                ? Icon(Icons.check_circle_rounded, color: user.badgeColor, size: 18)
                : const Icon(Icons.chevron_right_rounded, size: 18, color: Colors.grey),
            onTap: () {
              setState(() {
                _selectedUser = user;
                _enteredPin = '';
                _errorMessage = null;
              });
            },
          ),
        );
      },
    );
  }

  Widget _buildPinPadSection(
    AppLocalizations loc,
    ThemeData theme,
    String langCode,
  ) {
    if (_selectedUser == null) {
      return const Center(child: Text('Select staff member'));
    }

    return SingleChildScrollView(
      child: Column(
        children: [
          // Selected user banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: _selectedUser!.badgeColor.withAlpha(20),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _selectedUser!.badgeColor.withAlpha(60),
              ),
            ),
            child: Row(
              children: [
                Icon(_selectedUser!.roleIcon, color: _selectedUser!.badgeColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedUser!.localizedName(langCode),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        _selectedUser!.localizedRole(langCode),
                        style: TextStyle(
                          fontSize: 11,
                          color: _selectedUser!.badgeColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: loc.translate('rolePermissions'),
                  icon: Icon(
                    _showPermissionsInfo ? Icons.info : Icons.info_outline,
                    size: 18,
                    color: _selectedUser!.badgeColor,
                  ),
                  onPressed: () {
                    setState(() => _showPermissionsInfo = !_showPermissionsInfo);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Collapsible Permissions Details
          if (_showPermissionsInfo) ...[
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withAlpha(100),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.translate('rolePermissions'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                  const SizedBox(height: 6),
                  _buildPermRow('Dashboard & Rooms View', _selectedUser!.hasPermission(AppPermission.viewDashboard)),
                  _buildPermRow('Check-in & Reservations', _selectedUser!.hasPermission(AppPermission.checkInGuest)),
                  _buildPermRow('Payments & Folios', _selectedUser!.hasPermission(AppPermission.settlePayments)),
                  _buildPermRow('Drawer Reconciliation', _selectedUser!.hasPermission(AppPermission.reconcileDrawer)),
                  _buildPermRow('Executive Financials', _selectedUser!.hasPermission(AppPermission.viewExecutiveDashboard)),
                  _buildPermRow('Night Audit Closeout', _selectedUser!.hasPermission(AppPermission.runNightAudit)),
                  _buildPermRow('Room / Expense Deletion', _selectedUser!.hasPermission(AppPermission.deleteExpense)),
                ],
              ),
            ),
          ],

          Text(
            loc.translate('enterPin'),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),

          // 4-Digit Circle Indicators
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, (index) {
              final isFilled = index < _enteredPin.length;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isFilled
                      ? _selectedUser!.badgeColor
                      : theme.dividerColor.withAlpha(50),
                  border: Border.all(
                    color: isFilled
                        ? _selectedUser!.badgeColor
                        : theme.dividerColor,
                    width: 1.5,
                  ),
                ),
              );
            }),
          ),

          if (_errorMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              _errorMessage!,
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],

          const SizedBox(height: 10),

          // Keypad (Compact 3x4)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: Column(
              children: [
                _buildPinRow(['1', '2', '3']),
                const SizedBox(height: 6),
                _buildPinRow(['4', '5', '6']),
                const SizedBox(height: 6),
                _buildPinRow(['7', '8', '9']),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildPinAction(
                      icon: Icons.clear_rounded,
                      tooltip: loc.translate('clearPin'),
                      onTap: _onClear,
                    ),
                    _buildPinDigit('0'),
                    _buildPinAction(
                      icon: Icons.backspace_outlined,
                      tooltip: loc.translate('backspace'),
                      onTap: _onBackspace,
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Quick fill button for debug/demo testing only
          if (context.read<AuthProvider>().isDemoModeEnabled)
            TextButton.icon(
              icon: Icon(Icons.flash_on_rounded, size: 14, color: _selectedUser!.badgeColor),
              label: Text(
                'Quick Auth (PIN: ${_selectedUser!.pin})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: _selectedUser!.badgeColor,
                ),
              ),
              onPressed: _quickFillUserPin,
            ),
        ],
      ),
    );
  }

  Widget _buildPermRow(String label, bool allowed) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Icon(
            allowed ? Icons.check_circle_rounded : Icons.cancel_rounded,
            size: 13,
            color: allowed ? Colors.green : Colors.grey,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: allowed ? null : Colors.grey,
              decoration: allowed ? null : TextDecoration.lineThrough,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPinRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map((d) => _buildPinDigit(d)).toList(),
    );
  }

  Widget _buildPinDigit(String digit) {
    return InkWell(
      onTap: () => _onDigitPressed(digit),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 50,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(100),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          digit,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildPinAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 50,
        height: 40,
        alignment: Alignment.center,
        child: Icon(icon, size: 18, color: Colors.grey),
      ),
    );
  }
}
