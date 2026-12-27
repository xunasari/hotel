import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../providers/auth_provider.dart';

class ManagerAuthDialog extends StatefulWidget {
  final String actionTitle;

  const ManagerAuthDialog({
    super.key,
    required this.actionTitle,
  });

  static Future<bool> prompt(
    BuildContext context, {
    required String actionTitle,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ManagerAuthDialog(actionTitle: actionTitle),
    );
    return result ?? false;
  }

  @override
  State<ManagerAuthDialog> createState() => _ManagerAuthDialogState();
}

class _ManagerAuthDialogState extends State<ManagerAuthDialog> {
  String _enteredPin = '';
  String? _errorMessage;
  bool _isChecking = false;

  void _onDigitPressed(String digit) {
    if (_enteredPin.length < 4) {
      setState(() {
        _enteredPin += digit;
        _errorMessage = null;
      });

      if (_enteredPin.length == 4) {
        _validateAndSubmit();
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

  void _validateAndSubmit() {
    final auth = context.read<AuthProvider>();
    final loc = AppLocalizations.of(context);

    setState(() => _isChecking = true);

    if (auth.validateManagerPin(_enteredPin)) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _isChecking = false;
        _errorMessage = loc.translate('managerPinInvalid');
        _enteredPin = '';
      });
    }
  }

  void _quickFillManagerPin() {
    _enteredPin = '1111';
    _validateAndSubmit();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Security Shield Icon
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.withAlpha(30),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.admin_panel_settings_rounded,
                  color: Colors.amber,
                  size: 32,
                ),
              ),
              const SizedBox(height: 10),

              // Title
              Text(
                loc.translate('managerAuthRequired'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),

              // Action description
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.actionTitle,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.primary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),

              Text(
                loc.translate('managerAuthPrompt'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              // PIN Digits Indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final isFilled = index < _enteredPin.length;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isFilled
                          ? Colors.amber.shade700
                          : theme.dividerColor.withAlpha(60),
                      border: Border.all(
                        color: isFilled
                            ? Colors.amber.shade800
                            : theme.dividerColor,
                        width: 1.5,
                      ),
                    ),
                  );
                }),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorMessage!,
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Keypad (1 to 9, Clear, 0, Backspace)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: Column(
                  children: [
                    _buildKeypadRow(['1', '2', '3']),
                    const SizedBox(height: 8),
                    _buildKeypadRow(['4', '5', '6']),
                    const SizedBox(height: 8),
                    _buildKeypadRow(['7', '8', '9']),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildActionKey(
                          icon: Icons.clear_rounded,
                          tooltip: loc.translate('clearPin'),
                          onTap: _onClear,
                        ),
                        _buildDigitKey('0'),
                        _buildActionKey(
                          icon: Icons.backspace_outlined,
                          tooltip: loc.translate('backspace'),
                          onTap: _onBackspace,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Quick demo fill (debug/demo only) & Cancel
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (context.read<AuthProvider>().isDemoModeEnabled)
                    TextButton.icon(
                      icon: const Icon(Icons.flash_on_rounded, size: 16, color: Colors.amber),
                      label: const Text(
                        'PIN: 1111',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      onPressed: _quickFillManagerPin,
                    )
                  else
                    const SizedBox.shrink(),
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(loc.translate('cancel')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeypadRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map((d) => _buildDigitKey(d)).toList(),
    );
  }

  Widget _buildDigitKey(String digit) {
    return InkWell(
      onTap: _isChecking ? null : () => _onDigitPressed(digit),
      borderRadius: BorderRadius.circular(30),
      child: Container(
        width: 60,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(120),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          digit,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildActionKey({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 60,
        height: 48,
        alignment: Alignment.center,
        child: Icon(icon, size: 20, color: Colors.grey),
      ),
    );
  }
}
