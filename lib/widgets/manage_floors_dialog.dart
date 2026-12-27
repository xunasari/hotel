import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';

class ManageFloorsDialog extends StatefulWidget {
  const ManageFloorsDialog({super.key});

  @override
  State<ManageFloorsDialog> createState() => _ManageFloorsDialogState();
}

class _ManageFloorsDialogState extends State<ManageFloorsDialog> {
  final _floorController = TextEditingController();
  final _labelController = TextEditingController();
  final _expandController = TextEditingController(text: '20');
  bool _isBusy = false;

  @override
  void dispose() {
    _floorController.dispose();
    _labelController.dispose();
    _expandController.dispose();
    super.dispose();
  }

  Future<void> _addSingleFloor() async {
    final num = int.tryParse(_floorController.text.trim());
    if (num == null || num < 1 || num > 100) return;

    setState(() => _isBusy = true);
    final provider = context.read<HotelProvider>();
    final loc = AppLocalizations.of(context);
    await provider.addFloor(
      floorNumber: num,
      label: _labelController.text.trim().isNotEmpty ? _labelController.text.trim() : null,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    _floorController.clear();
    _labelController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(loc.translate('floorAdded')),
        backgroundColor: AppTheme.statusEmptyGreen,
      ),
    );
  }

  Future<void> _expandFloors() async {
    final target = int.tryParse(_expandController.text.trim());
    if (target == null || target < 1 || target > 100) return;

    setState(() => _isBusy = true);
    final provider = context.read<HotelProvider>();
    final loc = AppLocalizations.of(context);
    await provider.expandFloorsTo(target);
    if (!mounted) return;
    setState(() => _isBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(loc.translate('floorAdded')),
        backgroundColor: AppTheme.statusEmptyGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HotelProvider>();
    final loc = AppLocalizations.of(context);
    final floors = provider.floors;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryNavy.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.layers_rounded, color: AppTheme.primaryNavy),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loc.translate('manageFloors'),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${floors.length} ${loc.translate('floor')}',
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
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
              const SizedBox(height: 16),

              // Quick Expand Up To N Floors (e.g. 20+ floors)
              Card(
                elevation: 0,
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.translate('expandFloors'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          SizedBox(
                            width: 110,
                            child: TextField(
                              controller: _expandController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                isDense: true,
                                border: OutlineInputBorder(),
                                hintText: '20',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isBusy ? null : _expandFloors,
                              icon: const Icon(Icons.unfold_more_rounded, size: 18),
                              label: Text(loc.translate('expandFloorsBtn')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Add Single Custom Floor
              Row(
                children: [
                  SizedBox(
                    width: 140,
                    child: TextField(
                      controller: _floorController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        isDense: true,
                        border: const OutlineInputBorder(),
                        labelText: loc.translate('floorNumberLabel'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _labelController,
                      decoration: InputDecoration(
                        isDense: true,
                        border: const OutlineInputBorder(),
                        labelText: loc.translate('floor'),
                        hintText: 'e.g. VIP Executive Level',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _isBusy ? null : _addSingleFloor,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(loc.translate('addCustomFloor')),
                  ),
                ],
              ),

              const Divider(height: 24),

              // Dynamic Floors List
              Expanded(
                child: ListView.separated(
                  itemCount: floors.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final f = floors[index];
                    final roomCount = f.totalRooms ?? 0;
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: AppTheme.primaryNavy.withValues(alpha: 0.12),
                        child: Text(
                          '${f.floorNumber}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                      ),
                      title: Text(
                        f.localizedLabel(loc.locale.languageCode),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${loc.translate('totalRooms')}: $roomCount • ${loc.translate('statusOccupied')}: ${f.occupiedRooms ?? 0} • ${loc.translate('statusReserved')}: ${f.reservedRooms ?? 0}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: IconButton(
                        tooltip: loc.translate('delete'),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: roomCount == 0 ? AppTheme.statusOccupiedRed : Colors.grey,
                        ),
                        onPressed: () async {
                          if (roomCount > 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(loc.translate('floorHasRoomsWarning')),
                                backgroundColor: Colors.orange.shade700,
                              ),
                            );
                            return;
                          }
                          await provider.deleteFloor(f.floorNumber);
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
