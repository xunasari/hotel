import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/room.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';

class BulkAddRoomsDialog extends StatefulWidget {
  const BulkAddRoomsDialog({super.key});

  @override
  State<BulkAddRoomsDialog> createState() => _BulkAddRoomsDialogState();
}

class _BulkAddRoomsDialogState extends State<BulkAddRoomsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _floorController;
  late final TextEditingController _prefixController;
  late final TextEditingController _startController;
  late final TextEditingController _endController;
  late final TextEditingController _rateController;

  RoomType _roomType = RoomType.single;
  int _bedCount = 1;
  bool _skipDuplicates = false;
  bool _isSubmitting = false;
  bool _rateManuallyEdited = false;

  @override
  void initState() {
    super.initState();
    final provider = context.read<HotelProvider>();
    final nextFloor = provider.availableFloors.isEmpty
        ? 1
        : (provider.availableFloors.last + 1);
    _floorController = TextEditingController(text: '$nextFloor');
    _prefixController = TextEditingController();
    _startController = TextEditingController(text: '${nextFloor * 100 + 1}');
    _endController = TextEditingController(text: '${nextFloor * 100 + 20}');
    final defaultRate = provider.getDefaultRateForRoomType(_roomType);
    _rateController = TextEditingController(text: defaultRate.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _floorController.dispose();
    _prefixController.dispose();
    _startController.dispose();
    _endController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  void _onFloorChanged(String val) {
    final floorNum = int.tryParse(val.trim());
    if (floorNum != null && floorNum >= 1 && floorNum <= 100 && _prefixController.text.trim().isEmpty) {
      setState(() {
        _startController.text = '${floorNum * 100 + 1}';
        _endController.text = '${floorNum * 100 + 20}';
      });
    } else {
      setState(() {});
    }
  }

  List<String> _generatePreviewNumbers() {
    final start = int.tryParse(_startController.text.trim());
    final end = int.tryParse(_endController.text.trim());
    if (start == null || end == null || end < start || (end - start + 1) > 200) {
      return const [];
    }
    final prefix = _prefixController.text.trim();
    return List.generate(end - start + 1, (i) => '$prefix${start + i}');
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final floor = int.tryParse(_floorController.text.trim()) ?? 1;
    final start = int.tryParse(_startController.text.trim()) ?? 101;
    final end = int.tryParse(_endController.text.trim()) ?? 110;
    final rate = double.tryParse(_rateController.text.trim());

    setState(() => _isSubmitting = true);
    final provider = context.read<HotelProvider>();
    final loc = AppLocalizations.of(context);

    final result = await provider.bulkCreateRooms(
      floor: floor,
      prefix: _prefixController.text.trim(),
      startNumber: start,
      endNumber: end,
      roomType: _roomType,
      bedCount: _bedCount,
      nightlyRate: rate,
      skipDuplicates: _skipDuplicates,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.success) {
      Navigator.pop(context, true);
      final msg = loc
          .translate('bulkCreatedSuccess')
          .replaceAll('{count}', '${result.createdRooms.length}')
          .replaceAll('{floor}', '$floor');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppTheme.statusEmptyGreen,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.errorMessage ?? loc.translate('roomAlreadyExists')),
          backgroundColor: AppTheme.statusOccupiedRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HotelProvider>();
    final loc = AppLocalizations.of(context);
    final candidates = _generatePreviewNumbers();
    final existingMap = {
      for (final r in provider.allRooms) r.roomNumber.trim(): r,
    };
    final duplicateNums = candidates.where((c) => existingMap.containsKey(c)).toList();
    final protectedNums = duplicateNums
        .where((c) => existingMap[c]!.isOccupied || existingMap[c]!.isReserved)
        .toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.accentGold.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.playlist_add_rounded, color: AppTheme.accentGold),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        loc.translate('bulkAddRooms'),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Floor & Prefix
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _floorController,
                        keyboardType: TextInputType.number,
                        onChanged: _onFloorChanged,
                        decoration: InputDecoration(
                          labelText: loc.translate('floorNumberLabel'),
                          prefixIcon: const Icon(Icons.stairs_rounded, size: 18),
                        ),
                        validator: (val) {
                          final parsed = int.tryParse(val?.trim() ?? '');
                          if (parsed == null || parsed < 1 || parsed > 100) {
                            return '1 - 100';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _prefixController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: loc.translate('roomPrefixLabel'),
                          hintText: 'e.g. VIP-, F5-',
                          prefixIcon: const Icon(Icons.tag_rounded, size: 18),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Start & End Number Range
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _startController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: loc.translate('startNumberLabel'),
                        ),
                        validator: (val) {
                          final s = int.tryParse(val?.trim() ?? '');
                          if (s == null || s < 0) return 'Invalid';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _endController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: loc.translate('endNumberLabel'),
                        ),
                        validator: (val) {
                          final s = int.tryParse(_startController.text.trim()) ?? 0;
                          final e = int.tryParse(val?.trim() ?? '');
                          if (e == null || e < s || (e - s + 1) > 200) {
                            return 'Max 200 / range';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Room Type & Bed Capacity & Base Price
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<RoomType>(
                        initialValue: _roomType,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: loc.translate('selectRoomType'),
                        ),
                        items: RoomType.values
                            .map((t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(loc.roomTypeLabel(t.name)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _roomType = val;
                              final pricing = provider.getPricingForType(val);
                              _bedCount = pricing.defaultBedCount;
                              if (!_rateManuallyEdited) {
                                _rateController.text = pricing.defaultRate.toStringAsFixed(0);
                              }
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<int>(
                        initialValue: _bedCount,
                        decoration: InputDecoration(
                          labelText: loc.translate('selectBedCount'),
                        ),
                        items: [1, 2, 3, 4, 5, 6]
                            .map((c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(loc.bedCountLabel(c)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _bedCount = val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _rateController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => _rateManuallyEdited = true,
                  decoration: InputDecoration(
                    labelText: loc.translate('ratePerNight'),
                    prefixIcon: const Icon(Icons.attach_money_rounded, size: 18),
                  ),
                  validator: (val) {
                    final r = double.tryParse(val?.trim() ?? '');
                    if (r == null || r <= 0) return loc.translate('enterValidRate');
                    return null;
                  },
                ),

                const SizedBox(height: 12),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _skipDuplicates,
                  onChanged: (val) => setState(() => _skipDuplicates = val),
                  title: Text(
                    loc.translate('skipDuplicatesToggle'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),

                // Live Preview & Duplicate / Reservation Safety Banner
                if (candidates.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (duplicateNums.isNotEmpty && !_skipDuplicates
                              ? Colors.orange
                              : AppTheme.statusEmptyGreen)
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (duplicateNums.isNotEmpty && !_skipDuplicates
                                ? Colors.orange
                                : AppTheme.statusEmptyGreen)
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${loc.translate('bulkPreviewTitle')}: ${candidates.first} .. ${candidates.last} (${candidates.length})',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        if (duplicateNums.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${loc.translate('bulkDuplicateWarning').replaceAll('{count}', '${duplicateNums.length}')}'
                            '${protectedNums.isNotEmpty ? ' • ${protectedNums.length} occupied/reserved protected' : ''}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.orange.shade800,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 20),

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
                        backgroundColor: AppTheme.accentGold,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _isSubmitting ? null : _submit,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.done_all_rounded),
                      label: Text(loc.translate('bulkAddRooms')),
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
