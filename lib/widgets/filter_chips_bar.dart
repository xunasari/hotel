import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/room.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';

class FilterChipsBar extends StatelessWidget {
  final TextEditingController searchController;

  const FilterChipsBar({
    super.key,
    required this.searchController,
  });

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<HotelProvider>(context);
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
          // Row 1: Search bar + clear button
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: searchController,
                  onChanged: (val) => provider.setSearchQuery(val),
                  decoration: InputDecoration(
                    hintText: loc.translate('searchHint'),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              searchController.clear();
                              provider.setSearchQuery('');
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ),
              if (provider.searchQuery.isNotEmpty ||
                  provider.statusFilter != null ||
                  provider.floorFilter != null ||
                  provider.bedFilter != null) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () {
                    searchController.clear();
                    provider.clearFilters();
                  },
                  icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                  label: Text(loc.translate('reset')),
                ),
              ],
            ],
          ),

          const SizedBox(height: 12),

          // Row 2: Status Filter Chips & Floor Dropdown & Bed Count
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // All Rooms Chip
                _buildStatusChip(
                  label: '${loc.translate('filterAll')} (${provider.totalRoomsCount})',
                  isSelected: provider.statusFilter == null,
                  onSelected: () => provider.setStatusFilter(null),
                  color: isDark ? Colors.white : AppTheme.primaryNavy,
                  context: context,
                ),
                const SizedBox(width: 8),

                // Available (Green)
                _buildStatusChip(
                  label: '${loc.translate('filterAvailable')} (${provider.availableRoomsCount})',
                  isSelected: provider.statusFilter == RoomStatus.empty,
                  onSelected: () => provider.setStatusFilter(RoomStatus.empty),
                  color: AppTheme.statusEmptyGreen,
                  context: context,
                  dotColor: AppTheme.statusEmptyGreen,
                ),
                const SizedBox(width: 8),

                // Occupied (Red)
                _buildStatusChip(
                  label: '${loc.translate('filterOccupied')} (${provider.occupiedRoomsCount})',
                  isSelected: provider.statusFilter == RoomStatus.occupied,
                  onSelected: () => provider.setStatusFilter(RoomStatus.occupied),
                  color: AppTheme.statusOccupiedRed,
                  context: context,
                  dotColor: AppTheme.statusOccupiedRed,
                ),
                const SizedBox(width: 8),

                // Reserved (Blue)
                _buildStatusChip(
                  label: '${loc.translate('filterReserved')} (${provider.reservedRoomsCount})',
                  isSelected: provider.statusFilter == RoomStatus.reserved,
                  onSelected: () => provider.setStatusFilter(RoomStatus.reserved),
                  color: AppTheme.statusReservedBlue,
                  context: context,
                  dotColor: AppTheme.statusReservedBlue,
                ),
                const SizedBox(width: 8),

                // Cleaning
                _buildStatusChip(
                  label: '${loc.translate('filterCleaning')} (${provider.cleaningRoomsCount})',
                  isSelected: provider.statusFilter == RoomStatus.cleaning,
                  onSelected: () => provider.setStatusFilter(RoomStatus.cleaning),
                  color: AppTheme.statusCleaningOrange,
                  context: context,
                  dotColor: AppTheme.statusCleaningOrange,
                ),

                const SizedBox(width: 16),
                Container(
                  height: 24,
                  width: 1,
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                ),
                const SizedBox(width: 16),

                // Floor Filter Chips
                Text(
                  '${loc.translate('floor')}: ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(width: 6),
                _buildFilterChoice(
                  label: loc.translate('allFloors'),
                  isSelected: provider.floorFilter == null,
                  onTap: () => provider.setFloorFilter(null),
                  context: context,
                ),
                for (final f in provider.availableFloors) ...[
                  const SizedBox(width: 6),
                  _buildFilterChoice(
                    label: '$f',
                    isSelected: provider.floorFilter == f,
                    onTap: () => provider.setFloorFilter(f),
                    context: context,
                  ),
                ],

                const SizedBox(width: 16),
                Container(
                  height: 24,
                  width: 1,
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                ),
                const SizedBox(width: 16),

                // Bed Filter Chips
                Text(
                  '${loc.translate('bedFilter')}: ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(width: 6),
                _buildFilterChoice(
                  label: loc.translate('allBeds'),
                  isSelected: provider.bedFilter == null,
                  onTap: () => provider.setBedFilter(null),
                  context: context,
                ),
                const SizedBox(width: 6),
                _buildFilterChoice(
                  label: '1',
                  isSelected: provider.bedFilter == 1,
                  onTap: () => provider.setBedFilter(1),
                  context: context,
                ),
                const SizedBox(width: 6),
                _buildFilterChoice(
                  label: '2',
                  isSelected: provider.bedFilter == 2,
                  onTap: () => provider.setBedFilter(2),
                  context: context,
                ),
                const SizedBox(width: 6),
                _buildFilterChoice(
                  label: '3+',
                  isSelected: provider.bedFilter == 3,
                  onTap: () => provider.setBedFilter(3),
                  context: context,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip({
    required String label,
    required bool isSelected,
    required VoidCallback onSelected,
    required Color color,
    required BuildContext context,
    Color? dotColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(label),
        ],
      ),
      selected: isSelected,
      onSelected: (_) => onSelected(),
      selectedColor: color.withValues(alpha: isDark ? 0.25 : 0.15),
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        color: isSelected ? color : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
      ),
      side: BorderSide(
        color: isSelected
            ? color
            : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
        width: isSelected ? 1.5 : 1.0,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }

  Widget _buildFilterChoice({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required BuildContext context,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.accentGold.withValues(alpha: 0.18)
              : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? AppTheme.accentGold
                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected
                ? (isDark ? AppTheme.accentGoldLight : AppTheme.accentGold)
                : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
          ),
        ),
      ),
    );
  }
}
