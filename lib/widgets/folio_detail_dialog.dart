import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/app_user.dart';
import '../models/folio.dart';
import '../providers/hotel_provider.dart';
import 'manager_adjustment_slider_dialog.dart';
import 'permission_guard.dart';

class FolioDetailDialog extends StatefulWidget {
  final String folioId;

  const FolioDetailDialog({
    super.key,
    required this.folioId,
  });

  @override
  State<FolioDetailDialog> createState() => _FolioDetailDialogState();
}

class _FolioDetailDialogState extends State<FolioDetailDialog> {
  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final provider = context.watch<HotelProvider>();
    final folio = provider.getFolioById(widget.folioId);

    if (folio == null) {
      return AlertDialog(
        title: Text(loc.translate('guestFolio')),
        content: Text(loc.translate('noItemsLogged')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(loc.translate('close')),
          ),
        ],
      );
    }

    final dateFormat = DateFormat('yyyy-MM-dd HH:mm');

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 850),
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
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.account_balance_wallet_rounded,
                            color: theme.colorScheme.onPrimaryContainer,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      '${loc.translate('guestFolio')} - ${folio.roomNumber}',
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: folio.isSettled
                                          ? Colors.green.withValues(alpha: 0.15)
                                          : Colors.amber.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: folio.isSettled ? Colors.green : Colors.amber.shade800,
                                      ),
                                    ),
                                    child: Text(
                                      folio.isSettled
                                          ? loc.translate('isSettled')
                                          : loc.translate('unsettled'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: folio.isSettled ? Colors.green.shade800 : Colors.amber.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '${folio.invoiceNumber} • ${folio.guestName}',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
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
              const Divider(height: 24),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Meta Details & Seasonal Pricing Banner
                      _buildMetaBanner(context, folio, loc, isDark, dateFormat),
                      const SizedBox(height: 16),

                      // 2. Financial Summary KPI Row
                      _buildBalanceSummary(context, folio, loc),
                      const SizedBox(height: 20),

                      // 3. Itemized Charges List
                      Text(
                        loc.translate('consumedItems'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 10),
                      _buildTransactionsList(context, folio, loc, isDark, dateFormat),
                      const SizedBox(height: 16),

                      // 4. Breakdown Totals Card
                      _buildGrandTotalCard(context, folio, loc, isDark),
                    ],
                  ),
                ),
              ),

              const Divider(height: 24),

              // Bottom Action Buttons
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.star_rate_rounded, size: 16),
                    label: Text(loc.translate('seasonalPricing')),
                    onPressed: () async {
                      final canOverride = await PermissionGuard.verifyOrPromptManager(
                        context,
                        permission: AppPermission.overrideSeasonalPricing,
                        actionTitle: loc.translate('seasonalPricing'),
                      );
                      if (canOverride && context.mounted) {
                        _showSeasonSelector(context, folio, provider, loc);
                      }
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: Text(loc.translate('managerDiscountAndCharges')),
                    onPressed: () => ManagerAdjustmentSliderDialog.show(context, folio: folio),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.add_circle_outline, size: 16),
                    label: Text(loc.translate('addManualCharge')),
                    onPressed: () async {
                      final canAddCharge = await PermissionGuard.verifyOrPromptManager(
                        context,
                        permission: AppPermission.orderFoodAndServices,
                        actionTitle: loc.translate('addManualCharge'),
                      );
                      if (canAddCharge && context.mounted) {
                        _showAddExtraChargeDialog(context, folio, provider, loc);
                      }
                    },
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.green.shade700),
                    icon: const Icon(Icons.payments_rounded, size: 16),
                    label: Text(loc.translate('recordPayment')),
                    onPressed: () async {
                      final canPay = await PermissionGuard.verifyOrPromptManager(
                        context,
                        permission: AppPermission.settlePayments,
                        actionTitle: loc.translate('recordPayment'),
                      );
                      if (canPay && context.mounted) {
                        _showPaymentDialog(context, folio, provider, loc);
                      }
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

  Widget _buildMetaBanner(
    BuildContext context,
    Folio folio,
    AppLocalizations loc,
    bool isDark,
    DateFormat dateFormat,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '${loc.translate('checkInDate')}: ${dateFormat.format(folio.checkInDate)}',
                  style: const TextStyle(fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.purple.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.purple.withValues(alpha: 0.3)),
                ),
                child: Text(
                  folio.season.localizedLabel(loc.locale.languageCode),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.purple,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${loc.translate('stayDuration')}: ${folio.stayNights} ${folio.stayNights == 1 ? loc.translate('night') : loc.translate('nights')}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              Text(
                '${loc.translate('nightlyRate')}: ${loc.formatCurrency(folio.effectiveNightlyRate)} (${folio.season.multiplier}x)',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceSummary(BuildContext context, Folio folio, AppLocalizations loc) {
    return Row(
      children: [
        Expanded(
          child: _summaryBox(
            title: loc.translate('totalDue'),
            value: loc.formatCurrency(folio.grandTotal),
            color: Colors.blue.shade700,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _summaryBox(
            title: loc.translate('paidAmount'),
            value: loc.formatCurrency(folio.paidAmount),
            color: Colors.green.shade700,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _summaryBox(
            title: loc.translate('balanceDue'),
            value: loc.formatCurrency(folio.balanceDue),
            color: folio.balanceDue > 0 ? Colors.red.shade700 : Colors.grey.shade700,
          ),
        ),
      ],
    );
  }

  Widget _summaryBox({required String title, required String value, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsList(
    BuildContext context,
    Folio folio,
    AppLocalizations loc,
    bool isDark,
    DateFormat dateFormat,
  ) {
    if (folio.transactions.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(loc.translate('noItemsLogged'), style: TextStyle(color: Colors.grey.shade500)),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: folio.transactions.length,
      separatorBuilder: (context, index) => const Divider(height: 8),
      itemBuilder: (context, index) {
        final tx = folio.transactions[index];
        final isPayment = tx.category == TransactionCategory.payment;
        final icon = _getCategoryIcon(tx.category);

        return ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: isPayment
                ? Colors.green.withValues(alpha: 0.15)
                : Colors.blueGrey.withValues(alpha: 0.15),
            child: Icon(icon, size: 16, color: isPayment ? Colors.green : Colors.blueGrey),
          ),
          title: Text(
            tx.localizedTitle(loc.locale.languageCode),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          subtitle: Text(
            '${dateFormat.format(tx.timestamp)} ${tx.paymentMethod != null ? "• ${tx.paymentMethod}" : ""}',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
          trailing: Text(
            '${isPayment ? "-" : "+"}${loc.formatCurrency(tx.amount)}',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: isPayment ? Colors.green.shade700 : (isDark ? Colors.white : Colors.black87),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGrandTotalCard(
    BuildContext context,
    Folio folio,
    AppLocalizations loc,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          _rowLine(
            title: '${loc.translate('stayCharges')} (${folio.stayNights} × ${loc.formatCurrency(folio.effectiveNightlyRate)})',
            amount: loc.formatCurrency(folio.roomStayTotal),
          ),
          if (folio.foodBeverageTotal > 0) ...[
            const SizedBox(height: 6),
            _rowLine(title: loc.translate('foodCharges'), amount: loc.formatCurrency(folio.foodBeverageTotal)),
          ],
          if (folio.transportationTotal > 0) ...[
            const SizedBox(height: 6),
            _rowLine(title: loc.translate('transportRevenue'), amount: loc.formatCurrency(folio.transportationTotal)),
          ],
          if (folio.laundryTotal > 0) ...[
            const SizedBox(height: 6),
            _rowLine(title: loc.translate('laundryRevenue'), amount: loc.formatCurrency(folio.laundryTotal)),
          ],
          if (folio.extraFeesTotal > 0) ...[
            const SizedBox(height: 6),
            _rowLine(title: loc.translate('addManualCharge'), amount: loc.formatCurrency(folio.extraFeesTotal)),
          ],
          if (folio.manualExtraChargeAmount > 0) ...[
            const SizedBox(height: 6),
            _rowLine(
              title: '${loc.translate('extraChargesTitle')} (+${folio.extraChargePercentage.toInt()}%)',
              amount: '+${loc.formatCurrency(folio.manualExtraChargeAmount)}',
              color: Colors.deepOrange,
            ),
          ],
          if (folio.campaignSurchargeAmount > 0) ...[
            const SizedBox(height: 6),
            _rowLine(
              title: '${loc.translate('campaignSurcharge')}${folio.appliedCampaignTitle != null ? " (${folio.appliedCampaignTitle})" : ""}',
              amount: '+${loc.formatCurrency(folio.campaignSurchargeAmount)}',
              color: Colors.deepOrange,
            ),
          ],
          if (folio.effectiveDiscountAmount > 0) ...[
            const SizedBox(height: 6),
            _rowLine(
              title: '${loc.translate('managerDiscountTitle')}${folio.discountPercentage > 0 ? " (-${folio.discountPercentage.toInt()}%)" : ""}${folio.campaignDiscountAmount > 0 ? " [${loc.translate('campaignDiscount')}]" : ""}',
              amount: '-${loc.formatCurrency(folio.effectiveDiscountAmount)}',
              color: Colors.green,
            ),
          ],
          const SizedBox(height: 6),
          _rowLine(
            title: loc.translate('taxAndService'),
            amount: loc.formatCurrency(folio.taxAmount + folio.serviceChargeAmount),
          ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                loc.translate('totalDue'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              Text(
                loc.formatCurrency(folio.grandTotal),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.blue),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _rowLine({required String title, required String amount, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          amount,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
        ),
      ],
    );
  }

  IconData _getCategoryIcon(TransactionCategory cat) {
    switch (cat) {
      case TransactionCategory.roomStay:
        return Icons.hotel_rounded;
      case TransactionCategory.foodBeverage:
        return Icons.restaurant_rounded;
      case TransactionCategory.transportation:
        return Icons.airport_shuttle_rounded;
      case TransactionCategory.laundry:
        return Icons.local_laundry_service_rounded;
      case TransactionCategory.extraFee:
        return Icons.receipt_rounded;
      case TransactionCategory.payment:
        return Icons.check_circle_rounded;
      case TransactionCategory.discount:
        return Icons.discount_rounded;
    }
  }

  // ==================== MODALS ====================

  void _showPaymentDialog(
    BuildContext context,
    Folio folio,
    HotelProvider provider,
    AppLocalizations loc,
  ) {
    final amountCtrl = TextEditingController(text: folio.balanceDue.toStringAsFixed(2));
    final notesCtrl = TextEditingController();
    String method = 'Cash USD';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: Text(loc.translate('recordPayment')),
              content: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: loc.translate('itemPrice'),
                        prefixIcon: const Icon(Icons.attach_money),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: method,
                      decoration: InputDecoration(labelText: loc.translate('paymentMethod')),
                      items: const [
                        DropdownMenuItem(value: 'Cash USD', child: Text('Cash USD (\$)')),
                        DropdownMenuItem(value: 'Cash IQD', child: Text('Cash Iraqi Dinar (IQD)')),
                        DropdownMenuItem(value: 'POS / Visa / Mastercard', child: Text('POS Credit Card (Visa/Mastercard)')),
                        DropdownMenuItem(value: 'Bank Transfer', child: Text('Bank Transfer / Pilgrimage Caravan')),
                      ],
                      onChanged: (val) {
                        if (val != null) setModalState(() => method = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(labelText: 'Receipt / Voucher Reference'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(loc.translate('cancel')),
                ),
                FilledButton(
                  onPressed: () async {
                    final amount = double.tryParse(amountCtrl.text) ?? 0.0;
                    if (amount <= 0) return;

                    final nav = Navigator.of(ctx);
                    final messenger = ScaffoldMessenger.of(context);

                    await provider.recordFolioPayment(
                      folioId: folio.id,
                      amount: amount,
                      paymentMethod: method,
                      notes: notesCtrl.text.trim(),
                    );

                    nav.pop();
                    messenger.showSnackBar(
                      SnackBar(
                        backgroundColor: Colors.green.shade700,
                        content: Text(loc.translate('paymentRecordedSuccess')),
                      ),
                    );
                  },
                  child: Text(loc.translate('save')),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showSeasonSelector(
    BuildContext context,
    Folio folio,
    HotelProvider provider,
    AppLocalizations loc,
  ) {
    DynamicSeason selected = folio.season;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: Text(loc.translate('selectSeason')),
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${loc.translate('nightlyRate')}: ${loc.formatCurrency(folio.nightlyRate * selected.multiplier)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: DynamicSeason.values.map((s) {
                        final isSelected = selected == s;
                        return ChoiceChip(
                          selected: isSelected,
                          avatar: Icon(
                            s == DynamicSeason.arbaeenPeak || s == DynamicSeason.ashuraPeak
                                ? Icons.star_rate_rounded
                                : Icons.wb_sunny_rounded,
                            size: 16,
                          ),
                          label: Text(
                            '${s.localizedLabel(loc.locale.languageCode)} (${s.multiplier}x)',
                          ),
                          onSelected: (val) {
                            if (val) setModalState(() => selected = s);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(loc.translate('cancel')),
                ),
                FilledButton(
                  onPressed: () async {
                    final nav = Navigator.of(ctx);
                    await provider.updateFolioSeason(folioId: folio.id, season: selected);
                    nav.pop();
                  },
                  child: Text(loc.translate('save')),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAddExtraChargeDialog(
    BuildContext context,
    Folio folio,
    HotelProvider provider,
    AppLocalizations loc,
  ) {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController(text: '15.00');
    TransactionCategory category = TransactionCategory.extraFee;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: Text(loc.translate('addManualCharge')),
              content: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: InputDecoration(labelText: loc.translate('chargeTitle')),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: loc.translate('itemPrice'),
                        prefixIcon: const Icon(Icons.attach_money),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<TransactionCategory>(
                      initialValue: category,
                      decoration: InputDecoration(labelText: loc.translate('chargeCategory')),
                      items: const [
                        DropdownMenuItem(
                          value: TransactionCategory.extraFee,
                          child: Text('Miscellaneous / Minibar / Damage'),
                        ),
                        DropdownMenuItem(
                          value: TransactionCategory.laundry,
                          child: Text('Laundry & Abaya Pressing'),
                        ),
                        DropdownMenuItem(
                          value: TransactionCategory.transportation,
                          child: Text('Pilgrimage Special Shuttle'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) setModalState(() => category = val);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(loc.translate('cancel')),
                ),
                FilledButton(
                  onPressed: () async {
                    final title = titleCtrl.text.trim();
                    final amount = double.tryParse(amountCtrl.text) ?? 0.0;
                    if (title.isEmpty || amount <= 0) return;

                    final nav = Navigator.of(ctx);
                    final messenger = ScaffoldMessenger.of(context);

                    await provider.addManualChargeToFolio(
                      folioId: folio.id,
                      title: title,
                      titleAr: title,
                      amount: amount,
                      category: category,
                    );

                    nav.pop();
                    messenger.showSnackBar(
                      SnackBar(
                        backgroundColor: Colors.green.shade700,
                        content: Text(loc.translate('manualChargeAdded')),
                      ),
                    );
                  },
                  child: Text(loc.translate('save')),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
