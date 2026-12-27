import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/room.dart';
import '../providers/hotel_provider.dart';

class AddRoomDialog extends StatefulWidget {
  final Room? roomToEdit;

  const AddRoomDialog({super.key, this.roomToEdit});

  @override
  State<AddRoomDialog> createState() => _AddRoomDialogState();
}

class _AddRoomDialogState extends State<AddRoomDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _roomNumberController;
  late final TextEditingController _rateController;

  int _bedCount = 1;
  int _floor = 1;
  RoomType _roomType = RoomType.single;
  bool _isSubmitting = false;
  bool _rateManuallyEdited = false;

  @override
  void initState() {
    super.initState();
    final r = widget.roomToEdit;
    final provider = Provider.of<HotelProvider>(context, listen: false);
    final initialRate = r != null
        ? r.nightlyRate
        : provider.getDefaultRateForRoomType(_roomType);
    _roomNumberController = TextEditingController(text: r?.roomNumber ?? '');
    _rateController = TextEditingController(text: initialRate.toStringAsFixed(0));
    if (r != null) {
      _bedCount = r.bedCount;
      _floor = r.floor;
      _roomType = r.type;
    } else if (provider.availableFloors.isNotEmpty) {
      _floor = provider.availableFloors.first;
    }
  }

  @override
  void dispose() {
    _roomNumberController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  void _onRoomNumberChanged(String val) {
    if (widget.roomToEdit == null && val.isNotEmpty) {
      final provider = Provider.of<HotelProvider>(context, listen: false);
      final numericOnly = int.tryParse(val.trim());
      int? inferredFloor;
      if (numericOnly != null && numericOnly >= 100) {
        inferredFloor = numericOnly ~/ 100;
      } else {
        inferredFloor = int.tryParse(val[0]);
      }
      if (inferredFloor != null &&
          inferredFloor >= 1 &&
          inferredFloor <= 100 &&
          provider.availableFloors.contains(inferredFloor)) {
        setState(() {
          _floor = inferredFloor!;
        });
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final provider = Provider.of<HotelProvider>(context, listen: false);
    final loc = AppLocalizations.of(context);

    final roomNumber = _roomNumberController.text.trim();
    final nightlyRate = double.tryParse(_rateController.text.trim()) ?? 100.0;

    if (widget.roomToEdit == null) {
      // Create new room
      final success = await provider.addRoom(
        roomNumber: roomNumber,
        floor: _floor,
        bedCount: _bedCount,
        type: _roomType,
        nightlyRate: nightlyRate,
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (success) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.translate('roomAdded')),
            backgroundColor: Colors.green.shade700,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.translate('roomAlreadyExists')),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } else {
      // Update existing room
      final updated = widget.roomToEdit!.copyWith(
        roomNumber: roomNumber,
        floor: _floor,
        bedCount: _bedCount,
        type: _roomType,
        nightlyRate: nightlyRate,
      );

      final success = await provider.updateRoom(updated);

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (success) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.translate('roomUpdated')),
            backgroundColor: Colors.green.shade700,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.translate('roomAlreadyExists')),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final isEditing = widget.roomToEdit != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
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
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isEditing ? Icons.edit_rounded : Icons.add_home_rounded,
                        color: Theme.of(context).colorScheme.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditing ? loc.translate('editRoom') : loc.translate('addNewRoom'),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            loc.translate('roomNumberHelper'),
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).textTheme.bodySmall?.color,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Room Number Field
                Text(
                  loc.translate('roomNumber'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _roomNumberController,
                  onChanged: _onRoomNumberChanged,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.meeting_room_outlined, size: 20),
                    hintText: 'e.g. 125, 225, 501',
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return loc.translate('enterRoomNumber');
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                // Bed Count & Floor Level Row
                Row(
                  children: [
                    // Bed Count
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('selectBedCount'),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<int>(
                            initialValue: _bedCount,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.single_bed_rounded, size: 20),
                            ),
                            items: [1, 2, 3, 4, 5].map((count) {
                              return DropdownMenuItem(
                                value: count,
                                child: Text(loc.bedCountLabel(count)),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _bedCount = val);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Floor Level
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('selectFloor'),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          Builder(
                            builder: (context) {
                              final provider = context.watch<HotelProvider>();
                              final floorOptions = <int>{
                                ...provider.availableFloors,
                                _floor,
                              }.toList()
                                ..sort();
                              return DropdownButtonFormField<int>(
                                initialValue: _floor,
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.stairs_rounded, size: 20),
                                ),
                                items: floorOptions.map((f) {
                                  return DropdownMenuItem(
                                    value: f,
                                    child: Text('${loc.translate('floor')} $f'),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) setState(() => _floor = val);
                                },
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Room Category
                Text(
                  loc.translate('selectRoomType'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<RoomType>(
                  initialValue: _roomType,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.category_rounded, size: 20),
                  ),
                  items: RoomType.values.map((type) {
                    return DropdownMenuItem(
                      value: type,
                      child: Text(loc.roomTypeLabel(type.name)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _roomType = val;
                        if (widget.roomToEdit == null && !_rateManuallyEdited) {
                          final pricing = context.read<HotelProvider>().getPricingForType(val);
                          _bedCount = pricing.defaultBedCount;
                          _rateController.text = pricing.defaultRate.toStringAsFixed(0);
                        }
                      });
                    }
                  },
                ),

                const SizedBox(height: 16),

                // Rate Per Night
                Text(
                  loc.translate('ratePerNight'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _rateController,
                  onChanged: (_) => _rateManuallyEdited = true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.attach_money_rounded, size: 20),
                    hintText: '100.00',
                  ),
                  validator: (val) {
                    if (val == null || double.tryParse(val) == null || double.parse(val) <= 0) {
                      return loc.translate('enterValidRate');
                    }
                    return null;
                  },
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
                      onPressed: _isSubmitting ? null : _submit,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(isEditing ? Icons.check_rounded : Icons.add_rounded),
                      label: Text(isEditing ? loc.translate('save') : loc.translate('add')),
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
