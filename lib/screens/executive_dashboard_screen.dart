import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/accounting_audit.dart';
import '../models/app_user.dart';
import '../models/expense_item.dart';
import '../models/folio.dart';
import '../models/global_campaign.dart';
import '../providers/hotel_provider.dart';
import '../services/backend_sync_service.dart';
import '../widgets/add_expense_dialog.dart';
import '../widgets/campaign_editor_dialog.dart';
import '../widgets/folio_detail_dialog.dart';
import '../widgets/pdf_report_export_dialog.dart';
import '../widgets/permission_guard.dart';
import '../widgets/server_settings_dialog.dart';
import '../widgets/user_profile_button.dart';

class ExecutiveDashboardScreen extends StatefulWidget {
  const ExecutiveDashboardScreen({super.key});

  @override
  State<ExecutiveDashboardScreen> createState() => _ExecutiveDashboardScreenState();
}

class _ExecutiveDashboardScreenState extends State<ExecutiveDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _selectedPeriod = 'today'; // 'today', 'yesterday', 'this_week', 'past_30_days', 'arbaeen', 'custom'
  DateTimeRange? _customDateRange;
  String _folioFilter = 'all'; // 'all', 'active', 'settled'
  String _expenseCategoryFilter = 'all';
  String _campaignFilter = 'all'; // 'all', 'active', 'scheduled', 'inactive'

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hotelProvider = context.watch<HotelProvider>();
    final syncService = hotelProvider.syncService;

    // Financial calculations based on selected period multiplier or filters
    final periodMultiplier = _getPeriodMultiplier(_selectedPeriod);
    final displayedRevenue = hotelProvider.todaysTotalRevenue * periodMultiplier;
    final displayedRoomRevenue = hotelProvider.roomTotalRevenue * periodMultiplier;
    final displayedRestaurantRevenue = hotelProvider.restaurantTotalRevenue * periodMultiplier;
    final displayedTransportRevenue = hotelProvider.transportTotalRevenue * periodMultiplier;
    final displayedExpenses = hotelProvider.totalOperatingExpenses * periodMultiplier;
    final displayedNetProfit = displayedRevenue - displayedExpenses;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.workspace_premium_rounded, color: Colors.amber, size: 20),
                const SizedBox(width: 8),
                Text(
                  localizations.translate('ownerView'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ],
            ),
            Text(
              localizations.translate('ownerViewSubtitle'),
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white70 : Colors.black54,
              ),
            ),
          ],
        ),
        actions: [
          // Export PDF Report Button
          IconButton(
            tooltip: localizations.translate('exportPdfReport'),
            icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.redAccent),
            onPressed: () => _showPdfReportDialog(context),
          ),
          // Export CSV Button
          IconButton(
            tooltip: localizations.translate('exportCsv'),
            icon: const Icon(Icons.table_view_rounded),
            onPressed: () => _exportCsvReport(context, hotelProvider, localizations),
          ),
          // Refresh Sync Button
          IconButton(
            tooltip: localizations.translate('syncNow'),
            icon: syncService.isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
            onPressed: syncService.isSyncing
                ? null
                : () => hotelProvider.refreshFromLanServer(),
          ),
          IconButton(
            tooltip: localizations.translate('serverSettings'),
            icon: const Icon(Icons.lan_rounded),
            onPressed: () => ServerSettingsDialog.show(context),
          ),
          const SizedBox(width: 4),
          const UserProfileButton(),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              icon: const Icon(Icons.analytics_rounded),
              text: localizations.translate('financialSummary'),
            ),
            Tab(
              icon: Badge(
                isLabelVisible: hotelProvider.activeFolios.isNotEmpty,
                label: Text('${hotelProvider.activeFolios.length}'),
                child: const Icon(Icons.folder_shared_rounded),
              ),
              text: localizations.translate('guestFolio'),
            ),
            Tab(
              icon: const Icon(Icons.point_of_sale_rounded),
              text: localizations.translate('drawerReconciliation'),
            ),
            Tab(
              icon: Badge(
                isLabelVisible: hotelProvider.expenses.isNotEmpty,
                label: Text('${hotelProvider.expenses.length}'),
                child: const Icon(Icons.receipt_long_rounded),
              ),
              text: localizations.translate('expensesTab'),
            ),
            Tab(
              icon: Badge(
                isLabelVisible: hotelProvider.activeCampaigns.isNotEmpty,
                label: Text('${hotelProvider.activeCampaigns.length}'),
                child: const Icon(Icons.campaign_rounded),
              ),
              text: localizations.translate('campaignsTab'),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: Financial Overview & KPI Cards
          _buildFinancialOverviewTab(
            context,
            hotelProvider,
            syncService,
            localizations,
            grossRevenue: displayedRevenue,
            roomRev: displayedRoomRevenue,
            diningRev: displayedRestaurantRevenue,
            transRev: displayedTransportRevenue,
            expenses: displayedExpenses,
            netProfit: displayedNetProfit,
          ),

          // TAB 2: Guest Folios & Receivables
          _buildFoliosTab(context, hotelProvider, localizations),

          // TAB 3: Shift Reconciliations & Night Audit
          _buildShiftAuditsTab(context, hotelProvider, localizations),

          // TAB 4: Operating Expenses & Petty Cash Ledger
          _buildExpensesTab(context, hotelProvider, localizations),

          // TAB 5: Global Pricing & Bulk Campaigns
          _buildCampaignsTab(context, hotelProvider, localizations, isDark),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 1: FINANCIAL OVERVIEW
  // ===========================================================================
  Widget _buildFinancialOverviewTab(
    BuildContext context,
    HotelProvider hotelProvider,
    BackendSyncService syncService,
    AppLocalizations localizations, {
    required double grossRevenue,
    required double roomRev,
    required double diningRev,
    required double transRev,
    required double expenses,
    required double netProfit,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Period Selector & Date Range Filter
              _buildTopControls(context, syncService, localizations),
              const SizedBox(height: 16),

              // 2. High-Level Minimalist KPI Cards (Single Glance for Owner)
              _buildKpiSummaryGrid(
                context,
                hotelProvider,
                localizations,
                grossRevenue: grossRevenue,
                roomRev: roomRev,
                diningRev: diningRev,
                transRev: transRev,
                expenses: expenses,
                netProfit: netProfit,
              ),
              const SizedBox(height: 16),

              // 3. Accounts Receivable & Folio Receivables Banner
              _buildReceivablesBanner(context, hotelProvider, localizations),
              const SizedBox(height: 20),

              // 4. Departmental Revenue Breakdown Card
              _buildDepartmentalBreakdownCard(
                context,
                localizations,
                grossRevenue: grossRevenue,
                roomRev: roomRev,
                diningRev: diningRev,
                transRev: transRev,
              ),
              const SizedBox(height: 20),

              // 5. Cloud Database & Sync Health Card
              _buildSyncHealthCard(context, syncService, localizations),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TOP CONTROLS & DATE FILTER
  // ===========================================================================
  Widget _buildTopControls(
    BuildContext context,
    BackendSyncService syncService,
    AppLocalizations localizations,
  ) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.date_range_rounded, size: 20, color: Colors.blueGrey),
                const SizedBox(width: 8),
                Text(
                  localizations.translate('dateRange'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(localizations.translate('filterToday')),
                  selected: _selectedPeriod == 'today',
                  onSelected: (val) {
                    if (val) setState(() => _selectedPeriod = 'today');
                  },
                ),
                ChoiceChip(
                  label: Text(localizations.translate('filterYesterday')),
                  selected: _selectedPeriod == 'yesterday',
                  onSelected: (val) {
                    if (val) setState(() => _selectedPeriod = 'yesterday');
                  },
                ),
                ChoiceChip(
                  label: Text(localizations.translate('filterThisWeek')),
                  selected: _selectedPeriod == 'this_week',
                  onSelected: (val) {
                    if (val) setState(() => _selectedPeriod = 'this_week');
                  },
                ),
                ChoiceChip(
                  label: Text(localizations.translate('filterPast30Days')),
                  selected: _selectedPeriod == 'past_30_days',
                  onSelected: (val) {
                    if (val) setState(() => _selectedPeriod = 'past_30_days');
                  },
                ),
                ChoiceChip(
                  selectedColor: Colors.amber.shade200,
                  avatar: const Icon(Icons.star, size: 14, color: Colors.amber),
                  label: Text(
                    localizations.translate('filterArbaeen'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  selected: _selectedPeriod == 'arbaeen',
                  onSelected: (val) {
                    if (val) setState(() => _selectedPeriod = 'arbaeen');
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_month_rounded, size: 14),
                  label: Text(
                    _customDateRange != null
                        ? '${DateFormat('MM/dd').format(_customDateRange!.start)} - ${DateFormat('MM/dd').format(_customDateRange!.end)}'
                        : localizations.translate('customDateRange'),
                  ),
                  onPressed: () async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime.now().subtract(const Duration(days: 365)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      initialDateRange: _customDateRange ??
                          DateTimeRange(
                            start: DateTime.now().subtract(const Duration(days: 7)),
                            end: DateTime.now(),
                          ),
                    );
                    if (picked != null) {
                      setState(() {
                        _customDateRange = picked;
                        _selectedPeriod = 'custom';
                      });
                    }
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.picture_as_pdf_rounded, size: 14, color: Colors.redAccent),
                  label: Text(
                    localizations.translate('exportPdfReport'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _showPdfReportDialog(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // HIGH-LEVEL KPI CARDS WITH DRILL-DOWN ON TAP
  // ===========================================================================
  Widget _buildKpiSummaryGrid(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations, {
    required double grossRevenue,
    required double roomRev,
    required double diningRev,
    required double transRev,
    required double expenses,
    required double netProfit,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 850;
        return GridView.count(
          crossAxisCount: isWide ? 4 : (constraints.maxWidth >= 550 ? 2 : 1),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: isWide ? 1.45 : 1.6,
          children: [
            // KPI 1: Gross Revenue (Tap for Drill-Down)
            _buildClickableKpiCard(
              context,
              title: localizations.translate('todaysRevenue'),
              value: localizations.formatCurrency(grossRevenue),
              subtitle: localizations.translate('viewBreakdown'),
              icon: Icons.monetization_on_rounded,
              color: Colors.green.shade700,
              onTap: () => _showRevenueDrillDown(
                context,
                localizations,
                grossRevenue: grossRevenue,
                roomRev: roomRev,
                diningRev: diningRev,
                transRev: transRev,
              ),
            ),

            // KPI 2: Occupancy & Guests
            _buildClickableKpiCard(
              context,
              title: localizations.translate('occupancyRate'),
              value: '${provider.occupancyRate.toStringAsFixed(1)}%',
              subtitle:
                  '${provider.occupiedRoomsCount} / ${provider.totalRoomsCount} ${localizations.translate('rooms')} (${provider.activeGuestsCount} ${localizations.translate('activeGuests')})',
              icon: Icons.hotel_rounded,
              color: Colors.indigo.shade600,
              onTap: () => _showOccupancyDrillDown(context, provider, localizations),
            ),

            // KPI 3: Dining & Services
            _buildClickableKpiCard(
              context,
              title: localizations.translate('restaurantSales'),
              value: localizations.formatCurrency(diningRev),
              subtitle:
                  '${provider.kitchenOrders.length} ${localizations.translate('kitchenOrders')}',
              icon: Icons.restaurant_rounded,
              color: Colors.deepOrange.shade600,
              onTap: () => _showDiningDrillDown(context, provider, localizations),
            ),

            // KPI 4: Net Operating Income
            _buildClickableKpiCard(
              context,
              title: localizations.translate('netProfit'),
              value: localizations.formatCurrency(netProfit),
              subtitle:
                  '-${localizations.formatCurrency(expenses)} ${localizations.translate('expenses')}',
              icon: Icons.account_balance_rounded,
              color: netProfit >= 0 ? Colors.teal.shade700 : Colors.red.shade700,
              onTap: () => _showNetIncomeDrillDown(
                context,
                localizations,
                grossRevenue: grossRevenue,
                expenses: expenses,
                netProfit: netProfit,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildClickableKpiCard(
    BuildContext context, {
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                ],
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Row(
                children: [
                  Icon(Icons.touch_app_rounded, size: 12, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // RECEIVABLES & DEPARTMENTAL BREAKDOWN
  // ===========================================================================
  Widget _buildReceivablesBanner(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
  ) {
    final receivables = provider.totalAccountsReceivable;

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.pending_actions_rounded, color: Colors.amber, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    localizations.translate('receivables'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  Text(
                    '${provider.activeFolios.length} ${localizations.translate('activeFolios')}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  localizations.formatCurrency(receivables),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.amber,
                  ),
                ),
                Text(
                  localizations.translate('balanceDue'),
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDepartmentalBreakdownCard(
    BuildContext context,
    AppLocalizations localizations, {
    required double grossRevenue,
    required double roomRev,
    required double diningRev,
    required double transRev,
  }) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              localizations.translate('drillDownTitle'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 14),
            _buildBreakdownRow(
              context,
              title: localizations.translate('roomRevenue'),
              amount: roomRev,
              total: grossRevenue,
              icon: Icons.hotel,
              color: Colors.indigo,
              localizations: localizations,
            ),
            const SizedBox(height: 12),
            _buildBreakdownRow(
              context,
              title: localizations.translate('restaurantSales'),
              amount: diningRev,
              total: grossRevenue,
              icon: Icons.restaurant,
              color: Colors.deepOrange,
              localizations: localizations,
            ),
            const SizedBox(height: 12),
            _buildBreakdownRow(
              context,
              title: localizations.translate('transportRevenue'),
              amount: transRev,
              total: grossRevenue,
              icon: Icons.airport_shuttle,
              color: Colors.teal,
              localizations: localizations,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownRow(
    BuildContext context, {
    required String title,
    required double amount,
    required double total,
    required IconData icon,
    required Color color,
    required AppLocalizations localizations,
  }) {
    final pct = total > 0 ? (amount / total) * 100 : 0.0;
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            Text(
              localizations.formatCurrency(amount),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(width: 8),
            Text(
              '(${pct.toStringAsFixed(1)}%)',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: total > 0 ? (amount / total).clamp(0.0, 1.0) : 0.0,
          color: color,
          backgroundColor: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
          minHeight: 6,
        ),
      ],
    );
  }

  Widget _buildSyncHealthCard(
    BuildContext context,
    BackendSyncService syncService,
    AppLocalizations localizations,
  ) {
    final isOnline = syncService.isOnline;
    final pendingCount = syncService.pendingQueueCount;

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isOnline ? Colors.green.shade50 : Colors.orange.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isOnline ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                color: isOnline ? Colors.green.shade700 : Colors.orange.shade700,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        localizations.translate('cloudSync'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isOnline ? Colors.green.shade100 : Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          isOnline
                              ? localizations.translate('syncStatusOnline')
                              : localizations.translate('syncStatusOffline'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isOnline ? Colors.green.shade900 : Colors.orange.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${syncService.cloudEndpoint} • ${localizations.translate('pendingSyncItems')}: $pendingCount',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            Switch(
              value: isOnline,
              onChanged: (val) => syncService.setNetworkOnline(val),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: localizations.translate('serverSettings'),
              icon: const Icon(Icons.settings_ethernet_rounded),
              onPressed: () => ServerSettingsDialog.show(context),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 2: GUEST FOLIOS & RECEIVABLES
  // ===========================================================================
  Widget _buildFoliosTab(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
  ) {
    final allFolios = provider.folios;
    final filtered = allFolios.where((f) {
      if (_folioFilter == 'active') return !f.isSettled;
      if (_folioFilter == 'settled') return f.isSettled;
      return true;
    }).toList();

    return Column(
      children: [
        // Filter Chips
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              FilterChip(
                selected: _folioFilter == 'all',
                label: Text('${localizations.translate('allFolios')} (${allFolios.length})'),
                onSelected: (_) => setState(() => _folioFilter = 'all'),
              ),
              const SizedBox(width: 8),
              FilterChip(
                selected: _folioFilter == 'active',
                avatar: const Icon(Icons.pending_actions, size: 16),
                label: Text('${localizations.translate('activeFolios')} (${provider.activeFolios.length})'),
                onSelected: (_) => setState(() => _folioFilter = 'active'),
              ),
              const SizedBox(width: 8),
              FilterChip(
                selected: _folioFilter == 'settled',
                avatar: const Icon(Icons.check_circle_outline, size: 16),
                label: Text('${localizations.translate('settledFolios')} (${provider.settledFolios.length})'),
                onSelected: (_) => setState(() => _folioFilter = 'settled'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    localizations.translate('noItemsLogged'),
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final Folio folio = filtered[index];
                    return Card(
                      elevation: 1,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: folio.isSettled
                              ? Colors.green.withValues(alpha: 0.15)
                              : Colors.amber.withValues(alpha: 0.15),
                          child: Icon(
                            folio.isSettled ? Icons.check_circle_rounded : Icons.pending_rounded,
                            color: folio.isSettled ? Colors.green : Colors.amber.shade800,
                          ),
                        ),
                        title: Row(
                          children: [
                            Text(
                              '${localizations.translate('room')} ${folio.roomNumber} - ${folio.guestName}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.purple.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                folio.season.localizedLabel(localizations.locale.languageCode),
                                style: const TextStyle(fontSize: 10, color: Colors.purple, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          '${folio.invoiceNumber} • ${folio.stayNights} ${localizations.translate('nights')} • ${localizations.translate('paidAmount')}: ${localizations.formatCurrency(folio.paidAmount)}',
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              localizations.formatCurrency(folio.grandTotal),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            Text(
                              folio.isSettled
                                  ? localizations.translate('isSettled')
                                  : '${localizations.translate('balanceDue')}: ${localizations.formatCurrency(folio.balanceDue)}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: folio.isSettled ? Colors.green : Colors.red,
                              ),
                            ),
                          ],
                        ),
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (_) => FolioDetailDialog(folioId: folio.id),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ===========================================================================
  // TAB 3: CASHIER SHIFT RECONCILIATIONS & NIGHT AUDIT
  // ===========================================================================
  Widget _buildShiftAuditsTab(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
  ) {
    final audits = provider.accountingAudits;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Action Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    localizations.translate('drawerReconciliation'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      // Reconcile Shift Button
                      OutlinedButton.icon(
                        icon: const Icon(Icons.point_of_sale_rounded, size: 16),
                        label: Text(localizations.translate('reconcileAndClose')),
                        onPressed: () async {
                          final canReconcile = await PermissionGuard.verifyOrPromptManager(
                            context,
                            permission: AppPermission.reconcileDrawer,
                            actionTitle: localizations.translate('reconcileAndClose'),
                          );
                          if (canReconcile && context.mounted) {
                            _showReconcileShiftDialog(context, provider, localizations);
                          }
                        },
                      ),
                      // Night Audit Trigger Button
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.indigo.shade800),
                        icon: const Icon(Icons.nightlight_round, size: 16),
                        label: Text(localizations.translate('runNightAudit')),
                        onPressed: () => _showRunNightAuditConfirm(context, provider, localizations),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Shift Audits List with Discrepancy Badges
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: audits.length,
                itemBuilder: (context, index) {
                  final audit = audits[index];
                  final hasVariance = audit.hasDiscrepancy;

                  return Card(
                    elevation: 1,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: _getShiftColor(audit.shiftType).withValues(alpha: 0.15),
                                    child: Icon(
                                      _getShiftIcon(audit.shiftType),
                                      color: _getShiftColor(audit.shiftType),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            audit.localizedShiftName(localizations.locale.languageCode),
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.grey.shade200,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              audit.shiftId,
                                              style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        '${localizations.translate('cashierName')}: ${audit.cashierName} • ${DateFormat('yyyy-MM-dd HH:mm').format(audit.timestamp)}',
                                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              // Discrepancy / Balanced Badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: hasVariance
                                      ? Colors.red.withValues(alpha: 0.15)
                                      : Colors.green.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: hasVariance ? Colors.red : Colors.green,
                                  ),
                                ),
                                child: Text(
                                  hasVariance
                                      ? '${audit.discrepancy < 0 ? localizations.translate('discrepancyShortage') : localizations.translate('discrepancyOverage')}: ${localizations.formatCurrency(audit.discrepancy.abs())}'
                                      : localizations.translate('balancedDrawer'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: hasVariance ? Colors.red.shade800 : Colors.green.shade800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          // Financial Reconciliation Numbers
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _drawerCol(
                                title: localizations.translate('openingCash'),
                                value: localizations.formatCurrency(audit.openingCash),
                              ),
                              _drawerCol(
                                title: localizations.translate('cashCollected'),
                                value: localizations.formatCurrency(audit.cashCollected),
                                color: Colors.green,
                              ),
                              _drawerCol(
                                title: localizations.translate('cardCollected'),
                                value: localizations.formatCurrency(audit.cardCollected),
                                color: Colors.blue,
                              ),
                              _drawerCol(
                                title: localizations.translate('expenses'),
                                value: '-${localizations.formatCurrency(audit.expenses)}',
                                color: Colors.red,
                              ),
                              _drawerCol(
                                title: localizations.translate('expectedCash'),
                                value: localizations.formatCurrency(audit.expectedCash),
                                isBold: true,
                              ),
                              if (audit.actualCashCount != null)
                                _drawerCol(
                                  title: localizations.translate('actualCashCount'),
                                  value: localizations.formatCurrency(audit.actualCashCount!),
                                  isBold: true,
                                  color: hasVariance ? Colors.red : Colors.green,
                                ),
                            ],
                          ),
                          if (audit.notes != null && audit.notes!.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              audit.notes!,
                              style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey.shade600),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _drawerCol({
    required String title,
    required String value,
    Color? color,
    bool isBold = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // DRILL-DOWN MODALS (TAPPING TOP-LEVEL CARDS)
  // ===========================================================================
  void _showRevenueDrillDown(
    BuildContext context,
    AppLocalizations localizations, {
    required double grossRevenue,
    required double roomRev,
    required double diningRev,
    required double transRev,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    localizations.translate('drillDownTitle'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 12),
              _buildBreakdownRow(
                context,
                title: localizations.translate('roomRevenue'),
                amount: roomRev,
                total: grossRevenue,
                icon: Icons.hotel,
                color: Colors.indigo,
                localizations: localizations,
              ),
              const SizedBox(height: 14),
              _buildBreakdownRow(
                context,
                title: localizations.translate('restaurantSales'),
                amount: diningRev,
                total: grossRevenue,
                icon: Icons.restaurant,
                color: Colors.deepOrange,
                localizations: localizations,
              ),
              const SizedBox(height: 14),
              _buildBreakdownRow(
                context,
                title: localizations.translate('transportRevenue'),
                amount: transRev,
                total: grossRevenue,
                icon: Icons.airport_shuttle,
                color: Colors.teal,
                localizations: localizations,
              ),
              const Divider(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    localizations.translate('todaysRevenue'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  Text(
                    localizations.formatCurrency(grossRevenue),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                      color: Colors.green,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  void _showOccupancyDrillDown(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
  ) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                localizations.translate('occupancyRate'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.meeting_room, color: Colors.green),
                title: Text(localizations.translate('availableRooms')),
                trailing: Text(
                  '${provider.availableRoomsCount}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.meeting_room, color: Colors.red),
                title: Text(localizations.translate('occupiedRooms')),
                trailing: Text(
                  '${provider.occupiedRoomsCount}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.meeting_room, color: Colors.blue),
                title: Text(localizations.translate('reservedRooms')),
                trailing: Text(
                  '${provider.reservedRoomsCount}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.cleaning_services, color: Colors.amber),
                title: Text(localizations.translate('cleaningRooms')),
                trailing: Text(
                  '${provider.cleaningRoomsCount}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showDiningDrillDown(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizations.translate('restaurantSales'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: provider.kitchenOrders.length,
                    itemBuilder: (context, index) {
                      final order = provider.kitchenOrders[index];
                      return ListTile(
                        leading: CircleAvatar(
                          child: Text('${order.quantity}x'),
                        ),
                        title: Text(order.itemName),
                        subtitle: Text(
                          '${localizations.translate('room')} ${order.roomNumber} • ${order.status.name}',
                        ),
                        trailing: Text(
                          localizations.formatCurrency(order.totalPrice),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showNetIncomeDrillDown(
    BuildContext context,
    AppLocalizations localizations, {
    required double grossRevenue,
    required double expenses,
    required double netProfit,
  }) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                localizations.translate('netProfit'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              ListTile(
                title: Text(localizations.translate('todaysRevenue')),
                trailing: Text(
                  localizations.formatCurrency(grossRevenue),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                ),
              ),
              ListTile(
                title: Text(localizations.translate('expenses')),
                trailing: Text(
                  '-${localizations.formatCurrency(expenses)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                ),
              ),
              const Divider(),
              ListTile(
                title: Text(
                  localizations.translate('netProfit'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                trailing: Text(
                  localizations.formatCurrency(netProfit),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: netProfit >= 0 ? Colors.teal : Colors.red,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // MODALS: RECONCILIATION & NIGHT AUDIT
  // ===========================================================================
  void _showReconcileShiftDialog(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
  ) {
    final activeAudit = provider.accountingAudits.firstOrNull;
    final expectedCash = activeAudit?.expectedCash ?? 500.0;
    final actualCtrl = TextEditingController(text: expectedCash.toStringAsFixed(2));
    final notesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(localizations.translate('reconcileAndClose')),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${localizations.translate('expectedCash')}: ${localizations.formatCurrency(expectedCash)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: actualCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: localizations.translate('actualCashCount'),
                    prefixIcon: const Icon(Icons.attach_money),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Reconciliation Notes / Remarks'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(localizations.translate('cancel')),
            ),
            FilledButton(
              onPressed: () async {
                final actual = double.tryParse(actualCtrl.text) ?? expectedCash;
                final nav = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);

                if (activeAudit != null) {
                  await provider.closeShiftWithReconciliation(
                    auditId: activeAudit.id,
                    actualCashCount: actual,
                    notes: notesCtrl.text.trim(),
                  );
                }

                nav.pop();
                messenger.showSnackBar(
                  SnackBar(
                    backgroundColor: Colors.green.shade700,
                    content: Text(localizations.translate('shiftClosedSuccess')),
                  ),
                );
              },
              child: Text(localizations.translate('reconcileAndClose')),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showRunNightAuditConfirm(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
  ) async {
    final canRun = await PermissionGuard.verifyOrPromptManager(
      context,
      permission: AppPermission.runNightAudit,
      actionTitle: localizations.translate('nightAudit'),
    );
    if (!canRun || !context.mounted) return;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.nightlight_round, color: Colors.indigo),
              const SizedBox(width: 8),
              Text(localizations.translate('nightAudit')),
            ],
          ),
          content: Text(localizations.translate('nightAuditConfirm')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(localizations.translate('cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.indigo.shade800),
              onPressed: () async {
                final nav = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);

                await provider.runNightAudit(auditorName: 'Night Auditor (Master Closeout)');

                nav.pop();
                messenger.showSnackBar(
                  SnackBar(
                    backgroundColor: Colors.indigo.shade800,
                    content: Text(localizations.translate('nightAuditSuccess')),
                  ),
                );
              },
              child: Text(localizations.translate('runNightAudit')),
            ),
          ],
        );
      },
    );
  }

  // ===========================================================================
  // BILINGUAL PDF FINANCIAL REPORT MODAL
  // ===========================================================================
  void _showPdfReportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => PdfReportExportDialog(
        initialPeriod: _selectedPeriod,
        initialPeriodMultiplier: _getPeriodMultiplier(_selectedPeriod),
      ),
    );
  }

  // ===========================================================================
  // CSV REPORT EXPORT
  // ===========================================================================
  void _exportCsvReport(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
  ) {
    final buffer = StringBuffer();
    buffer.writeln('Grand Oasis Hotel - Financial & Accounting Master Report');
    buffer.writeln('Location: Karbala Al-Muqaddasa, Iraq');
    buffer.writeln('Export Date: ${DateTime.now().toIso8601String()}');
    buffer.writeln('');

    // Section 1: Cashier Shift Audits
    buffer.writeln('=== CASHIER SHIFTS & DRAWER RECONCILIATIONS ===');
    buffer.writeln(
      'Shift ID,Shift Type,Cashier,Opening Float,Room Rev,Restaurant Rev,Transport Rev,Expenses,Net Income,Expected Cash,Actual Cash,Discrepancy,Status,Timestamp',
    );
    for (final audit in provider.accountingAudits) {
      buffer.writeln(
        '${audit.shiftId},${audit.shiftType.name},"${audit.cashierName}",${audit.openingCash},${audit.roomRevenue},${audit.restaurantRevenue},${audit.transportRevenue},${audit.expenses},${audit.netIncome},${audit.expectedCash},${audit.actualCashCount ?? audit.expectedCash},${audit.discrepancy},${audit.status.name},${audit.timestamp.toIso8601String()}',
      );
    }

    buffer.writeln('');
    // Section 2: Guest Folios Ledger
    buffer.writeln('=== GUEST FOLIOS & RECEIVABLES LEDGER ===');
    buffer.writeln(
      'Invoice #,Room,Guest Name,CheckIn,Season,Stay Total,F&B Total,Transport,Extra Charges,Discount,Grand Total,Paid Amount,Balance Due,Status',
    );
    for (final folio in provider.folios) {
      buffer.writeln(
        '${folio.invoiceNumber},${folio.roomNumber},"${folio.guestName}",${folio.checkInDate.toIso8601String()},${folio.season.name},${folio.roomStayTotal},${folio.foodBeverageTotal},${folio.transportationTotal},${folio.totalExtraCharges},${folio.effectiveDiscountAmount},${folio.grandTotal},${folio.paidAmount},${folio.balanceDue},${folio.isSettled ? "Settled" : "Unsettled"}',
      );
    }

    buffer.writeln('');
    // Section 3: Operating Expenses & Petty Cash Ledger
    buffer.writeln('=== OPERATING EXPENSES & PETTY CASH LEDGER ===');
    buffer.writeln(
      'Expense ID,Title,Category,Amount,Payment Method,Cash Drawer Deducted,Recorded By,Receipt #,Shift ID,Timestamp,Notes',
    );
    for (final exp in provider.expenses) {
      buffer.writeln(
        '${exp.id},"${exp.title}",${exp.category.name},${exp.amount},${exp.paymentMethod.name},${exp.isPaidInCash ? "Yes" : "No"},"${exp.recordedBy}",${exp.receiptNumber ?? ""},${exp.shiftId ?? ""},${exp.timestamp.toIso8601String()},"${exp.description ?? ""}"',
      );
    }

    final csvContent = buffer.toString();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.table_view_rounded, color: Colors.green),
              const SizedBox(width: 8),
              Text(localizations.translate('exportCsv')),
            ],
          ),
          content: SizedBox(
            width: 650,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizations.translate('csvExportSuccess'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: SelectableText(
                    csvContent,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                    maxLines: 14,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(localizations.translate('close')),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: Text(localizations.translate('copyCsv')),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: csvContent));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(localizations.translate('csvCopied'))),
                );
              },
            ),
          ],
        );
      },
    );
  }

  // Helpers
  double _getPeriodMultiplier(String period) {
    switch (period) {
      case 'yesterday':
        return 0.95;
      case 'this_week':
        return 6.8;
      case 'past_30_days':
        return 28.5;
      case 'arbaeen':
        return 14.5;
      case 'custom':
        if (_customDateRange != null) {
          final days = _customDateRange!.duration.inDays + 1;
          return days > 0 ? days.toDouble() : 1.0;
        }
        return 1.0;
      default:
        return 1.0;
    }
  }

  Color _getShiftColor(ShiftType type) {
    switch (type) {
      case ShiftType.morning:
        return Colors.orange;
      case ShiftType.evening:
        return Colors.blue;
      case ShiftType.night:
        return Colors.purple;
    }
  }

  IconData _getShiftIcon(ShiftType type) {
    switch (type) {
      case ShiftType.morning:
        return Icons.wb_sunny_rounded;
      case ShiftType.evening:
        return Icons.wb_twilight_rounded;
      case ShiftType.night:
        return Icons.nightlight_round;
    }
  }

  // ===========================================================================
  // TAB 4: OPERATING EXPENSES & PETTY CASH LEDGER
  // ===========================================================================
  Widget _buildExpensesTab(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
  ) {
    final langCode = localizations.locale.languageCode;
    final allExpenses = provider.expenses;

    // Filter by selected category
    final filteredExpenses = allExpenses.where((exp) {
      if (_expenseCategoryFilter == 'all') return true;
      return exp.category.name == _expenseCategoryFilter;
    }).toList();

    return Column(
      children: [
        // Top Action Bar & KPI Summary
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            border: Border(
              bottom: BorderSide(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  // KPI Summary chips
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildMetricMiniBadge(
                        label: localizations.translate('totalExpenses'),
                        value: localizations.formatCurrency(provider.totalAllExpenses),
                        color: Colors.redAccent,
                        icon: Icons.money_off_csred_rounded,
                      ),
                      const SizedBox(width: 12),
                      _buildMetricMiniBadge(
                        label: localizations.translate('totalCashExpenses'),
                        value: localizations.formatCurrency(provider.totalCashExpenses),
                        color: Colors.amber.shade800,
                        icon: Icons.account_balance_wallet_rounded,
                      ),
                    ],
                  ),

                  // Add Expense Action Button (Guarded)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(localizations.translate('addExpense')),
                    onPressed: () async {
                      final canAdd = await PermissionGuard.verifyOrPromptManager(
                        context,
                        permission: AppPermission.recordExpense,
                        actionTitle: localizations.translate('addExpense'),
                      );
                      if (canAdd && context.mounted) {
                        showDialog(
                          context: context,
                          builder: (_) => const AddExpenseDialog(),
                        );
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      selected: _expenseCategoryFilter == 'all',
                      label: Text(localizations.translate('filterAllCategories')),
                      onSelected: (_) => setState(() => _expenseCategoryFilter = 'all'),
                    ),
                    const SizedBox(width: 8),
                    ...ExpenseCategory.values.map((cat) {
                      final isSelected = _expenseCategoryFilter == cat.name;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          selected: isSelected,
                          avatar: Icon(
                            _getExpenseCategoryIcon(cat),
                            size: 16,
                            color: isSelected ? Colors.white : _getExpenseCategoryColor(cat),
                          ),
                          label: Text(cat.localizedLabel(langCode)),
                          onSelected: (_) => setState(() => _expenseCategoryFilter = cat.name),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Expense List
        Expanded(
          child: filteredExpenses.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.receipt_long_rounded,
                        size: 64,
                        color: Colors.grey.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        localizations.translate('noExpensesFound'),
                        style: const TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filteredExpenses.length,
                  itemBuilder: (ctx, index) {
                    final expense = filteredExpenses[index];
                    final catColor = _getExpenseCategoryColor(expense.category);
                    final catIcon = _getExpenseCategoryIcon(expense.category);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: Theme.of(context).dividerColor.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Category Icon
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: catColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(catIcon, color: catColor, size: 24),
                                ),
                                const SizedBox(width: 14),

                                // Title and Badges
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        expense.localizedTitle(langCode),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          // Category Badge
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: catColor.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              expense.category.localizedLabel(langCode),
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: catColor,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),

                                          // Payment Method Badge
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: expense.isPaidInCash
                                                  ? Colors.amber.withValues(alpha: 0.15)
                                                  : Colors.blue.withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  expense.isPaidInCash
                                                      ? Icons.account_balance_wallet_rounded
                                                      : Icons.credit_card_rounded,
                                                  size: 13,
                                                  color: expense.isPaidInCash
                                                      ? Colors.amber.shade900
                                                      : Colors.blue.shade800,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  expense.paymentMethod.localizedLabel(langCode),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: expense.isPaidInCash
                                                        ? Colors.amber.shade900
                                                        : Colors.blue.shade800,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),

                                          // Receipt # if present
                                          if (expense.receiptNumber != null)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: Colors.grey.withValues(alpha: 0.12),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                expense.receiptNumber!,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontFamily: 'monospace',
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(width: 12),

                                // Amount & Delete
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '-${localizations.formatCurrency(expense.amount)}',
                                      style: const TextStyle(
                                        color: Colors.redAccent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 18),
                                      color: Colors.grey,
                                      tooltip: localizations.translate('delete'),
                                      onPressed: () => _showDeleteExpenseConfirm(
                                        context,
                                        provider,
                                        localizations,
                                        expense,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),

                            // Notes / Description
                            if (expense.description != null && expense.description!.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(8),
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).dividerColor.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  expense.description!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 8),
                            // Footer: Recorded by & Timestamp
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.person_outline, size: 13, color: Colors.grey),
                                    const SizedBox(width: 4),
                                    Text(
                                      expense.recordedBy,
                                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                                    ),
                                  ],
                                ),
                                Text(
                                  DateFormat('yyyy-MM-dd HH:mm').format(expense.timestamp),
                                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildMetricMiniBadge({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showDeleteExpenseConfirm(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
    ExpenseItem expense,
  ) async {
    final canDelete = await PermissionGuard.verifyOrPromptManager(
      context,
      permission: AppPermission.deleteExpense,
      actionTitle: '${localizations.translate('delete')} ${expense.localizedTitle(localizations.locale.languageCode)}',
    );
    if (!canDelete || !context.mounted) return;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(localizations.translate('deleteExpenseConfirm')),
          content: Text(
            '${expense.localizedTitle(localizations.locale.languageCode)} (${localizations.formatCurrency(expense.amount)})',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(localizations.translate('cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () async {
                final nav = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await provider.deleteExpense(expense.id);
                nav.pop();
                messenger.showSnackBar(
                  SnackBar(
                    backgroundColor: Colors.redAccent,
                    content: Text(localizations.translate('expenseDeletedSuccess')),
                  ),
                );
              },
              child: Text(localizations.translate('delete')),
            ),
          ],
        );
      },
    );
  }

  IconData _getExpenseCategoryIcon(ExpenseCategory cat) {
    switch (cat) {
      case ExpenseCategory.foodInventory:
        return Icons.restaurant_menu_rounded;
      case ExpenseCategory.utilitiesMaintenance:
        return Icons.build_circle_rounded;
      case ExpenseCategory.staffSalaries:
        return Icons.badge_rounded;
      case ExpenseCategory.pettyCashMisc:
        return Icons.receipt_long_rounded;
      case ExpenseCategory.transportationFuel:
        return Icons.local_gas_station_rounded;
    }
  }

  Color _getExpenseCategoryColor(ExpenseCategory cat) {
    switch (cat) {
      case ExpenseCategory.foodInventory:
        return Colors.orange;
      case ExpenseCategory.utilitiesMaintenance:
        return Colors.blueGrey;
      case ExpenseCategory.staffSalaries:
        return Colors.indigo;
      case ExpenseCategory.pettyCashMisc:
        return Colors.teal;
      case ExpenseCategory.transportationFuel:
        return Colors.deepOrange;
    }
  }

  // ===========================================================================
  // TAB 5: GLOBAL PRICING & CAMPAIGNS MANAGEMENT
  // ===========================================================================
  Widget _buildCampaignsTab(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations localizations,
    bool isDark,
  ) {
    final langCode = localizations.locale.languageCode;
    final allCampaigns = provider.campaigns;

    // Filter campaigns based on _campaignFilter
    final filtered = allCampaigns.where((c) {
      switch (_campaignFilter) {
        case 'active':
          return c.isCurrentlyActive();
        case 'scheduled':
          return c.isScheduled();
        case 'inactive':
          return !c.isActive || c.isExpired();
        case 'all':
        default:
          return true;
      }
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Institutional Pricing & Governance Header Banner
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                      : [const Color(0xFFF0FDF4), const Color(0xFFE2E8F0)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.teal.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.campaign_rounded, color: Colors.teal, size: 28),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              localizations.translate('globalCampaigns'),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              localizations.translate('campaignsSubtitle'),
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: Text(
                          localizations.translate('newCampaign'),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onPressed: () => CampaignEditorDialog.show(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Divider(),
                  const SizedBox(height: 12),

                  // Real-Time Financial Impact KPIs
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth > 650;
                      return Wrap(
                        spacing: 16,
                        runSpacing: 12,
                        children: [
                          _buildCampaignKpiCard(
                            title: localizations.translate('activeCampaignsCount'),
                            value: '${provider.activeCampaigns.length}',
                            subtitle: '${allCampaigns.length} total defined',
                            icon: Icons.flash_on_rounded,
                            color: Colors.amber.shade700,
                            isDark: isDark,
                            width: isWide ? (constraints.maxWidth - 32) / 3 : constraints.maxWidth,
                          ),
                          _buildCampaignKpiCard(
                            title: localizations.translate('activeDiscountsImpact'),
                            value: localizations.formatCurrency(provider.totalCampaignDiscountsGiven),
                            subtitle: 'Active discounts on folios',
                            icon: Icons.discount_rounded,
                            color: Colors.green.shade600,
                            isDark: isDark,
                            width: isWide ? (constraints.maxWidth - 32) / 3 : constraints.maxWidth,
                          ),
                          _buildCampaignKpiCard(
                            title: localizations.translate('activeSurchargesImpact'),
                            value: localizations.formatCurrency(provider.totalCampaignSurchargesCollected),
                            subtitle: 'Active surcharges on folios',
                            icon: Icons.trending_up_rounded,
                            color: Colors.deepOrange.shade600,
                            isDark: isDark,
                            width: isWide ? (constraints.maxWidth - 32) / 3 : constraints.maxWidth,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildCampaignFilterChip(
                  label: '${localizations.translate('filterAllCampaigns')} (${allCampaigns.length})',
                  value: 'all',
                ),
                const SizedBox(width: 8),
                _buildCampaignFilterChip(
                  label: '${localizations.translate('filterActive')} (${provider.activeCampaigns.length})',
                  value: 'active',
                ),
                const SizedBox(width: 8),
                _buildCampaignFilterChip(
                  label: '${localizations.translate('filterScheduled')} (${allCampaigns.where((c) => c.isScheduled()).length})',
                  value: 'scheduled',
                ),
                const SizedBox(width: 8),
                _buildCampaignFilterChip(
                  label: '${localizations.translate('filterInactive')} (${allCampaigns.where((c) => !c.isActive || c.isExpired()).length})',
                  value: 'inactive',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Campaign Cards
          if (filtered.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Column(
                  children: [
                    Icon(Icons.campaign_outlined, size: 64, color: Colors.grey.shade400),
                    const SizedBox(height: 12),
                    Text(
                      localizations.translate('noCampaignsFound'),
                      style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add_rounded),
                      label: Text(localizations.translate('createFirstCampaign')),
                      onPressed: () => CampaignEditorDialog.show(context),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final campaign = filtered[index];
                return _buildCampaignCard(context, provider, campaign, localizations, isDark, langCode);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildCampaignKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isDark,
    required double width,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 10,
                    color: isDark ? Colors.white38 : Colors.black45,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCampaignFilterChip({
    required String label,
    required String value,
  }) {
    final isSelected = _campaignFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: Colors.teal,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : null,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        fontSize: 13,
      ),
      onSelected: (_) {
        setState(() => _campaignFilter = value);
      },
    );
  }

  Widget _buildCampaignCard(
    BuildContext context,
    HotelProvider provider,
    GlobalCampaign campaign,
    AppLocalizations localizations,
    bool isDark,
    String langCode,
  ) {
    final isDiscount = campaign.type == CampaignType.discount;
    final themeColor = isDiscount ? Colors.teal : Colors.deepOrange;
    final isCurrentlyActive = campaign.isCurrentlyActive();
    final isScheduled = campaign.isScheduled();

    Color statusColor;
    String statusLabel;
    IconData statusIcon;

    if (isCurrentlyActive) {
      statusColor = Colors.green;
      statusLabel = localizations.translate('filterActive');
      statusIcon = Icons.check_circle_rounded;
    } else if (isScheduled) {
      statusColor = Colors.blue;
      statusLabel = localizations.translate('scheduledStatus');
      statusIcon = Icons.schedule_rounded;
    } else {
      statusColor = Colors.grey;
      statusLabel = localizations.translate('filterInactive');
      statusIcon = Icons.pause_circle_rounded;
    }

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isCurrentlyActive
              ? themeColor.withValues(alpha: 0.5)
              : (isDark ? Colors.white12 : Colors.black12),
          width: isCurrentlyActive ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Badges, Title & Switch
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isDiscount ? Icons.discount_rounded : Icons.trending_up_rounded,
                    color: themeColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(statusIcon, color: statusColor, size: 12),
                                const SizedBox(width: 4),
                                Text(
                                  statusLabel,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: themeColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${isDiscount ? "-" : "+"}${campaign.percentage.toStringAsFixed(0)}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        campaign.localizedTitle(langCode),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      if (campaign.titleAr != null &&
                          campaign.titleAr!.isNotEmpty &&
                          langCode != 'ar') ...[
                        Text(
                          campaign.titleAr!,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Active Switch
                Switch(
                  value: campaign.isActive,
                  activeTrackColor: themeColor,
                  onChanged: (val) async {
                    final authorized = await PermissionGuard.verifyOrPromptManager(
                      context,
                      permission: AppPermission.manageCampaigns,
                      actionTitle: val ? 'Activate Campaign' : 'Deactivate Campaign',
                    );
                    if (authorized && context.mounted) {
                      await provider.toggleCampaignActive(campaign.id, val);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Scope & Target Departments
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(
                  avatar: const Icon(Icons.tune_rounded, size: 14),
                  label: Text(
                    campaign.localizedScopeLabel(langCode),
                    style: const TextStyle(fontSize: 11),
                  ),
                  backgroundColor: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
                  padding: EdgeInsets.zero,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                Chip(
                  avatar: const Icon(Icons.date_range_rounded, size: 14),
                  label: Text(
                    '${DateFormat.yMMMd().format(campaign.startDate)} - ${DateFormat.yMMMd().format(campaign.endDate)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  backgroundColor: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
                  padding: EdgeInsets.zero,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ],
            ),

            if (campaign.description != null && campaign.description!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                campaign.localizedDescription(langCode) ?? campaign.description!,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
            ],

            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 4),

            // Footer: Creator & Actions
            Row(
              children: [
                Icon(Icons.person_outline_rounded, size: 14, color: isDark ? Colors.white38 : Colors.black38),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    campaign.createdBy,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.white54 : Colors.black45,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: localizations.translate('edit'),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  onPressed: () => CampaignEditorDialog.show(context, campaign: campaign),
                ),
                IconButton(
                  tooltip: localizations.translate('delete'),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                  onPressed: () => _confirmDeleteCampaign(context, provider, campaign, localizations),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteCampaign(
    BuildContext context,
    HotelProvider provider,
    GlobalCampaign campaign,
    AppLocalizations localizations,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(localizations.translate('deleteCampaign')),
        content: Text(
          '${localizations.translate('deleteCampaignConfirm')}\n\n"${campaign.localizedTitle(localizations.locale.languageCode)}"',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(localizations.translate('cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              final nav = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);
              nav.pop();

              final authorized = await PermissionGuard.verifyOrPromptManager(
                context,
                permission: AppPermission.manageCampaigns,
                actionTitle: localizations.translate('deleteCampaign'),
              );

              if (authorized && context.mounted) {
                await provider.deleteCampaign(campaign.id);
                messenger.showSnackBar(
                  SnackBar(
                    backgroundColor: Colors.redAccent,
                    content: Text(localizations.translate('campaignDeletedSuccess')),
                  ),
                );
              }
            },
            child: Text(localizations.translate('delete')),
          ),
        ],
      ),
    );
  }
}
