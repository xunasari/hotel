import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/app_user.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/add_room_dialog.dart';
import '../widgets/bulk_add_rooms_dialog.dart';
import '../widgets/manage_floors_dialog.dart';
import '../widgets/permission_guard.dart';
import '../widgets/user_profile_button.dart';
import 'pricing_management_screen.dart';

class RoomManagementScreen extends StatefulWidget {
  const RoomManagementScreen({super.key});

  @override
  State<RoomManagementScreen> createState() => _RoomManagementScreenState();
}

class _RoomManagementScreenState extends State<RoomManagementScreen> {
  final _searchController = TextEditingController();
  int? _floorFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<HotelProvider>(context);
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final query = _searchController.text.toLowerCase().trim();
    final rooms = provider.allRooms.where((room) {
      if (query.isNotEmpty) {
        if (!room.roomNumber.toLowerCase().contains(query)) return false;
      }
      if (_floorFilter != null && room.floor != _floorFilter) return false;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.translate('manageRooms')),
        actions: [
          // Reset default 80 rooms action (Guarded: Owner only)
          IconButton(
            tooltip: loc.translate('reset'),
            icon: const Icon(Icons.restore_page_rounded),
            onPressed: () async {
              final canReset = await PermissionGuard.verifyOrPromptManager(
                context,
                permission: AppPermission.resetDatabase,
                actionTitle: loc.translate('reset'),
              );
              if (!canReset || !context.mounted) return;

              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(loc.translate('reset')),
                  content: Text(
                    loc.isArabic
                        ? 'هل تريد إعادة ضبط جميع الغرف إلى الـ 80 غرفة الافتراضية؟'
                        : 'Reset all rooms back to the default 80 rooms state?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(loc.translate('cancel')),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(loc.translate('confirm')),
                    ),
                  ],
                ),
              );

              if (confirm == true && context.mounted) {
                await provider.resetToDefaultRooms();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(loc.translate('dataResetSuccess')),
                      backgroundColor: AppTheme.statusEmptyGreen,
                    ),
                  );
                }
              }
            },
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: loc.translate('manageFloors'),
            icon: const Icon(Icons.layers_rounded),
            onPressed: () async {
              final canManage = await PermissionGuard.verifyOrPromptManager(
                context,
                permission: AppPermission.manageRooms,
                actionTitle: loc.translate('manageFloors'),
              );
              if (canManage && context.mounted) {
                showDialog(
                  context: context,
                  builder: (_) => const ManageFloorsDialog(),
                );
              }
            },
          ),
          IconButton(
            tooltip: loc.translate('centralizedPricing'),
            icon: const Icon(Icons.price_change_rounded),
            onPressed: () async {
              final canPrice = await PermissionGuard.verifyOrPromptManager(
                context,
                permission: AppPermission.overrideSeasonalPricing,
                actionTitle: loc.translate('centralizedPricing'),
              );
              if (canPrice && context.mounted) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PricingManagementScreen()),
                );
              }
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.playlist_add_rounded, size: 18),
            label: Text(loc.translate('bulkAddRooms')),
            onPressed: () async {
              final canAdd = await PermissionGuard.verifyOrPromptManager(
                context,
                permission: AppPermission.manageRooms,
                actionTitle: loc.translate('bulkAddRooms'),
              );
              if (canAdd && context.mounted) {
                showDialog(
                  context: context,
                  builder: (_) => const BulkAddRoomsDialog(),
                );
              }
            },
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              backgroundColor: AppTheme.accentGold,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(loc.translate('addNewRoom')),
            onPressed: () async {
              final canAdd = await PermissionGuard.verifyOrPromptManager(
                context,
                permission: AppPermission.manageRooms,
                actionTitle: loc.translate('addNewRoom'),
              );
              if (canAdd && context.mounted) {
                showDialog(
                  context: context,
                  builder: (_) => const AddRoomDialog(),
                );
              }
            },
          ),
          const SizedBox(width: 8),
          const UserProfileButton(),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Controls: Search & Floor Tabs
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search, size: 20),
                      hintText: loc.translate('searchHint'),
                      isDense: true,
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Floor Dropdown (dynamic floors)
                DropdownButton<int?>(
                  value: (_floorFilter != null && !provider.availableFloors.contains(_floorFilter))
                      ? null
                      : _floorFilter,
                  hint: Text(loc.translate('allFloors')),
                  items: [
                    DropdownMenuItem(value: null, child: Text(loc.translate('allFloors'))),
                    for (final f in provider.availableFloors)
                      DropdownMenuItem(value: f, child: Text('${loc.translate('floor')} $f')),
                  ],
                  onChanged: (val) => setState(() => _floorFilter = val),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Room Count Summary
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${loc.translate('totalRooms')}: ${rooms.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Rooms Table / List
            Expanded(
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListView.separated(
                  itemCount: rooms.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final room = rooms[index];

                    final Color statusColor;
                    final String statusText;
                    if (room.isEmpty) {
                      statusColor = AppTheme.statusEmptyGreen;
                      statusText = loc.translate('statusEmpty');
                    } else if (room.isOccupied) {
                      statusColor = AppTheme.statusOccupiedRed;
                      statusText = loc.translate('statusOccupied');
                    } else if (room.isReserved) {
                      statusColor = AppTheme.statusReservedBlue;
                      statusText = loc.translate('statusReserved');
                    } else {
                      statusColor = AppTheme.statusCleaningOrange;
                      statusText = loc.translate('statusCleaning');
                    }

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      leading: CircleAvatar(
                        backgroundColor: statusColor.withValues(alpha: isDark ? 0.25 : 0.12),
                        child: Text(
                          room.roomNumber,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      title: Row(
                        children: [
                          Text(
                            '${loc.translate('room')} ${room.roomNumber}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        '${loc.bedCountLabel(room.bedCount)} • ${loc.roomTypeLabel(room.type.name)} • ${loc.translate('floor')} ${room.floor} • ${loc.formatCurrency(room.nightlyRate)} / ${loc.translate('night')}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: loc.translate('edit'),
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            onPressed: () async {
                              final canEdit = await PermissionGuard.verifyOrPromptManager(
                                context,
                                permission: AppPermission.manageRooms,
                                actionTitle: '${loc.translate('edit')} ${loc.translate('room')} ${room.roomNumber}',
                              );
                              if (canEdit && context.mounted) {
                                showDialog(
                                  context: context,
                                  builder: (_) => AddRoomDialog(roomToEdit: room),
                                );
                              }
                            },
                          ),
                          IconButton(
                            tooltip: loc.translate('delete'),
                            icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppTheme.statusOccupiedRed),
                            onPressed: () async {
                              final canDelete = await PermissionGuard.verifyOrPromptManager(
                                context,
                                permission: AppPermission.deleteRoom,
                                actionTitle: '${loc.translate('delete')} ${loc.translate('room')} ${room.roomNumber}',
                              );
                              if (!canDelete || !context.mounted) return;

                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(loc.translate('confirmDeleteRoom')),
                                  content: Text(
                                    loc.translate('deleteRoomWarning').replaceAll('{room}', room.roomNumber),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, false),
                                      child: Text(loc.translate('cancel')),
                                    ),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(backgroundColor: AppTheme.statusOccupiedRed),
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: Text(loc.translate('delete')),
                                    ),
                                  ],
                                ),
                              );

                              if (confirm == true && context.mounted) {
                                final deleted = await provider.deleteRoom(room.id);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        deleted
                                            ? loc.translate('roomDeleted')
                                            : loc.translate('cannotDeleteOccupiedRoom'),
                                      ),
                                      backgroundColor:
                                          deleted ? Colors.red.shade700 : Colors.orange.shade800,
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
