import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/app_user.dart';
import '../providers/auth_provider.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/add_room_dialog.dart';
import '../widgets/auth_switch_user_dialog.dart';
import '../widgets/filter_chips_bar.dart';
import '../widgets/language_switcher.dart';
import '../widgets/permission_guard.dart';
import '../widgets/room_card.dart';
import '../widgets/server_settings_dialog.dart';
import '../widgets/stat_card.dart';
import '../widgets/user_profile_button.dart';
import 'executive_dashboard_screen.dart';
import 'pricing_management_screen.dart';
import 'restaurant_kds_screen.dart';
import 'room_detail_screen.dart';
import 'room_management_screen.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final bool isDarkMode;

  const DashboardScreen({
    super.key,
    required this.onToggleTheme,
    required this.isDarkMode,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isCompactView = true; // Default to compact for desktop density

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<HotelProvider>(context);
    final auth = context.watch<AuthProvider>();
    final loc = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (provider.isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Loading hotel rooms...', style: TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
    }

    final rooms = provider.filteredRooms;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppTheme.primaryNavy,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.hotel_class_rounded, color: AppTheme.accentGold, size: 20),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    loc.translate('appName'),
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    loc.translate('appSubtitle'),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Live LAN Server Sync Indicator Pill (Tap to configure LAN server IP & inspect queue)
          ListenableBuilder(
            listenable: provider.syncService,
            builder: (context, _) {
              final sync = provider.syncService;
              final isOnline = sync.isOnline;
              final isConnected = isOnline && sync.isConnected;
              final pillColor = isConnected
                  ? Colors.green
                  : (isOnline ? Colors.amber.shade700 : Colors.orange);
              return Tooltip(
                message: isConnected
                    ? '${loc.translate('syncStatusOnline')} (${sync.serverUrl})'
                    : '${loc.translate('syncStatusOffline')} • ${loc.translate('pendingSyncItems')}: ${sync.pendingQueueCount}',
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => ServerSettingsDialog.show(context),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: pillColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: pillColor.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (sync.isSyncing)
                          const SizedBox(
                            width: 10,
                            height: 10,
                            child: CircularProgressIndicator(strokeWidth: 1.5),
                          )
                        else
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: pillColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                        const SizedBox(width: 5),
                        Text(
                          isConnected
                              ? 'LAN'
                              : (sync.pendingQueueCount > 0
                                  ? 'Queue (${sync.pendingQueueCount})'
                                  : 'Offline'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isConnected ? Colors.green.shade800 : Colors.orange.shade800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),

          // Restaurant & Kitchen KDS Screen Button
          IconButton(
            tooltip: loc.translate('restaurantKds'),
            icon: Badge(
              isLabelVisible: provider.pendingKitchenOrders.isNotEmpty,
              label: Text('${provider.pendingKitchenOrders.length}'),
              child: const Icon(Icons.restaurant_menu_rounded, size: 20),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RestaurantKdsScreen()),
              );
            },
          ),

          // Executive Financials Screen Button (Guarded)
          IconButton(
            tooltip: loc.translate('executiveDashboard'),
            icon: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.query_stats_rounded, color: Colors.amber, size: 20),
            ),
            onPressed: () async {
              final canAccess = await PermissionGuard.verifyOrPromptManager(
                context,
                permission: AppPermission.viewExecutiveDashboard,
                actionTitle: loc.translate('executiveDashboard'),
              );
              if (canAccess && context.mounted) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ExecutiveDashboardScreen()),
                );
              }
            },
          ),

          // View Density Toggle (Compact vs Comfortable)
          IconButton(
            tooltip: loc.translate('viewDensity'),
            icon: Icon(
              _isCompactView ? Icons.view_comfy_alt_rounded : Icons.grid_view_rounded,
              size: 20,
              color: _isCompactView ? AppTheme.accentGold : null,
            ),
            onPressed: () {
              setState(() {
                _isCompactView = !_isCompactView;
              });
            },
          ),

          // Manage Rooms Screen Button (Guarded)
          IconButton(
            tooltip: loc.translate('manageRooms'),
            icon: const Icon(Icons.admin_panel_settings_outlined, size: 20),
            onPressed: () async {
              final canAccess = await PermissionGuard.verifyOrPromptManager(
                context,
                permission: AppPermission.manageRooms,
                actionTitle: loc.translate('manageRooms'),
              );
              if (canAccess && context.mounted) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RoomManagementScreen()),
                );
              }
            },
          ),

          // Centralized Pricing Screen Button (Guarded: Owner)
          IconButton(
            tooltip: loc.translate('centralizedPricing'),
            icon: const Icon(Icons.price_change_outlined, size: 20),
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

          // Add Room Quick Button (Guarded)
          IconButton(
            tooltip: loc.translate('addNewRoom'),
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.accentGold.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.add_rounded, color: AppTheme.accentGold, size: 20),
            ),
            onPressed: () async {
              final canAccess = await PermissionGuard.verifyOrPromptManager(
                context,
                permission: AppPermission.manageRooms,
                actionTitle: loc.translate('addNewRoom'),
              );
              if (canAccess && context.mounted) {
                showDialog(
                  context: context,
                  builder: (_) => const AddRoomDialog(),
                );
              }
            },
          ),

          // Theme Toggle
          IconButton(
            tooltip: loc.translate('theme'),
            icon: Icon(
              widget.isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              size: 20,
            ),
            onPressed: widget.onToggleTheme,
          ),

          // Language Switcher (EN / AR)
          const LanguageSwitcher(isCompact: true),

          // Active Staff Profile & Quick PIN Auth Switcher
          const UserProfileButton(),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;

          // Responsive Grid Columns - Optimized for Desktop Density (less scrolling)
          final int crossAxisCount;
          final double childAspectRatio;

          if (width >= 1550) {
            crossAxisCount = 7;
            childAspectRatio = _isCompactView ? 1.55 : 1.35;
          } else if (width >= 1300) {
            crossAxisCount = 6;
            childAspectRatio = _isCompactView ? 1.5 : 1.3;
          } else if (width >= 1050) {
            crossAxisCount = 5;
            childAspectRatio = _isCompactView ? 1.45 : 1.25;
          } else if (width >= 820) {
            crossAxisCount = 4;
            childAspectRatio = _isCompactView ? 1.4 : 1.25;
          } else if (width >= 580) {
            crossAxisCount = 3;
            childAspectRatio = _isCompactView ? 1.35 : 1.2;
          } else if (width >= 400) {
            crossAxisCount = 2;
            childAspectRatio = _isCompactView ? 1.25 : 1.15;
          } else {
            crossAxisCount = 1;
            childAspectRatio = 2.4;
          }

          return CustomScrollView(
            slivers: [
              // Terminal Lock Notice Banner (if logged out / locked)
              if (!auth.isAuthenticated)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.red.withAlpha(25),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.redAccent.withAlpha(120)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_rounded, color: Colors.redAccent, size: 24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loc.translate('terminalLocked'),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              Text(
                                loc.translate('pinRequired'),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                          icon: const Icon(Icons.pin_rounded, size: 16),
                          label: Text(loc.translate('unlock')),
                          onPressed: () => AuthSwitchUserDialog.show(context),
                        ),
                      ],
                    ),
                  ),
                ),

              // Kitchen Mode Dedicated Notice Banner
              if (auth.isAuthenticated && auth.isKitchen)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.deepOrange.withAlpha(25),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.deepOrange.withAlpha(120)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.restaurant_rounded, color: Colors.deepOrange, size: 26),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loc.translate('kitchenRestrictedNotice'),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              Text(
                                loc.translate('roleKitchen'),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: Colors.deepOrange),
                          icon: const Icon(Icons.restaurant_menu_rounded, size: 16),
                          label: Text(loc.translate('goToKds')),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const RestaurantKdsScreen()),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

              // 1. KPI Stats Cards Section
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: _buildStatsGrid(context, provider, loc, width),
                ),
              ),

              // 2. Search & Filter Bar Section
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: FilterChipsBar(searchController: _searchController),
                ),
              ),

              // 3. Grid Header with Count & Density indicator
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${loc.translate('rooms')} (${rooms.length} / ${provider.totalRoomsCount})',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(width: 8),
                          if (_isCompactView)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.accentGold.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                loc.translate('viewDensity'),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.accentGold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (provider.searchQuery.isNotEmpty ||
                          provider.statusFilter != null ||
                          provider.floorFilter != null ||
                          provider.bedFilter != null)
                        Text(
                          loc.isArabic ? 'نتائج التصفية' : 'Filtered Results',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.accentGold,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // 4. Responsive Grid of Rooms
              if (rooms.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.search_off_rounded, size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text(
                          loc.isArabic
                              ? 'لا توجد غرف تطابق معايير البحث أو التصفية'
                              : 'No rooms match your search or filter criteria',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () {
                            _searchController.clear();
                            provider.clearFilters();
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: Text(loc.translate('reset')),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      childAspectRatio: childAspectRatio,
                      crossAxisSpacing: _isCompactView ? 10 : 14,
                      mainAxisSpacing: _isCompactView ? 10 : 14,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final room = rooms[index];
                        return RoomCard(
                          room: room,
                          isCompact: _isCompactView,
                          onTap: () {
                            if (!auth.isAuthenticated) {
                              AuthSwitchUserDialog.show(context);
                              return;
                            }
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => RoomDetailScreen(roomId: room.id),
                              ),
                            );
                          },
                        );
                      },
                      childCount: rooms.length,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primaryNavy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_home_rounded, color: AppTheme.accentGold),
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
    );
  }

  Widget _buildStatsGrid(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations loc,
    double screenWidth,
  ) {
    final stats = [
      StatCard(
        title: loc.translate('totalRooms'),
        value: '${provider.totalRoomsCount}',
        icon: Icons.hotel_rounded,
        color: AppTheme.primaryBlue,
      ),
      StatCard(
        title: loc.translate('availableRooms'),
        value: '${provider.availableRoomsCount}',
        subtitle: '${((provider.availableRoomsCount / (provider.totalRoomsCount == 0 ? 1 : provider.totalRoomsCount)) * 100).toStringAsFixed(0)}%',
        icon: Icons.check_circle_rounded,
        color: AppTheme.statusEmptyGreen,
      ),
      StatCard(
        title: loc.translate('occupiedRooms'),
        value: '${provider.occupiedRoomsCount}',
        subtitle: '${provider.occupancyRate.toStringAsFixed(0)}% ${loc.translate('occupancyRate')}',
        icon: Icons.meeting_room_rounded,
        color: AppTheme.statusOccupiedRed,
      ),
      StatCard(
        title: loc.translate('reservedRooms'),
        value: '${provider.reservedRoomsCount}',
        icon: Icons.bookmark_rounded,
        color: AppTheme.statusReservedBlue,
      ),
      StatCard(
        title: loc.translate('cleaningRooms'),
        value: '${provider.cleaningRoomsCount}',
        icon: Icons.cleaning_services_rounded,
        color: AppTheme.statusCleaningOrange,
      ),
      StatCard(
        title: loc.translate('activeRevenue'),
        value: loc.formatCurrency(provider.totalActiveRevenue),
        icon: Icons.payments_rounded,
        color: AppTheme.accentGold,
      ),
    ];

    if (screenWidth >= 1200) {
      return Row(
        children: stats.map((card) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: card,
          ),
        )).toList(),
      );
    } else if (screenWidth >= 700) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: stats[0]),
              const SizedBox(width: 8),
              Expanded(child: stats[1]),
              const SizedBox(width: 8),
              Expanded(child: stats[2]),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: stats[3]),
              const SizedBox(width: 8),
              Expanded(child: stats[4]),
              const SizedBox(width: 8),
              Expanded(child: stats[5]),
            ],
          ),
        ],
      );
    } else {
      // Mobile: Horizontal scrolling
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: stats.map((card) => Container(
            width: 210,
            margin: const EdgeInsets.only(right: 8),
            child: card,
          )).toList(),
        ),
      );
    }
  }
}
