import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/app_user.dart';
import '../models/folio.dart';
import '../providers/auth_provider.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';
import 'permission_guard.dart';

/// Interactive modal for step-based Manager Discount & Extra Charges Sliders (5% - 100% in 5% increments)
class ManagerAdjustmentSliderDialog extends StatefulWidget {
  final Folio folio;

  const ManagerAdjustmentSliderDialog({
    super.key,
    required this.folio,
  });

  /// Static helper that validates Manager / Owner authorization before presenting
  static Future<bool?> show(
    BuildContext context, {
    required Folio folio,
  }) async {
    final loc = AppLocalizations.of(context);
    final authorized = await PermissionGuard.verifyOrPromptManager(
      context,
      permission: AppPermission.applyDiscounts,
      actionTitle: loc.translate('managerDiscountAndCharges'),
    );

    if (!authorized || !context.mounted) return null;

    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => ManagerAdjustmentSliderDialog(folio: folio),
    );
  }

  @override
  State<ManagerAdjustmentSliderDialog> createState() => _ManagerAdjustmentSliderDialogState();
}

class _ManagerAdjustmentSliderDialogState extends State<ManagerAdjustmentSliderDialog> {
  late bool _discountEnabled;
  late double _discountPercentage;

  late bool _extraChargeEnabled;
  late double _extraChargePercentage;
  late TextEditingController _reasonController;

  bool _isSaving = false;

  // Preset stepped percentage buttons (5% increments)
  static const List<double> _discountPresets = [5.0, 10.0, 15.0, 20.0, 25.0, 50.0, 100.0];
  static const List<double> _extraChargePresets = [5.0, 10.0, 15.0, 20.0, 25.0, 50.0];

  @override
  void initState() {
    super.initState();
    final f = widget.folio;

    _discountEnabled = true;
    _discountPercentage = f.discountPercentage > 0
        ? f.discountPercentage.clamp(5.0, 100.0)
        : (f.discountAmount > 0 && f.subtotal > 0
            ? ((f.discountAmount / f.subtotal) * 100).roundToDouble().clamp(5.0, 100.0)
            : 10.0);
    // Snap to nearest 5% increment
    _discountPercentage = (_discountPercentage / 5.0).round() * 5.0;
    if (_discountPercentage < 5.0) _discountPercentage = 5.0;
    if (_discountPercentage > 100.0) _discountPercentage = 100.0;

    _extraChargeEnabled = f.extraChargePercentage > 0;
    _extraChargePercentage = f.extraChargePercentage > 0
        ? f.extraChargePercentage.clamp(5.0, 100.0)
        : 10.0;
    _extraChargePercentage = (_extraChargePercentage / 5.0).round() * 5.0;
    if (_extraChargePercentage < 5.0) _extraChargePercentage = 5.0;
    if (_extraChargePercentage > 100.0) _extraChargePercentage = 100.0;

    _reasonController = TextEditingController(text: f.extraChargeReason ?? '');
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  // --- Real-time Financial Calculations (delegated directly to Folio model) ---
  Folio get _previewFolio => widget.folio.copyWith(
        discountPercentage: _discountEnabled ? _discountPercentage : 0.0,
        extraChargePercentage: _extraChargeEnabled ? _extraChargePercentage : 0.0,
      );

  double get _baseCharges => widget.folio.baseCharges;

  double get _calculatedExtraChargeAmount => _previewFolio.manualExtraChargeAmount;

  double get _campaignSurchargeAmount => _previewFolio.campaignSurchargeAmount;

  double get _currentSubtotal => _previewFolio.subtotal;

  double get _calculatedManualDiscountAmount {
    if (!_discountEnabled) return 0.0;
    return (_baseCharges + _calculatedExtraChargeAmount) * (_discountPercentage / 100.0);
  }

  double get _campaignDiscountAmount => _previewFolio.campaignDiscountAmount;

  double get _currentTaxAmount => _previewFolio.taxAmount;

  double get _currentServiceChargeAmount => _previewFolio.serviceChargeAmount;

  double get _calculatedGrandTotal => _previewFolio.grandTotal;

  double get _calculatedBalanceDue => _previewFolio.balanceDue;

  Future<void> _handleSave() async {
    setState(() => _isSaving = true);
    final provider = context.read<HotelProvider>();
    final loc = AppLocalizations.of(context);

    final finalDiscountPct = _discountEnabled ? _discountPercentage : 0.0;
    final finalExtraPct = _extraChargeEnabled ? _extraChargePercentage : 0.0;
    final reason = _extraChargeEnabled && _reasonController.text.trim().isNotEmpty
        ? _reasonController.text.trim()
        : null;

    final success = await provider.updateFolioManagerAdjustments(
      folioId: widget.folio.id,
      discountPercentage: finalDiscountPct,
      extraChargePercentage: finalExtraPct,
      extraChargeReason: reason,
    );

    if (mounted) {
      setState(() => _isSaving = false);
      if (success) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green.shade700,
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${loc.translate('adjustmentsSavedSuccess')} • ${loc.translate('totalDue')}: ${loc.formatCurrency(_calculatedGrandTotal)}',
                  ),
                ),
              ],
            ),
          ),
        );
      }
    }
  }

  void _handleReset() {
    setState(() {
      _discountEnabled = false;
      _discountPercentage = 10.0;
      _extraChargeEnabled = false;
      _extraChargePercentage = 10.0;
      _reasonController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    final currentUser = auth.currentUser;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 860),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.accentGold.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.accentGold.withValues(alpha: 0.5)),
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            color: AppTheme.accentGold,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loc.translate('managerDiscountAndCharges'),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${loc.translate('room')} ${widget.folio.roomNumber} • ${widget.folio.guestName}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Manager Financial Governance Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_user_rounded, color: Colors.amber, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${loc.translate('managerGovernanceActive')}: ${currentUser.displayName} (${currentUser.localizedRole(loc.locale.languageCode)})',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Scrollable Sliders & Form Content
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Real-time Live Folio Calculation Preview Card
                      _buildLivePreviewCard(context, loc, isDark),
                      const SizedBox(height: 20),

                      // SLIDER 1: Manual Manager Discount (5% - 100%)
                      _buildDiscountSliderSection(context, loc, isDark),
                      const SizedBox(height: 20),

                      // SLIDER 2: Manual Extra Charges (5% - 100%)
                      _buildExtraChargesSliderSection(context, loc, isDark),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),

              const Divider(height: 24),

              // Footer Actions
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(loc.translate('resetAdjustments')),
                    onPressed: _isSaving ? null : _handleReset,
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton(
                        onPressed: _isSaving ? null : () => Navigator.pop(context),
                        child: Text(loc.translate('cancel')),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.primaryNavy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                        icon: _isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded, size: 18),
                        label: Text(loc.translate('applyAndSaveAdjustments')),
                        onPressed: _isSaving ? null : _handleSave,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // LIVE CALCULATION PREVIEW CARD
  // ===========================================================================
  Widget _buildLivePreviewCard(BuildContext context, AppLocalizations loc, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.accentGold.withValues(alpha: 0.4),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.calculate_rounded, color: AppTheme.accentGold, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    loc.translate('liveFolioPreview'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.accentGold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  loc.translate('grandTotal'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.accentGold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Base Subtotal Line
          _previewRow(
            title: loc.translate('subtotalBeforeAdjustments'),
            value: loc.formatCurrency(_baseCharges),
            isDark: isDark,
          ),

          // Manual Extra Charge Line (if enabled)
          if (_extraChargeEnabled && _calculatedExtraChargeAmount > 0) ...[
            const SizedBox(height: 6),
            _previewRow(
              title: '${loc.translate('extraChargesTitle')} (+${_extraChargePercentage.toInt()}%)',
              value: '+${loc.formatCurrency(_calculatedExtraChargeAmount)}',
              isDark: isDark,
              highlightColor: Colors.deepOrange,
            ),
          ],

          // Active Global Campaign Surcharge Line (if any)
          if (_campaignSurchargeAmount > 0) ...[
            const SizedBox(height: 6),
            _previewRow(
              title: loc.translate('campaignSurcharge'),
              value: '+${loc.formatCurrency(_campaignSurchargeAmount)}',
              isDark: isDark,
              highlightColor: Colors.deepOrange,
            ),
          ],

          // Adjusted Subtotal
          if ((_extraChargeEnabled && _calculatedExtraChargeAmount > 0) ||
              _campaignSurchargeAmount > 0) ...[
            const SizedBox(height: 6),
            _previewRow(
              title: loc.translate('adjustedSubtotal'),
              value: loc.formatCurrency(_currentSubtotal),
              isDark: isDark,
              isBold: true,
            ),
          ],

          // Manager Discount Line (if enabled)
          if (_discountEnabled && _calculatedManualDiscountAmount > 0) ...[
            const SizedBox(height: 6),
            _previewRow(
              title: '${loc.translate('managerDiscountTitle')} (-${_discountPercentage.toInt()}%)',
              value: '-${loc.formatCurrency(_calculatedManualDiscountAmount)}',
              isDark: isDark,
              highlightColor: Colors.green.shade700,
            ),
          ],

          // Active Global Campaign Discount Line (if any)
          if (_campaignDiscountAmount > 0) ...[
            const SizedBox(height: 6),
            _previewRow(
              title: loc.translate('campaignDiscount'),
              value: '-${loc.formatCurrency(_campaignDiscountAmount)}',
              isDark: isDark,
              highlightColor: Colors.green.shade700,
            ),
          ],

          // Taxes & Service Charge
          const SizedBox(height: 6),
          _previewRow(
            title: loc.translate('taxAndService'),
            value: '+${loc.formatCurrency(_currentTaxAmount + _currentServiceChargeAmount)}',
            isDark: isDark,
          ),

          const Divider(height: 18),

          // Grand Total & Balance Due
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.translate('totalDue'),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    loc.formatCurrency(_calculatedGrandTotal),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.accentGold,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    loc.translate('balanceDue'),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    loc.formatCurrency(_calculatedBalanceDue),
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: _calculatedBalanceDue <= 0.01
                          ? Colors.green.shade700
                          : Colors.red.shade700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _previewRow({
    required String title,
    required String value,
    required bool isDark,
    Color? highlightColor,
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: highlightColor ?? (isDark ? Colors.grey.shade300 : Colors.grey.shade700),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: isBold || highlightColor != null ? FontWeight.bold : FontWeight.w600,
            color: highlightColor ?? (isDark ? Colors.white : Colors.black87),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // SLIDER 1: MANUAL MANAGER DISCOUNT (5% TO 100% IN 5% INCREMENTS)
  // ===========================================================================
  Widget _buildDiscountSliderSection(BuildContext context, AppLocalizations loc, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _discountEnabled
              ? Colors.green.withValues(alpha: 0.6)
              : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          width: _discountEnabled ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Switch Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.discount_rounded, color: Colors.green, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('managerDiscountTitle'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            loc.translate('managerDiscountSubtitle'),
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: _discountEnabled,
                activeThumbColor: Colors.white,
                activeTrackColor: Colors.green,
                onChanged: (val) => setState(() => _discountEnabled = val),
              ),
            ],
          ),

          if (_discountEnabled) ...[
            const SizedBox(height: 14),

            // Callout banner with large percentage & dollar amount
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green.withValues(alpha: 0.25)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${loc.translate('managerDiscountPercent')}: ${_discountPercentage.toInt()}%',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
                  Text(
                    '-${loc.formatCurrency(_calculatedManualDiscountAmount)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.green.shade800,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Step-based Percentage Slider (5% to 100%, 19 divisions -> exactly 5% steps)
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: Colors.green,
                inactiveTrackColor: Colors.green.withValues(alpha: 0.2),
                thumbColor: Colors.green,
                overlayColor: Colors.green.withValues(alpha: 0.15),
                valueIndicatorColor: Colors.green.shade800,
                valueIndicatorTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              child: Slider(
                value: _discountPercentage,
                min: 5.0,
                max: 100.0,
                divisions: 19,
                label: '${_discountPercentage.toInt()}%',
                onChanged: (val) {
                  setState(() {
                    _discountPercentage = (val / 5.0).round() * 5.0;
                  });
                },
              ),
            ),

            // Quick Preset Buttons (5%, 10%, 15%, 20%, 25%, 50%, 100%)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: _discountPresets.map((pct) {
                  final isSelected = (_discountPercentage - pct).abs() < 0.1;
                  return ChoiceChip(
                    label: Text('${pct.toInt()}%'),
                    selected: isSelected,
                    selectedColor: Colors.green,
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? Colors.white : (isDark ? Colors.grey.shade300 : Colors.black87),
                    ),
                    onSelected: (val) {
                      if (val) setState(() => _discountPercentage = pct);
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // SLIDER 2: MANUAL EXTRA CHARGES (5% TO 100% IN 5% INCREMENTS)
  // ===========================================================================
  Widget _buildExtraChargesSliderSection(BuildContext context, AppLocalizations loc, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _extraChargeEnabled
              ? Colors.deepOrange.withValues(alpha: 0.6)
              : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          width: _extraChargeEnabled ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Switch Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.deepOrange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.add_chart_rounded, color: Colors.deepOrange, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('extraChargesTitle'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            loc.translate('extraChargesSubtitle'),
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: _extraChargeEnabled,
                activeThumbColor: Colors.white,
                activeTrackColor: Colors.deepOrange,
                onChanged: (val) => setState(() => _extraChargeEnabled = val),
              ),
            ],
          ),

          if (_extraChargeEnabled) ...[
            const SizedBox(height: 14),

            // Callout banner with large percentage & dollar amount
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.deepOrange.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.deepOrange.withValues(alpha: 0.25)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${loc.translate('extraChargesPercent')}: +${_extraChargePercentage.toInt()}%',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.deepOrange,
                    ),
                  ),
                  Text(
                    '+${loc.formatCurrency(_calculatedExtraChargeAmount)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.deepOrange,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Step-based Percentage Slider (5% to 100%, 19 divisions -> exactly 5% steps)
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: Colors.deepOrange,
                inactiveTrackColor: Colors.deepOrange.withValues(alpha: 0.2),
                thumbColor: Colors.deepOrange,
                overlayColor: Colors.deepOrange.withValues(alpha: 0.15),
                valueIndicatorColor: Colors.deepOrange.shade800,
                valueIndicatorTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              child: Slider(
                value: _extraChargePercentage,
                min: 5.0,
                max: 100.0,
                divisions: 19,
                label: '+${_extraChargePercentage.toInt()}%',
                onChanged: (val) {
                  setState(() {
                    _extraChargePercentage = (val / 5.0).round() * 5.0;
                  });
                },
              ),
            ),

            // Quick Preset Buttons (5%, 10%, 15%, 20%, 25%, 50%)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: _extraChargePresets.map((pct) {
                  final isSelected = (_extraChargePercentage - pct).abs() < 0.1;
                  return ChoiceChip(
                    label: Text('+${pct.toInt()}%'),
                    selected: isSelected,
                    selectedColor: Colors.deepOrange,
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? Colors.white : (isDark ? Colors.grey.shade300 : Colors.black87),
                    ),
                    onSelected: (val) {
                      if (val) setState(() => _extraChargePercentage = pct);
                    },
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 12),

            // Surcharge Reason / Notes Field
            TextField(
              controller: _reasonController,
              decoration: InputDecoration(
                labelText: loc.translate('extraChargeReason'),
                hintText: loc.translate('extraChargeReasonHint'),
                prefixIcon: const Icon(Icons.edit_note_rounded),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
