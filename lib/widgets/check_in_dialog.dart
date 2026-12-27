import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/guest.dart';
import '../models/room.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';

class CheckInDialog extends StatefulWidget {
  final Room room;

  const CheckInDialog({super.key, required this.room});

  @override
  State<CheckInDialog> createState() => _CheckInDialogState();
}

class _CheckInDialogState extends State<CheckInDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _idNumberController = TextEditingController();
  final _notesController = TextEditingController();
  final _depositController = TextEditingController();

  static const List<String> _paymentMethods = [
    'Cash USD',
    'Cash IQD',
    'POS / Visa / Mastercard',
    'Bank Transfer',
  ];

  DateTime _checkInDate = DateTime.now();
  DateTime _expectedCheckOutDate = DateTime.now().add(const Duration(days: 1));
  int _adultCount = 1;
  String _paymentMethod = 'Cash USD';
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final existingGuest = widget.room.guest;
    if (existingGuest != null) {
      _nameController.text = existingGuest.name;
      _phoneController.text = existingGuest.phone ?? '';
      _idNumberController.text = existingGuest.idNumber ?? '';
      _notesController.text = existingGuest.notes ?? '';
      _adultCount = existingGuest.adultCount;
      if (existingGuest.expectedCheckOutDate != null &&
          existingGuest.expectedCheckOutDate!.isAfter(_checkInDate)) {
        _expectedCheckOutDate = existingGuest.expectedCheckOutDate!;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _idNumberController.dispose();
    _notesController.dispose();
    _depositController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final provider = Provider.of<HotelProvider>(context, listen: false);
    final loc = AppLocalizations.of(context);

    final initialDeposit = double.tryParse(_depositController.text.trim()) ?? 0.0;
    final reservationDeposit =
        widget.room.isReserved ? (widget.room.guest?.depositAmount ?? 0.0) : 0.0;

    final guest = Guest(
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
      idNumber: _idNumberController.text.trim().isEmpty ? null : _idNumberController.text.trim(),
      checkInDate: _checkInDate,
      expectedCheckOutDate: _expectedCheckOutDate,
      adultCount: _adultCount,
      notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      depositAmount: reservationDeposit,
    );

    final success = await provider.checkInGuest(
      roomId: widget.room.id,
      guest: guest,
      initialDeposit: initialDeposit,
      paymentMethod: _paymentMethod,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(loc.translate('checkinSuccess')),
          backgroundColor: AppTheme.statusEmptyGreen,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final dateFormat = DateFormat('yyyy-MM-dd HH:mm');

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with Room badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.statusEmptyGreen.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.person_add_alt_1_rounded,
                            color: AppTheme.statusEmptyGreen,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.translate('checkInTitle'),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              '${loc.translate('room')} ${widget.room.roomNumber} • ${loc.bedCountLabel(widget.room.bedCount)}',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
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

                const SizedBox(height: 20),

                // Guest Full Name
                Text(
                  loc.translate('guestName'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                    hintText: loc.translate('enterGuestName'),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return loc.translate('enterGuestName');
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                // Phone & National ID Row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('guestPhone'),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.phone_outlined, size: 20),
                              hintText: '+1 234 567 8900',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('guestId'),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _idNumberController,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.credit_card_outlined, size: 20),
                              hintText: 'P-12345678',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Adults count & Check-in date
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('adultsCount'),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<int>(
                            initialValue: _adultCount,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.groups_outlined, size: 20),
                            ),
                            items: [1, 2, 3, 4, 5, 6].map((c) {
                              return DropdownMenuItem(value: c, child: Text('$c'));
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _adultCount = val);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('checkInDate'),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _checkInDate,
                                firstDate: DateTime.now().subtract(const Duration(days: 1)),
                                lastDate: DateTime.now().add(const Duration(days: 30)),
                              );
                              if (picked != null) {
                                setState(() {
                                  _checkInDate = DateTime(
                                    picked.year,
                                    picked.month,
                                    picked.day,
                                    _checkInDate.hour,
                                    _checkInDate.minute,
                                  );
                                  if (_expectedCheckOutDate.isBefore(_checkInDate)) {
                                    _expectedCheckOutDate = _checkInDate.add(const Duration(days: 1));
                                  }
                                });
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              decoration: BoxDecoration(
                                color: Theme.of(context).inputDecorationTheme.fillColor,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today_rounded, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      dateFormat.format(_checkInDate),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                if (widget.room.isReserved && (widget.room.guest?.depositAmount ?? 0) > 0) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.statusReservedBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.statusReservedBlue.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_outlined,
                          size: 18,
                          color: AppTheme.statusReservedBlue,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${loc.translate('reservationDepositCarried')}: ${loc.formatCurrency(widget.room.guest!.depositAmount)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.statusReservedBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Advance Deposit at Check-In & Payment Method
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  loc.translate('initialDeposit'),
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Builder(
                                builder: (context) {
                                  final effectiveNightlyRate = context
                                      .read<HotelProvider>()
                                      .getEffectiveBookingRate(
                                        widget.room,
                                        existingGuest: widget.room.guest,
                                      );
                                  return InkWell(
                                    onTap: () {
                                      _depositController.text =
                                          effectiveNightlyRate.toStringAsFixed(0);
                                    },
                                    child: Text(
                                      '${loc.translate('oneNightRate')} (${loc.formatCurrency(effectiveNightlyRate)})',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.accentGold,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _depositController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.payments_outlined, size: 20),
                              hintText: loc.translate('initialDepositHint'),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) return null;
                              final parsed = double.tryParse(val.trim());
                              if (parsed == null || parsed < 0) {
                                return 'Invalid amount';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('paymentMethod'),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            initialValue: _paymentMethod,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.credit_score_outlined, size: 20),
                            ),
                            items: _paymentMethods
                                .map((m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(m, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                                    ))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _paymentMethod = val);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Special Requests / Notes
                Text(
                  loc.translate('notesOrRequests'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.notes_rounded, size: 20),
                    hintText: 'e.g. Non-smoking, extra pillows, airport pickup',
                  ),
                ),

                const SizedBox(height: 24),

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
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.statusEmptyGreen,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _isSubmitting ? null : _submit,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.login_rounded),
                      label: Text(loc.translate('actionCheckIn')),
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
