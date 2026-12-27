import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/folio.dart';
import '../models/order_item.dart';
import '../models/room.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';

class InvoiceDialog extends StatefulWidget {
  final Room room;
  final bool isCheckoutAction;

  const InvoiceDialog({
    super.key,
    required this.room,
    this.isCheckoutAction = false,
  });

  @override
  State<InvoiceDialog> createState() => _InvoiceDialogState();
}

class _InvoiceDialogState extends State<InvoiceDialog> {
  static const List<String> _paymentMethods = [
    'Cash USD',
    'Cash IQD',
    'POS / Visa / Mastercard',
    'Bank Transfer',
  ];
  String _selectedPaymentMethod = 'Cash USD';

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final room = widget.room;
    final guest = room.guest;
    final dateFormat = DateFormat('yyyy-MM-dd HH:mm');
    final activeFolio = context.watch<HotelProvider>().getActiveFolioForRoom(room.roomNumber);
    final invoiceNo = activeFolio?.invoiceNumber ??
        'INV-${room.roomNumber}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final effectiveNights = activeFolio?.stayNights ?? room.stayNights;
    final stayCost = activeFolio?.roomStayTotal ?? room.roomStayCost;
    final subtotal = activeFolio?.subtotal ?? room.runningBillTotal;
    final discountTotal = activeFolio?.effectiveDiscountAmount ?? 0.0;
    final extraCharges = activeFolio?.totalExtraCharges ?? 0.0;
    final taxAmount = activeFolio?.taxAmount ?? 0.0;
    final serviceChargeAmount = activeFolio?.serviceChargeAmount ?? 0.0;
    final grandTotal = activeFolio?.grandTotal ?? room.runningBillTotal;
    final paidAmount = activeFolio?.paidAmount ?? 0.0;
    final balanceDue = activeFolio?.balanceDue ?? grandTotal;
    final paymentTransactions = activeFolio == null
        ? const <FolioTransaction>[]
        : activeFolio.transactions
            .where((t) => t.category == TransactionCategory.payment)
            .toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 650, maxHeight: 750),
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
                          color: AppTheme.primaryNavy,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('hotelInvoice'),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            loc.translate('appName'),
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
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

              const Divider(height: 24),

              // Invoice Details & Guest Info Card
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Meta
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Invoice #: $invoiceNo',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                Text(
                                  dateFormat.format(DateTime.now()),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${loc.translate('room')}: ${room.roomNumber} (${loc.bedCountLabel(room.bedCount)})',
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                      ),
                                      if (guest != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          '${loc.translate('guestName')}: ${guest.name}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        if (guest.phone != null)
                                          Text(
                                            '${loc.translate('guestPhone')}: ${guest.phone}',
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (guest != null)
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '${loc.translate('checkInDate')}: ${dateFormat.format(guest.checkInDate)}',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${loc.translate('stayDuration')}: $effectiveNights ${effectiveNights == 1 ? loc.translate('night') : loc.translate('nights')}',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Itemized Breakdown Table
                      Text(
                        loc.translate('billSummary'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 8),

                      _buildBillLine(
                        title: '${loc.translate('stayCharges')} ($effectiveNights × ${loc.formatCurrency(activeFolio?.effectiveNightlyRate ?? room.nightlyRate)})',
                        amount: stayCost,
                        loc: loc,
                        isDark: isDark,
                      ),
                      if (activeFolio != null) ...[
                        if (activeFolio.foodBeverageTotal > 0)
                          _buildBillLine(
                            title: '${loc.translate('foodCharges')} & ${loc.translate('drinksCharges')}',
                            amount: activeFolio.foodBeverageTotal,
                            loc: loc,
                            isDark: isDark,
                          ),
                        if (activeFolio.transportationTotal > 0)
                          _buildBillLine(
                            title: loc.translate('transportation'),
                            amount: activeFolio.transportationTotal,
                            loc: loc,
                            isDark: isDark,
                          ),
                        if (activeFolio.laundryTotal + activeFolio.extraFeesTotal > 0)
                          _buildBillLine(
                            title: loc.translate('serviceCharges'),
                            amount: activeFolio.laundryTotal + activeFolio.extraFeesTotal,
                            loc: loc,
                            isDark: isDark,
                          ),
                      ] else ...[
                        if (room.foodTotal > 0)
                          _buildBillLine(
                            title: loc.translate('foodCharges'),
                            amount: room.foodTotal,
                            loc: loc,
                            isDark: isDark,
                          ),
                        if (room.drinksTotal > 0)
                          _buildBillLine(
                            title: loc.translate('drinksCharges'),
                            amount: room.drinksTotal,
                            loc: loc,
                            isDark: isDark,
                          ),
                        if (room.servicesTotal > 0)
                          _buildBillLine(
                            title: loc.translate('serviceCharges'),
                            amount: room.servicesTotal,
                            loc: loc,
                            isDark: isDark,
                          ),
                      ],
                      if (extraCharges > 0)
                        _buildBillLine(
                          title: loc.translate('extraChargesLabel'),
                          amount: extraCharges,
                          loc: loc,
                          isDark: isDark,
                        ),

                      const Divider(height: 16),

                      _buildBillLine(
                        title: loc.translate('folioSubtotal'),
                        amount: subtotal,
                        loc: loc,
                        isDark: isDark,
                      ),
                      if (discountTotal > 0)
                        _buildBillLine(
                          title: loc.translate('discountsApplied'),
                          amount: -discountTotal,
                          loc: loc,
                          isDark: isDark,
                          valueColor: AppTheme.statusEmptyGreen,
                        ),
                      if (taxAmount > 0)
                        _buildBillLine(
                          title: '${loc.translate('taxes')} (${((activeFolio?.taxRate ?? 0.05) * 100).toStringAsFixed(0)}%)',
                          amount: taxAmount,
                          loc: loc,
                          isDark: isDark,
                        ),
                      if (serviceChargeAmount > 0)
                        _buildBillLine(
                          title: '${loc.translate('serviceChargeFee')} (${((activeFolio?.serviceChargeRate ?? 0.05) * 100).toStringAsFixed(0)}%)',
                          amount: serviceChargeAmount,
                          loc: loc,
                          isDark: isDark,
                        ),

                      const Divider(height: 16),

                      _buildBillLine(
                        title: loc.translate('folioGrandTotal'),
                        amount: grandTotal,
                        loc: loc,
                        isDark: isDark,
                      ),
                      if (paidAmount > 0)
                        _buildBillLine(
                          title: loc.translate('folioPaidDeposits'),
                          amount: -paidAmount,
                          loc: loc,
                          isDark: isDark,
                          valueColor: AppTheme.statusEmptyGreen,
                        ),

                      const Divider(height: 20),

                      // Remaining Balance Due
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            loc.translate('folioBalanceDue'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            loc.formatCurrency(balanceDue),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: balanceDue <= 0.01 ? AppTheme.statusEmptyGreen : AppTheme.accentGold,
                            ),
                          ),
                        ],
                      ),

                      if (paymentTransactions.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          loc.translate('paymentHistory'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        ...paymentTransactions.map((tx) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                const Icon(Icons.payments_outlined, size: 15, color: AppTheme.statusEmptyGreen),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${tx.localizedTitle(loc.locale.languageCode)} · ${dateFormat.format(tx.timestamp)}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                Text(
                                  '-${loc.formatCurrency(tx.amount)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.statusEmptyGreen,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],

                      const SizedBox(height: 20),

                      // Consumed Items Log List
                      if (room.orders.isNotEmpty) ...[
                        Text(
                          loc.translate('consumedItems'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        ...room.orders.map((o) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                _categoryIcon(o.category),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        o.localizedTitle(loc.locale.languageCode),
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                      ),
                                      Text(
                                        dateFormat.format(o.timestamp),
                                        style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${o.quantity} × ${loc.formatCurrency(o.unitPrice)} = ${loc.formatCurrency(o.totalPrice)}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              if (widget.isCheckoutAction && balanceDue > 0.01) ...[
                DropdownButtonFormField<String>(
                  initialValue: _selectedPaymentMethod,
                  decoration: InputDecoration(
                    labelText: loc.translate('paymentMethod'),
                    prefixIcon: const Icon(Icons.credit_score_outlined, size: 20),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: _paymentMethods
                      .map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedPaymentMethod = val);
                  },
                ),
                const SizedBox(height: 12),
              ],

              // Bottom Actions
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(loc.translate('close')),
                  ),
                  if (widget.isCheckoutAction)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.statusOccupiedRed,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        final provider = Provider.of<HotelProvider>(context, listen: false);
                        await provider.checkOutGuest(
                          room.id,
                          paymentMethod: _selectedPaymentMethod,
                        );
                        if (context.mounted) {
                          Navigator.pop(context, true); // Pop invoice
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(loc.translate('checkoutSuccess')),
                              backgroundColor: AppTheme.statusEmptyGreen,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: Text(
                        balanceDue > 0.01
                            ? '${loc.translate('settleRemainingAndCheckout')} (${loc.formatCurrency(balanceDue)})'
                            : loc.translate('actionCheckOut'),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBillLine({
    required String title,
    required double amount,
    required AppLocalizations loc,
    required bool isDark,
    Color? valueColor,
  }) {
    final formatted = amount < 0
        ? '-${loc.formatCurrency(amount.abs())}'
        : loc.formatCurrency(amount);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontSize: 13)),
          Text(
            formatted,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryIcon(OrderCategory cat) {
    switch (cat) {
      case OrderCategory.food:
        return const Icon(Icons.lunch_dining_rounded, size: 16, color: Colors.orange);
      case OrderCategory.drink:
        return const Icon(Icons.local_cafe_rounded, size: 16, color: Colors.blue);
      case OrderCategory.service:
        return const Icon(Icons.room_service_rounded, size: 16, color: Colors.purple);
      case OrderCategory.other:
        return const Icon(Icons.more_horiz_rounded, size: 16, color: Colors.grey);
    }
  }
}
