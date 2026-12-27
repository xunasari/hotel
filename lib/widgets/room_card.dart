import 'package:flutter/material.dart';
import '../localization/app_localizations.dart';
import '../models/room.dart';
import '../theme/app_theme.dart';

class RoomCard extends StatefulWidget {
  final Room room;
  final VoidCallback onTap;
  final bool isCompact;

  const RoomCard({
    super.key,
    required this.room,
    required this.onTap,
    this.isCompact = true,
  });

  @override
  State<RoomCard> createState() => _RoomCardState();
}

class _RoomCardState extends State<RoomCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final room = widget.room;
    final isCompact = widget.isCompact;

    // Status colors: Green (Empty), Red (Occupied), Blue (Reserved), Amber (Cleaning)
    final Color statusColor;
    final Color statusBg;
    final String statusText;
    final IconData statusIcon;

    switch (room.status) {
      case RoomStatus.empty:
        statusColor = AppTheme.statusEmptyGreen;
        statusBg = isDark
            ? AppTheme.statusEmptyGreen.withValues(alpha: 0.15)
            : AppTheme.statusEmptyBg;
        statusText = loc.translate('statusEmpty');
        statusIcon = Icons.check_circle_outline_rounded;
        break;
      case RoomStatus.occupied:
        statusColor = AppTheme.statusOccupiedRed;
        statusBg = isDark
            ? AppTheme.statusOccupiedRed.withValues(alpha: 0.15)
            : AppTheme.statusOccupiedBg;
        statusText = loc.translate('statusOccupied');
        statusIcon = Icons.hotel_rounded;
        break;
      case RoomStatus.reserved:
        statusColor = AppTheme.statusReservedBlue;
        statusBg = isDark
            ? AppTheme.statusReservedBlue.withValues(alpha: 0.18)
            : AppTheme.statusReservedBg;
        statusText = loc.translate('statusReserved');
        statusIcon = Icons.bookmark_rounded;
        break;
      case RoomStatus.cleaning:
        statusColor = AppTheme.statusCleaningOrange;
        statusBg = isDark
            ? AppTheme.statusCleaningOrange.withValues(alpha: 0.15)
            : AppTheme.statusCleaningBg;
        statusText = loc.translate('statusCleaning');
        statusIcon = Icons.cleaning_services_rounded;
        break;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _isHovered ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(isCompact ? 12 : 16),
          border: Border.all(
            color: _isHovered
                ? statusColor.withValues(alpha: 0.85)
                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            width: _isHovered ? 1.8 : 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: _isHovered
                  ? statusColor.withValues(alpha: 0.22)
                  : Colors.black.withValues(alpha: isDark ? 0.25 : 0.03),
              blurRadius: _isHovered ? 10 : 4,
              offset: Offset(0, _isHovered ? 4 : 1.5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(isCompact ? 12 : 16),
            child: Padding(
              padding: EdgeInsets.all(isCompact ? 10.0 : 14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Row 1: Room Number & Status Badge
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Room Number
                      Expanded(
                        child: Text(
                          '${room.roomNumber} · F${room.floor}',
                          style: TextStyle(
                            fontSize: isCompact ? 16 : 19,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.4,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),

                      // Status Badge (Green=Empty, Red=Occupied, Blue=Reserved, Orange=Cleaning)
                      Flexible(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isCompact ? 6 : 7,
                            vertical: isCompact ? 2.5 : 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: statusColor.withValues(alpha: 0.45), width: 0.9),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: isCompact ? 6 : 7,
                                height: isCompact ? 6 : 7,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 3.5),
                              Icon(statusIcon, size: isCompact ? 10 : 11, color: statusColor),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  statusText,
                                  style: TextStyle(
                                    fontSize: isCompact ? 9.5 : 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: statusColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: isCompact ? 4 : 6),

                  // Row 2: Bed Count & Category
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 5 : 7,
                          vertical: isCompact ? 1.5 : 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.single_bed_rounded,
                              size: isCompact ? 12 : 14,
                              color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              loc.bedCountLabel(room.bedCount),
                              style: TextStyle(
                                fontSize: isCompact ? 10 : 11.5,
                                fontWeight: FontWeight.w600,
                                color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          loc.roomTypeLabel(room.type.name),
                          style: TextStyle(
                            fontSize: isCompact ? 10 : 11,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  // Row 3: Guest Info or Rate
                  if (room.isOccupied && room.guest != null) ...[
                    SizedBox(height: isCompact ? 4 : 6),
                    Row(
                      children: [
                        Icon(
                          Icons.person_rounded,
                          size: isCompact ? 12 : 13,
                          color: AppTheme.accentGold,
                        ),
                        const SizedBox(width: 3.5),
                        Expanded(
                          child: Text(
                            room.guest!.name,
                            style: TextStyle(
                              fontSize: isCompact ? 11 : 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ] else if (room.isReserved && room.guest != null) ...[
                    SizedBox(height: isCompact ? 4 : 6),
                    Row(
                      children: [
                        Icon(
                          Icons.bookmark_added_rounded,
                          size: isCompact ? 12 : 13,
                          color: AppTheme.statusReservedBlue,
                        ),
                        const SizedBox(width: 3.5),
                        Expanded(
                          child: Text(
                            room.guest!.name,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.statusReservedBlue,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    SizedBox(height: isCompact ? 4 : 6),
                    Text(
                      '${loc.formatCurrency(room.nightlyRate)} / ${loc.translate('night')}',
                      style: TextStyle(
                        fontSize: isCompact ? 10.5 : 11.5,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  SizedBox(height: isCompact ? 4 : 6),

                  // Row 4: Bottom Divider & Running Bill Total
                  Container(
                    padding: EdgeInsets.only(top: isCompact ? 5 : 7),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                          width: 1,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          loc.translate('currentBill'),
                          style: TextStyle(
                            fontSize: isCompact ? 10 : 11,
                            fontWeight: FontWeight.w500,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                          ),
                        ),
                        Text(
                          loc.formatCurrency(room.runningBillTotal),
                          style: TextStyle(
                            fontSize: isCompact ? 12.5 : 14,
                            fontWeight: FontWeight.bold,
                            color: room.runningBillTotal > 0
                                ? (isDark ? AppTheme.accentGoldLight : AppTheme.accentGold)
                                : (isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
