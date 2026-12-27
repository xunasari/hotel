import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/guest.dart';
import '../models/room.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';

class ReserveRoomDialog extends StatefulWidget {
  final Room room;

  const ReserveRoomDialog({super.key, required this.room});

  @override
  State<ReserveRoomDialog> createState() => _ReserveRoomDialogState();
}

class _ReserveRoomDialogState extends State<ReserveRoomDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _depositController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _expectedArrival = DateTime.now().add(const Duration(hours: 4));
  DateTime _expectedCheckOut = DateTime.now().add(const Duration(days: 1, hours: 4));
  int _adultCount = 1;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    // If room already has guest info (e.g. editing reservation)
    if (widget.room.guest != null) {
      _nameController.text = widget.room.guest!.name;
      _phoneController.text = widget.room.guest!.phone ?? '';
      _notesController.text = widget.room.guest!.notes ?? '';
      if (widget.room.guest!.depositAmount > 0) {
        _depositController.text = widget.room.guest!.depositAmount.toStringAsFixed(2);
      }
      _expectedArrival = widget.room.guest!.checkInDate;
      if (widget.room.guest!.expectedCheckOutDate != null) {
        _expectedCheckOut = widget.room.guest!.expectedCheckOutDate!;
      }
      _adultCount = widget.room.guest!.adultCount;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _depositController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final provider = Provider.of<HotelProvider>(context, listen: false);
    final loc = AppLocalizations.of(context);

    final depositAmount = double.tryParse(_depositController.text.trim()) ?? 0.0;

    final guest = Guest(
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
      checkInDate: _expectedArrival,
      expectedCheckOutDate: _expectedCheckOut,
      adultCount: _adultCount,
      notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      depositAmount: depositAmount > 0 ? depositAmount : 0.0,
    );

    final success = await provider.reserveRoom(
      roomId: widget.room.id,
      guest: guest,
      depositAmount: depositAmount > 0 ? depositAmount : 0.0,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(loc.translate('reservationSuccess')),
          backgroundColor: AppTheme.statusReservedBlue,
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
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.statusReservedBlue.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.bookmark_add_rounded,
                            color: AppTheme.statusReservedBlue,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.translate('reservationTitle'),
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

                // Guest Name
                Text(
                  loc.translate('guestName'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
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

                // Phone & Guests Count Row
                Row(
                  children: [
                    Expanded(
                      flex: 3,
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
                      flex: 2,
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
                  ],
                ),

                const SizedBox(height: 16),

                // Expected Arrival Date / Time
                Text(
                  loc.translate('expectedArrival'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: () async {
                    final pickedDate = await showDatePicker(
                      context: context,
                      initialDate: _expectedArrival,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 90)),
                    );
                    if (pickedDate != null && context.mounted) {
                      final pickedTime = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(_expectedArrival),
                      );
                      setState(() {
                        _expectedArrival = DateTime(
                          pickedDate.year,
                          pickedDate.month,
                          pickedDate.day,
                          pickedTime?.hour ?? _expectedArrival.hour,
                          pickedTime?.minute ?? _expectedArrival.minute,
                        );
                        if (_expectedCheckOut.isBefore(_expectedArrival)) {
                          _expectedCheckOut = _expectedArrival.add(const Duration(days: 1));
                        }
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    decoration: BoxDecoration(
                      color: Theme.of(context).inputDecorationTheme.fillColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.event_available_rounded, size: 20, color: AppTheme.statusReservedBlue),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            dateFormat.format(_expectedArrival),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ),
                        const Icon(Icons.edit_calendar_rounded, size: 18, color: Colors.grey),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Optional Reservation Deposit
                Text(
                  loc.translate('reserveDepositCollected'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _depositController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.payments_outlined, size: 20),
                    hintText: loc.translate('reserveDepositHint'),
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

                const SizedBox(height: 16),

                // Notes / Reservation Details
                Text(
                  loc.translate('notesOrRequests'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.note_alt_outlined, size: 20),
                    hintText: 'e.g. Reserved by phone call, ETA 7 PM, late check-in',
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
                        backgroundColor: AppTheme.statusReservedBlue,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _isSubmitting ? null : _submit,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.bookmark_added_rounded),
                      label: Text(loc.translate('actionReserve')),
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
