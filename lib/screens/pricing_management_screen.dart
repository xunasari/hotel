import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/app_user.dart';
import '../models/menu_catalog.dart';
import '../models/order_item.dart';
import '../models/room_type_pricing.dart';
import '../providers/auth_provider.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/permission_guard.dart';
import '../widgets/user_profile_button.dart';

class PricingManagementScreen extends StatefulWidget {
  const PricingManagementScreen({super.key});

  @override
  State<PricingManagementScreen> createState() => _PricingManagementScreenState();
}

class _PricingManagementScreenState extends State<PricingManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  OrderCategory? _serviceCategoryFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openRoomTypeEditDialog(
    BuildContext context,
    HotelProvider provider,
    RoomTypePricing pricing,
    AppLocalizations loc,
  ) async {
    final allowed = await PermissionGuard.verifyOrPromptManager(
      context,
      permission: AppPermission.overrideSeasonalPricing,
      actionTitle: loc.translate('editRoomTypeTariff'),
    );
    if (!allowed || !context.mounted) return;

    final rateController = TextEditingController(text: pricing.defaultRate.toStringAsFixed(0));
    bool applyToUnbooked = false;
    final preview = provider.previewRoomTypePriceUpdate(pricing.roomType);
    final updatedBy = context.read<AuthProvider>().currentUser.displayName;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final parsedRate = double.tryParse(rateController.text.trim());
          return AlertDialog(
            title: Text(
              '${loc.translate('editRoomTypeTariff')} • ${loc.roomTypeLabel(pricing.roomType.name)}',
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: rateController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: loc.translate('newBaseRate'),
                        prefixIcon: const Icon(Icons.attach_money_rounded),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Default future/new booking note
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryNavy.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 18, color: AppTheme.primaryNavy),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              loc.translate('futureBookingsDefaultNote'),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Explicit Opt-In Toggle for Unbooked Rooms
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: applyToUnbooked,
                      onChanged: (val) => setDialogState(() => applyToUnbooked = val),
                      title: Text(
                        loc.translate('updateUnbookedToggle'),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        loc.translate('updateUnbookedSubtitle'),
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Live Preview Count Banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (applyToUnbooked ? AppTheme.accentGold : Colors.blueGrey)
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (applyToUnbooked ? AppTheme.accentGold : Colors.blueGrey)
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('pricePreviewSummary'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '• ${loc.translate('unbookedRoomsImpact')}: ${preview.unbookedCount}'
                            '${applyToUnbooked && parsedRate != null ? ' → ${loc.formatCurrency(parsedRate)}' : ' (unchanged unless toggled)'}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            '• ${loc.translate('protectedRoomsImpact')}: ${preview.protectedTotalCount}',
                            style: const TextStyle(fontSize: 12, color: Colors.green),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(loc.translate('cancel')),
              ),
              FilledButton(
                onPressed: (parsedRate == null || parsedRate <= 0)
                    ? null
                    : () async {
                        final res = await provider.updateRoomTypePricing(
                          roomType: pricing.roomType,
                          newRate: parsedRate,
                          applyToUnbookedRooms: applyToUnbooked,
                          updatedBy: updatedBy,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted && res.success) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${loc.translate('pricingUpdatedSuccess')} '
                                '(${loc.roomTypeLabel(pricing.roomType.name)}: ${loc.formatCurrency(parsedRate)}'
                                '${res.updatedRoomCount > 0 ? ' • ${res.updatedRoomCount} rooms updated' : ''})',
                              ),
                              backgroundColor: AppTheme.statusEmptyGreen,
                            ),
                          );
                        }
                      },
                child: Text(loc.translate('save')),
              ),
            ],
          );
        },
      ),
    );
    rateController.dispose();
  }

  Future<void> _openServiceEditorDialog(
    BuildContext context,
    HotelProvider provider,
    AppLocalizations loc, {
    MenuItemCatalog? existing,
  }) async {
    final allowed = await PermissionGuard.verifyOrPromptManager(
      context,
      permission: AppPermission.overrideSeasonalPricing,
      actionTitle: existing != null
          ? loc.translate('editServiceItem')
          : loc.translate('addServiceItem'),
    );
    if (!allowed || !context.mounted) return;

    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final titleArCtrl = TextEditingController(text: existing?.titleAr ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null ? existing.defaultPrice.toStringAsFixed(2) : '',
    );
    var category = existing?.category ?? OrderCategory.service;
    var isActive = existing?.isActive ?? true;
    final updatedBy = context.read<AuthProvider>().currentUser.displayName;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final parsedPrice = double.tryParse(priceCtrl.text.trim());
          final canSave = titleCtrl.text.trim().isNotEmpty && parsedPrice != null && parsedPrice >= 0;
          return AlertDialog(
            title: Text(
              existing != null
                  ? loc.translate('editServiceItem')
                  : loc.translate('addServiceItem'),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: loc.translate('itemName'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: titleArCtrl,
                      decoration: InputDecoration(
                        labelText: '${loc.translate('itemName')} (AR)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<OrderCategory>(
                      initialValue: category,
                      decoration: InputDecoration(
                        labelText: loc.translate('category'),
                        border: const OutlineInputBorder(),
                      ),
                      items: OrderCategory.values
                          .map((c) => DropdownMenuItem(value: c, child: Text(c.name)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => category = val);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: loc.translate('itemPrice'),
                        prefixIcon: const Icon(Icons.attach_money_rounded),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: isActive,
                      onChanged: (val) => setDialogState(() => isActive = val),
                      title: Text(loc.translate('serviceActiveLabel'), style: const TextStyle(fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(loc.translate('cancel')),
              ),
              FilledButton(
                onPressed: !canSave
                    ? null
                    : () async {
                        final item = MenuItemCatalog(
                          id: existing?.resolvedId,
                          title: titleCtrl.text.trim(),
                          titleAr: titleArCtrl.text.trim().isNotEmpty
                              ? titleArCtrl.text.trim()
                              : titleCtrl.text.trim(),
                          category: category,
                          defaultPrice: parsedPrice,
                          iconCode: existing?.iconCode ?? 'service',
                          isActive: isActive,
                          updatedBy: updatedBy,
                        );
                        await provider.upsertServiceCatalogItem(item);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                child: Text(loc.translate('save')),
              ),
            ],
          );
        },
      ),
    );
    titleCtrl.dispose();
    titleArCtrl.dispose();
    priceCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HotelProvider>();
    final loc = AppLocalizations.of(context);
    final pricingList = provider.roomTypePricingList;
    final services = provider.serviceCatalog.where((s) {
      if (_serviceCategoryFilter != null && s.category != _serviceCategoryFilter) return false;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(loc.translate('centralizedPricing'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            Text(loc.translate('centralizedPricingSubtitle'), style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
        actions: const [
          UserProfileButton(),
          SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(icon: const Icon(Icons.hotel_rounded), text: loc.translate('roomTypeTariffsTab')),
            Tab(icon: const Icon(Icons.room_service_rounded), text: loc.translate('serviceCatalogTab')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Room Type Tariffs
          ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: pricingList.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    color: AppTheme.primaryNavy.withValues(alpha: 0.06),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(Icons.verified_user_outlined, color: AppTheme.primaryNavy),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              loc.translate('futureBookingsDefaultNote'),
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              final pricing = pricingList[index - 1];
              final preview = provider.previewRoomTypePriceUpdate(pricing.roomType);
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.accentGold.withValues(alpha: 0.16),
                    child: const Icon(Icons.bed_rounded, color: AppTheme.accentGold),
                  ),
                  title: Text(
                    loc.roomTypeLabel(pricing.roomType.name),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${loc.translate('unbookedRoomsImpact')}: ${preview.unbookedCount} • '
                    '${loc.translate('protectedRoomsImpact')}: ${preview.protectedTotalCount}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${loc.formatCurrency(pricing.defaultRate)} / ${loc.translate('night')}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          color: AppTheme.accentGold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: loc.translate('edit'),
                        icon: const Icon(Icons.edit_rounded),
                        onPressed: () => _openRoomTypeEditDialog(context, provider, pricing, loc),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          // Tab 2: Add-On Services & Dining Catalog
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ChoiceChip(
                              label: Text(loc.translate('filterAll')),
                              selected: _serviceCategoryFilter == null,
                              onSelected: (_) => setState(() => _serviceCategoryFilter = null),
                            ),
                            const SizedBox(width: 8),
                            for (final cat in [OrderCategory.food, OrderCategory.drink, OrderCategory.service])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(cat.name),
                                  selected: _serviceCategoryFilter == cat,
                                  onSelected: (_) => setState(() => _serviceCategoryFilter = cat),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => _openServiceEditorDialog(context, provider, loc),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(loc.translate('addServiceItem')),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  loc.translate('serviceHistoryNote'),
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: services.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = services[index];
                    return ListTile(
                      title: Text(
                        item.localizedTitle(loc.locale.languageCode),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          decoration: item.isActive ? null : TextDecoration.lineThrough,
                        ),
                      ),
                      subtitle: Text('${item.category.name} • ${item.isActive ? 'Active' : 'Hidden'}', style: const TextStyle(fontSize: 12)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            loc.formatCurrency(item.defaultPrice),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: loc.translate('edit'),
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            onPressed: () => _openServiceEditorDialog(context, provider, loc, existing: item),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
