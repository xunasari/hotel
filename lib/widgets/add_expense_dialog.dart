import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/expense_item.dart';
import '../providers/hotel_provider.dart';

class AddExpenseDialog extends StatefulWidget {
  final String? defaultShiftId;

  const AddExpenseDialog({
    super.key,
    this.defaultShiftId,
  });

  @override
  State<AddExpenseDialog> createState() => _AddExpenseDialogState();
}

class _AddExpenseDialogState extends State<AddExpenseDialog> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _titleArController = TextEditingController();
  final _amountController = TextEditingController();
  final _recordedByController = TextEditingController();
  final _receiptController = TextEditingController();
  final _descriptionController = TextEditingController();

  ExpenseCategory _selectedCategory = ExpenseCategory.pettyCashMisc;
  ExpensePaymentMethod _selectedPaymentMethod = ExpensePaymentMethod.cash;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _recordedByController.text = 'Cashier / Duty Manager';
    _receiptController.text = 'RCP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _titleArController.dispose();
    _amountController.dispose();
    _recordedByController.dispose();
    _receiptController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) return;

    setState(() => _isSubmitting = true);

    final provider = context.read<HotelProvider>();
    final loc = AppLocalizations.of(context);
    final now = DateTime.now();

    final newExpense = ExpenseItem(
      id: 'exp_${now.millisecondsSinceEpoch}',
      amount: amount,
      category: _selectedCategory,
      paymentMethod: _selectedPaymentMethod,
      recordedBy: _recordedByController.text.trim(),
      title: _titleController.text.trim(),
      titleAr: _titleArController.text.trim().isNotEmpty
          ? _titleArController.text.trim()
          : null,
      description: _descriptionController.text.trim().isNotEmpty
          ? _descriptionController.text.trim()
          : null,
      timestamp: now,
      shiftId: widget.defaultShiftId ??
          (provider.accountingAudits.isNotEmpty
              ? provider.accountingAudits.first.shiftId
              : null),
      receiptNumber: _receiptController.text.trim().isNotEmpty
          ? _receiptController.text.trim()
          : null,
    );

    await provider.recordExpense(newExpense);

    if (mounted) {
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${loc.translate('expenseRecordedSuccess')} - ${loc.formatCurrency(amount)}',
                ),
              ),
            ],
          ),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final langCode = loc.locale.languageCode;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 780),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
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
                            color: Colors.red.withAlpha(30),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.receipt_long_rounded,
                            color: Colors.redAccent,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.translate('newExpense'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              loc.translate('expenseManagement'),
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
                      tooltip: loc.translate('close'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Form Scrollable Area
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Cash Drawer Deduction Notice
                        if (_selectedPaymentMethod == ExpensePaymentMethod.cash)
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.amber.withAlpha(30),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: Colors.amber.withAlpha(100),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.account_balance_wallet_rounded,
                                  color: Colors.amber,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        loc.translate('cashDrawerDeduction'),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        loc.translate('paidFromDrawerNotice'),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Title / Description
                        TextFormField(
                          controller: _titleController,
                          decoration: InputDecoration(
                            labelText: '${loc.translate('expenseDescription')} (EN) *',
                            hintText: 'e.g. Fresh Meat & Groceries for Kitchen',
                            prefixIcon: const Icon(Icons.description_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return loc.translate('fieldRequired');
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // Arabic Title (optional / bilingual)
                        TextFormField(
                          controller: _titleArController,
                          textDirection: TextDirection.rtl,
                          decoration: InputDecoration(
                            labelText: '${loc.translate('expenseDescription')} (العربية)',
                            hintText: 'مثال: لحوم وخضروات طازجة لمطبخ الفندق',
                            prefixIcon: const Icon(Icons.translate_rounded),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Amount & Category in responsive Row
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Amount Field
                            Expanded(
                              flex: 4,
                              child: TextFormField(
                                controller: _amountController,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'^\d+\.?\d{0,2}'),
                                  ),
                                ],
                                decoration: InputDecoration(
                                  labelText: '${loc.translate('expenseAmount')} (\$) *',
                                  prefixIcon: const Icon(Icons.attach_money),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return loc.translate('fieldRequired');
                                  }
                                  final numVal = double.tryParse(value.trim());
                                  if (numVal == null || numVal <= 0) {
                                    return loc.translate('validNumberRequired');
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),

                            // Payment Method
                            Expanded(
                              flex: 5,
                              child: DropdownButtonFormField<ExpensePaymentMethod>(
                                initialValue: _selectedPaymentMethod,
                                decoration: InputDecoration(
                                  labelText: loc.translate('paymentMethod'),
                                  prefixIcon: const Icon(Icons.payment_rounded),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                items: ExpensePaymentMethod.values.map((method) {
                                  return DropdownMenuItem(
                                    value: method,
                                    child: Text(
                                      method.localizedLabel(langCode),
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedPaymentMethod = val);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Expense Category
                        DropdownButtonFormField<ExpenseCategory>(
                          initialValue: _selectedCategory,
                          decoration: InputDecoration(
                            labelText: loc.translate('expenseCategory'),
                            prefixIcon: const Icon(Icons.category_rounded),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          items: ExpenseCategory.values.map((cat) {
                            return DropdownMenuItem(
                              value: cat,
                              child: Text(
                                cat.localizedLabel(langCode),
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedCategory = val);
                            }
                          },
                        ),
                        const SizedBox(height: 14),

                        // Recorded By & Receipt / Voucher #
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _recordedByController,
                                decoration: InputDecoration(
                                  labelText: loc.translate('recordedBy'),
                                  prefixIcon: const Icon(Icons.person_pin_rounded),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                validator: (val) {
                                  if (val == null || val.trim().isEmpty) {
                                    return loc.translate('fieldRequired');
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _receiptController,
                                decoration: InputDecoration(
                                  labelText: loc.translate('receiptNumber'),
                                  prefixIcon: const Icon(Icons.confirmation_number_outlined),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Detailed Notes / Justification
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 2,
                          decoration: InputDecoration(
                            labelText: loc.translate('notes'),
                            hintText: 'e.g. Approved by Operations Director for pilgrimage banquet',
                            prefixIcon: const Icon(Icons.notes_rounded),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Action Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                      child: Text(loc.translate('cancel')),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: _isSubmitting ? null : _submit,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded),
                      label: Text(loc.translate('addExpense')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
