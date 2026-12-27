import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/app_user.dart';
import '../models/order_item.dart';
import '../models/room.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/add_order_dialog.dart';
import '../widgets/add_room_dialog.dart';
import '../widgets/check_in_dialog.dart';
import '../widgets/folio_detail_dialog.dart';
import '../widgets/invoice_dialog.dart';
import '../widgets/manager_adjustment_slider_dialog.dart';
import '../widgets/permission_guard.dart';
import '../widgets/reserve_room_dialog.dart';
import '../widgets/user_profile_button.dart';

class RoomDetailScreen extends StatelessWidget {
  final String roomId;

  const RoomDetailScreen({super.key, required this.roomId});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<HotelProvider>(context);
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final room = provider.getRoomById(roomId);
    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: Text(loc.translate('room'))),
        body: Center(child: Text(loc.translate('noGuest'))),
      );
    }

    final dateFormat = DateFormat('yyyy-MM-dd HH:mm');

    // Status styling
    final Color statusColor;
    final String statusText;
    switch (room.status) {
      case RoomStatus.empty:
        statusColor = AppTheme.statusEmptyGreen;
        statusText = loc.translate('statusEmpty');
        break;
      case RoomStatus.occupied:
        statusColor = AppTheme.statusOccupiedRed;
        statusText = loc.translate('statusOccupied');
        break;
      case RoomStatus.reserved:
        statusColor = AppTheme.statusReservedBlue;
        statusText = loc.translate('statusReserved');
        break;
      case RoomStatus.cleaning:
        statusColor = AppTheme.statusCleaningOrange;
        statusText = loc.translate('statusCleaning');
        break;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${loc.translate('room')} ${room.roomNumber}'),
        actions: [
          // Edit Room (Guarded)
          IconButton(
            tooltip: loc.translate('editRoom'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final canEdit = await PermissionGuard.verifyOrPromptManager(
                context,
                permission: AppPermission.manageRooms,
                actionTitle: '${loc.translate('editRoom')} ${room.roomNumber}',
              );
              if (canEdit && context.mounted) {
                showDialog(
                  context: context,
                  builder: (_) => AddRoomDialog(roomToEdit: room),
                );
              }
            },
          ),
          // Delete Room (Guarded: Owner only)
          IconButton(
            tooltip: loc.translate('delete'),
            icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.statusOccupiedRed),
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
                  if (deleted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(loc.translate('roomDeleted')),
                        backgroundColor: Colors.red.shade700,
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(loc.translate('cannotDeleteOccupiedRoom')),
                        backgroundColor: Colors.orange.shade800,
                      ),
                    );
                  }
                }
              }
            },
          ),
          const SizedBox(width: 4),
          const UserProfileButton(),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 900;

          final mainContent = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Card
              _buildHeaderCard(context, room, loc, statusColor, statusText, isDark),
              const SizedBox(height: 16),

              // Guest Card (if occupied)
              if (room.isOccupied && room.guest != null) ...[
                _buildGuestCard(context, room, loc, isDark, dateFormat),
                const SizedBox(height: 16),
              ],

              // Reservation Card (if reserved)
              if (room.isReserved && room.guest != null) ...[
                _buildReservationCard(context, room, loc, isDark, dateFormat),
                const SizedBox(height: 16),
              ],

              // Consumed Items (Food, Drinks, Services)
              _buildConsumedItemsCard(context, room, loc, isDark, dateFormat, provider),
            ],
          );

          final billSidebar = _buildBillSummaryCard(context, room, loc, isDark, provider);

          if (isDesktop) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: mainContent),
                  const SizedBox(width: 20),
                  Expanded(flex: 2, child: billSidebar),
                ],
              ),
            );
          } else {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  mainContent,
                  const SizedBox(height: 16),
                  billSidebar,
                ],
              ),
            );
          }
        },
      ),
    );
  }

  Widget _buildHeaderCard(
    BuildContext context,
    Room room,
    AppLocalizations loc,
    Color statusColor,
    String statusText,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Room Number & Type
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        room.roomNumber,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.roomTypeLabel(room.type.name),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.single_bed_rounded, size: 16, color: Colors.grey.shade600),
                          const SizedBox(width: 4),
                          Text(
                            loc.bedCountLabel(room.bedCount),
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                          ),
                          const SizedBox(width: 12),
                          Icon(Icons.stairs_rounded, size: 16, color: Colors.grey.shade600),
                          const SizedBox(width: 4),
                          Text(
                            '${loc.translate('floor')} ${room.floor}',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),

              // Status Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),

          // Quick Action Bar
          Row(
            children: [
              if (room.isEmpty) ...[
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.statusEmptyGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final canCheckIn = await PermissionGuard.verifyOrPromptManager(
                        context,
                        permission: AppPermission.checkInGuest,
                        actionTitle: loc.translate('actionCheckIn'),
                      );
                      if (canCheckIn && context.mounted) {
                        showDialog(
                          context: context,
                          builder: (_) => CheckInDialog(room: room),
                        );
                      }
                    },
                    icon: const Icon(Icons.login_rounded),
                    label: Text(loc.translate('actionCheckIn')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.statusReservedBlue,
                      side: const BorderSide(color: AppTheme.statusReservedBlue, width: 1.5),
                    ),
                    onPressed: () async {
                      final canReserve = await PermissionGuard.verifyOrPromptManager(
                        context,
                        permission: AppPermission.reserveRoom,
                        actionTitle: loc.translate('actionReserve'),
                      );
                      if (canReserve && context.mounted) {
                        showDialog(
                          context: context,
                          builder: (_) => ReserveRoomDialog(room: room),
                        );
                      }
                    },
                    icon: const Icon(Icons.bookmark_add_rounded),
                    label: Text(loc.translate('actionReserve')),
                  ),
                ),
              ] else if (room.isReserved) ...[
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.statusEmptyGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final canCheckIn = await PermissionGuard.verifyOrPromptManager(
                        context,
                        permission: AppPermission.checkInGuest,
                        actionTitle: loc.translate('checkInReserved'),
                      );
                      if (canCheckIn && context.mounted) {
                        showDialog(
                          context: context,
                          builder: (_) => CheckInDialog(room: room),
                        );
                      }
                    },
                    icon: const Icon(Icons.login_rounded),
                    label: Text(loc.translate('checkInReserved')),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: loc.translate('edit'),
                  icon: const Icon(Icons.edit_calendar_rounded, color: AppTheme.statusReservedBlue),
                  onPressed: () async {
                    final canReserve = await PermissionGuard.verifyOrPromptManager(
                      context,
                      permission: AppPermission.reserveRoom,
                      actionTitle: loc.translate('edit'),
                    );
                    if (canReserve && context.mounted) {
                      showDialog(
                        context: context,
                        builder: (_) => ReserveRoomDialog(room: room),
                      );
                    }
                  },
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: loc.translate('actionCancelReservation'),
                  icon: const Icon(Icons.cancel_outlined, color: AppTheme.statusOccupiedRed),
                  onPressed: () async {
                    final canCancel = await PermissionGuard.verifyOrPromptManager(
                      context,
                      permission: AppPermission.reserveRoom,
                      actionTitle: loc.translate('actionCancelReservation'),
                    );
                    if (!canCancel || !context.mounted) return;

                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(loc.translate('actionCancelReservation')),
                        content: Text(
                          loc.isArabic
                              ? 'هل أنت متأكد من رغبتك في إلغاء حجز الغرفة ${room.roomNumber}؟'
                              : 'Are you sure you want to cancel the reservation for Room ${room.roomNumber}?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text(loc.translate('cancel')),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.statusOccupiedRed),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(loc.translate('confirm')),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true && context.mounted) {
                      final provider = Provider.of<HotelProvider>(context, listen: false);
                      await provider.cancelReservation(room.id);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(loc.translate('reservationCancelled')),
                            backgroundColor: AppTheme.statusEmptyGreen,
                          ),
                        );
                      }
                    }
                  },
                ),
              ] else if (room.isOccupied) ...[
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentGold,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => AddOrderDialog(room: room),
                      );
                    },
                    icon: const Icon(Icons.add_shopping_cart_rounded),
                    label: Text(loc.translate('quickAddServices')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.statusOccupiedRed,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final canCheckout = await PermissionGuard.verifyOrPromptManager(
                        context,
                        permission: AppPermission.checkOutGuest,
                        actionTitle: loc.translate('actionCheckOut'),
                      );
                      if (canCheckout && context.mounted) {
                        showDialog(
                          context: context,
                          builder: (_) => InvoiceDialog(room: room, isCheckoutAction: true),
                        );
                      }
                    },
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(loc.translate('actionCheckOut')),
                  ),
                ),
              ] else if (room.isCleaning) ...[
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.statusCleaningOrange,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      final provider = Provider.of<HotelProvider>(context, listen: false);
                      await provider.markRoomClean(room.id);
                    },
                    icon: const Icon(Icons.cleaning_services_rounded),
                    label: Text(loc.translate('actionClean')),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGuestCard(
    BuildContext context,
    Room room,
    AppLocalizations loc,
    bool isDark,
    DateFormat dateFormat,
  ) {
    final guest = room.guest!;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person_pin_rounded, color: AppTheme.accentGold, size: 22),
              const SizedBox(width: 8),
              Text(
                loc.translate('guestName'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      guest.name,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    if (guest.phone != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${loc.translate('guestPhone')}: ${guest.phone}',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                    if (guest.idNumber != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${loc.translate('guestId')}: ${guest.idNumber}',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${loc.translate('checkInDate')}:',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    ),
                    Text(
                      dateFormat.format(guest.checkInDate),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.accentGold.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${room.stayNights} ${room.stayNights == 1 ? loc.translate('night') : loc.translate('nights')}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppTheme.accentGoldLight : AppTheme.accentGold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (guest.notes != null && guest.notes!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      guest.notes!,
                      style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReservationCard(
    BuildContext context,
    Room room,
    AppLocalizations loc,
    bool isDark,
    DateFormat dateFormat,
  ) {
    final guest = room.guest!;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.bookmark_added_rounded, color: AppTheme.statusReservedBlue, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    loc.translate('reservationTitle'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.statusReservedBlue.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  loc.translate('statusReserved'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.statusReservedBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      guest.name,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    if (guest.phone != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${loc.translate('guestPhone')}: ${guest.phone}',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${loc.translate('expectedArrival')}:',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    ),
                    Text(
                      dateFormat.format(guest.checkInDate),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (guest.notes != null && guest.notes!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 16, color: AppTheme.statusReservedBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      guest.notes!,
                      style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConsumedItemsCard(
    BuildContext context,
    Room room,
    AppLocalizations loc,
    bool isDark,
    DateFormat dateFormat,
    HotelProvider provider,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.restaurant_menu_rounded, color: AppTheme.accentGold, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    loc.translate('consumedItems'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ],
              ),
              if (room.isOccupied)
                TextButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => AddOrderDialog(room: room),
                    );
                  },
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  label: Text(loc.translate('add')),
                ),
            ],
          ),
          const SizedBox(height: 12),

          if (room.orders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.room_service_outlined, size: 40, color: Colors.grey.shade400),
                    const SizedBox(height: 8),
                    Text(
                      loc.translate('noItemsLogged'),
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: room.orders.length,
              separatorBuilder: (_, _) => const Divider(height: 12),
              itemBuilder: (context, index) {
                final item = room.orders[index];
                return Row(
                  children: [
                    _categoryIcon(item.category),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.localizedTitle(loc.locale.languageCode),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          Text(
                            dateFormat.format(item.timestamp),
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Quantity adjuster
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          iconSize: 18,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () async {
                            final authorized = await PermissionGuard.verifyOrPromptManager(
                              context,
                              permission: AppPermission.modifyBilledOrders,
                              actionTitle:
                                  '${loc.translate('modifyOrderItem')}: ${item.localizedTitle(loc.locale.languageCode)}',
                            );
                            if (!authorized || !context.mounted) return;
                            if (item.quantity > 1) {
                              await provider.updateOrderQuantity(room.id, item.id, item.quantity - 1);
                            } else {
                              await provider.removeOrderItem(room.id, item.id);
                            }
                          },
                        ),
                        Text(
                          '${item.quantity}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        IconButton(
                          iconSize: 18,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () async {
                            final authorized = await PermissionGuard.verifyOrPromptManager(
                              context,
                              permission: AppPermission.modifyBilledOrders,
                              actionTitle:
                                  '${loc.translate('modifyOrderItem')}: ${item.localizedTitle(loc.locale.languageCode)}',
                            );
                            if (!authorized || !context.mounted) return;
                            await provider.updateOrderQuantity(room.id, item.id, item.quantity + 1);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    // Total Price
                    Text(
                      loc.formatCurrency(item.totalPrice),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(width: 8),
                    // Delete item button
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.grey),
                      onPressed: () async {
                        final authorized = await PermissionGuard.verifyOrPromptManager(
                          context,
                          permission: AppPermission.modifyBilledOrders,
                          actionTitle:
                              '${loc.translate('modifyOrderItem')}: ${item.localizedTitle(loc.locale.languageCode)}',
                        );
                        if (!authorized || !context.mounted) return;
                        await provider.removeOrderItem(room.id, item.id);
                      },
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildBillSummaryCard(
    BuildContext context,
    Room room,
    AppLocalizations loc,
    bool isDark,
    HotelProvider provider,
  ) {
    final activeFolio = provider.getActiveFolioForRoom(room.roomNumber);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                loc.translate('runningBill'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              IconButton(
                tooltip: loc.translate('printInvoice'),
                icon: const Icon(Icons.receipt_outlined),
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => InvoiceDialog(room: room),
                  );
                },
              ),
            ],
          ),

          if (activeFolio != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: activeFolio.isSettled
                    ? Colors.green.withValues(alpha: 0.1)
                    : Colors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: activeFolio.isSettled ? Colors.green.shade400 : Colors.amber.shade700,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${loc.translate('folioId')}: ${activeFolio.invoiceNumber}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    activeFolio.isSettled ? loc.translate('isSettled') : '${loc.translate('balanceDue')}: ${loc.formatCurrency(activeFolio.balanceDue)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: activeFolio.isSettled ? Colors.green.shade800 : Colors.red.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Lines
          _billRow(
            title: '${loc.translate('stayCharges')} (${room.stayNights} × ${loc.formatCurrency(activeFolio?.effectiveNightlyRate ?? room.nightlyRate)})',
            amount: activeFolio != null ? activeFolio.roomStayTotal : room.roomStayCost,
            loc: loc,
          ),
          const SizedBox(height: 8),
          _billRow(
            title: loc.translate('foodCharges'),
            amount: activeFolio != null ? activeFolio.foodBeverageTotal : room.foodTotal,
            loc: loc,
          ),
          const SizedBox(height: 8),
          _billRow(
            title: loc.translate('transportRevenue'),
            amount: activeFolio != null ? activeFolio.transportationTotal : 0.0,
            loc: loc,
          ),
          const SizedBox(height: 8),
          _billRow(
            title: loc.translate('serviceCharges'),
            amount: activeFolio != null
                ? (activeFolio.laundryTotal + activeFolio.extraFeesTotal)
                : room.servicesTotal,
            loc: loc,
          ),

          if (activeFolio != null && activeFolio.manualExtraChargeAmount > 0) ...[
            const SizedBox(height: 8),
            _billRow(
              title: '${loc.translate('extraChargesTitle')} (+${activeFolio.extraChargePercentage.toInt()}%)',
              amount: activeFolio.manualExtraChargeAmount,
              loc: loc,
              color: Colors.deepOrange,
              prefix: '+',
            ),
          ],

          if (activeFolio != null && activeFolio.campaignSurchargeAmount > 0) ...[
            const SizedBox(height: 8),
            _billRow(
              title: '${loc.translate('campaignSurcharge')}${activeFolio.appliedCampaignTitle != null ? " (${activeFolio.appliedCampaignTitle})" : ""}',
              amount: activeFolio.campaignSurchargeAmount,
              loc: loc,
              color: Colors.deepOrange,
              prefix: '+',
            ),
          ],

          if (activeFolio != null && activeFolio.effectiveDiscountAmount > 0) ...[
            const SizedBox(height: 8),
            _billRow(
              title: '${loc.translate('managerDiscountTitle')}${activeFolio.discountPercentage > 0 ? " (-${activeFolio.discountPercentage.toInt()}%)" : ""}${activeFolio.campaignDiscountAmount > 0 ? " [${loc.translate('campaignDiscount')}]" : ""}',
              amount: activeFolio.effectiveDiscountAmount,
              loc: loc,
              color: Colors.green,
              prefix: '-',
            ),
          ],

          const Divider(height: 24),

          // Total
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                loc.translate('totalDue'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Text(
                loc.formatCurrency(activeFolio != null ? activeFolio.grandTotal : room.runningBillTotal),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.accentGold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // View Full Folio & Payments Button
          if (activeFolio != null) ...[
            FilledButton.icon(
              icon: const Icon(Icons.account_balance_wallet_rounded, size: 18),
              label: Text(loc.translate('viewFolio')),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => FolioDetailDialog(folioId: activeFolio.id),
                );
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: Text(loc.translate('managerDiscountAndCharges')),
              onPressed: () => ManagerAdjustmentSliderDialog.show(
                context,
                folio: activeFolio,
              ),
            ),
            const SizedBox(height: 8),
          ],

          // Action invoice
          OutlinedButton.icon(
            icon: const Icon(Icons.print_rounded, size: 18),
            label: Text(loc.translate('printInvoice')),
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => InvoiceDialog(room: room),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _billRow({
    required String title,
    required double amount,
    required AppLocalizations loc,
    Color? color,
    String? prefix,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(fontSize: 13, color: color),
          ),
        ),
        Text(
          '${prefix ?? ""}${loc.formatCurrency(amount)}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _categoryIcon(OrderCategory cat) {
    switch (cat) {
      case OrderCategory.food:
        return Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.lunch_dining_rounded, size: 18, color: Colors.orange),
        );
      case OrderCategory.drink:
        return Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.blue.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.local_cafe_rounded, size: 18, color: Colors.blue),
        );
      case OrderCategory.service:
        return Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.purple.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.room_service_rounded, size: 18, color: Colors.purple),
        );
      case OrderCategory.other:
        return Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.grey.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.more_horiz_rounded, size: 18, color: Colors.grey),
        );
    }
  }
}
