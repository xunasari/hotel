import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/menu_catalog.dart';
import '../models/order_item.dart';
import '../models/room.dart';
import '../providers/hotel_provider.dart';
import '../theme/app_theme.dart';

class AddOrderDialog extends StatefulWidget {
  final Room room;

  const AddOrderDialog({super.key, required this.room});

  @override
  State<AddOrderDialog> createState() => _AddOrderDialogState();
}

class _AddOrderDialogState extends State<AddOrderDialog> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _customFormKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _titleArController = TextEditingController();
  final _priceController = TextEditingController();
  final _notesController = TextEditingController();

  OrderCategory _selectedCategory = OrderCategory.food;
  int _customQuantity = 1;
  OrderCategory? _catalogFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _titleController.dispose();
    _titleArController.dispose();
    _priceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _addCatalogItem(MenuItemCatalog item) async {
    final provider = Provider.of<HotelProvider>(context, listen: false);
    final loc = AppLocalizations.of(context);

    final orderItem = item.toOrderItem(quantity: 1);
    await provider.addOrderItem(widget.room.id, orderItem);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${loc.translate('orderAdded')}: ${item.title}'),
        duration: const Duration(seconds: 1),
        backgroundColor: AppTheme.accentGold,
      ),
    );
  }

  Future<void> _submitCustomItem() async {
    if (!_customFormKey.currentState!.validate()) return;

    final provider = Provider.of<HotelProvider>(context, listen: false);
    final loc = AppLocalizations.of(context);

    final price = double.tryParse(_priceController.text.trim()) ?? 0.0;
    final orderItem = OrderItem(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      title: _titleController.text.trim(),
      titleAr: _titleArController.text.trim().isNotEmpty ? _titleArController.text.trim() : null,
      category: _selectedCategory,
      unitPrice: price,
      quantity: _customQuantity,
      timestamp: DateTime.now(),
      notes: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
    );

    await provider.addOrderItem(widget.room.id, orderItem);

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(loc.translate('orderAdded')),
        backgroundColor: AppTheme.accentGold,
      ),
    );
  }

  IconData _getIconForCode(String code) {
    switch (code) {
      case 'sandwich':
      case 'burger':
        return Icons.lunch_dining_rounded;
      case 'breakfast':
        return Icons.bakery_dining_rounded;
      case 'mezze':
      case 'salad':
        return Icons.restaurant_rounded;
      case 'steak':
        return Icons.set_meal_rounded;
      case 'pizza':
        return Icons.local_pizza_rounded;
      case 'fruit':
        return Icons.eco_rounded;
      case 'coffee':
      case 'arabic_coffee':
        return Icons.coffee_rounded;
      case 'orange_juice':
      case 'lemonade':
      case 'soda':
        return Icons.local_bar_rounded;
      case 'water':
        return Icons.water_drop_rounded;
      case 'tea':
        return Icons.emoji_food_beverage_rounded;
      case 'laundry':
      case 'dry_clean':
        return Icons.local_laundry_service_rounded;
      case 'extra_bed':
        return Icons.bed_rounded;
      case 'shuttle':
        return Icons.airport_shuttle_rounded;
      case 'late_checkout':
        return Icons.access_time_filled_rounded;
      default:
        return Icons.room_service_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = context.watch<HotelProvider>();

    final catalogItems = provider.activeServiceCatalog.where((item) {
      if (_catalogFilter != null && item.category != _catalogFilter) return false;
      return true;
    }).toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.accentGold.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.room_service_rounded,
                          color: AppTheme.accentGold,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.translate('addOrderTitle'),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${loc.translate('room')} ${widget.room.roomNumber} • ${loc.translate('services')}',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Tabs: Popular Menu vs Custom Item
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  labelColor: Colors.white,
                  unselectedLabelColor: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  tabs: [
                    Tab(
                      icon: const Icon(Icons.fastfood_rounded, size: 18),
                      text: loc.translate('popularMenu'),
                    ),
                    Tab(
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      text: loc.translate('customItem'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Tab Views
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 1: Catalog
                    Column(
                      children: [
                        // Sub-filter chips
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              FilterChip(
                                label: Text(loc.translate('filterAll')),
                                selected: _catalogFilter == null,
                                onSelected: (_) => setState(() => _catalogFilter = null),
                              ),
                              const SizedBox(width: 6),
                              FilterChip(
                                label: Text(loc.translate('catFood')),
                                selected: _catalogFilter == OrderCategory.food,
                                onSelected: (_) => setState(() => _catalogFilter = OrderCategory.food),
                              ),
                              const SizedBox(width: 6),
                              FilterChip(
                                label: Text(loc.translate('catDrink')),
                                selected: _catalogFilter == OrderCategory.drink,
                                onSelected: (_) => setState(() => _catalogFilter = OrderCategory.drink),
                              ),
                              const SizedBox(width: 6),
                              FilterChip(
                                label: Text(loc.translate('catService')),
                                selected: _catalogFilter == OrderCategory.service,
                                onSelected: (_) => setState(() => _catalogFilter = OrderCategory.service),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        // Items List
                        Expanded(
                          child: ListView.separated(
                            itemCount: catalogItems.length,
                            separatorBuilder: (_, _) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final item = catalogItems[index];
                              return ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                leading: CircleAvatar(
                                  radius: 18,
                                  backgroundColor: AppTheme.accentGold.withValues(alpha: 0.12),
                                  child: Icon(
                                    _getIconForCode(item.iconCode),
                                    size: 18,
                                    color: AppTheme.accentGold,
                                  ),
                                ),
                                title: Text(
                                  loc.isArabic ? item.titleAr : item.title,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                ),
                                subtitle: Text(
                                  loc.formatCurrency(item.defaultPrice),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.accentGold,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(Icons.add_rounded, size: 16),
                                  label: Text(loc.translate('add')),
                                  onPressed: () => _addCatalogItem(item),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),

                    // Tab 2: Custom Item
                    SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 8),
                      child: Form(
                        key: _customFormKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Category Selector
                            Text(
                              loc.translate('category'),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<OrderCategory>(
                              initialValue: _selectedCategory,
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.category_outlined, size: 20),
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: OrderCategory.food,
                                  child: Text(loc.translate('catFood')),
                                ),
                                DropdownMenuItem(
                                  value: OrderCategory.drink,
                                  child: Text(loc.translate('catDrink')),
                                ),
                                DropdownMenuItem(
                                  value: OrderCategory.service,
                                  child: Text(loc.translate('catService')),
                                ),
                                DropdownMenuItem(
                                  value: OrderCategory.other,
                                  child: Text(loc.translate('catOther')),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedCategory = val);
                              },
                            ),

                            const SizedBox(height: 12),

                            // Item Name
                            Text(
                              loc.translate('itemName'),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _titleController,
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.description_outlined, size: 20),
                                hintText: loc.translate('enterItemName'),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return loc.translate('enterItemName');
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 12),

                            // Price & Quantity Row
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        loc.translate('itemPrice'),
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                      ),
                                      const SizedBox(height: 6),
                                      TextFormField(
                                        controller: _priceController,
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        decoration: const InputDecoration(
                                          prefixIcon: Icon(Icons.attach_money_rounded, size: 20),
                                          hintText: '15.00',
                                        ),
                                        validator: (val) {
                                          if (val == null || double.tryParse(val) == null || double.parse(val) <= 0) {
                                            return loc.translate('enterValidRate');
                                          }
                                          return null;
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        loc.translate('quantity'),
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                      ),
                                      const SizedBox(height: 6),
                                      DropdownButtonFormField<int>(
                                        initialValue: _customQuantity,
                                        decoration: const InputDecoration(
                                          prefixIcon: Icon(Icons.numbers_rounded, size: 20),
                                        ),
                                        items: [1, 2, 3, 4, 5, 6, 8, 10].map((q) {
                                          return DropdownMenuItem(value: q, child: Text('$q'));
                                        }).toList(),
                                        onChanged: (val) {
                                          if (val != null) setState(() => _customQuantity = val);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 12),

                            // Optional Notes
                            Text(
                              loc.translate('notesOrRequests'),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _notesController,
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.comment_outlined, size: 20),
                                hintText: 'e.g. Extra ice, delivery to balcony',
                              ),
                            ),

                            const SizedBox(height: 18),

                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _submitCustomItem,
                                icon: const Icon(Icons.add_shopping_cart_rounded),
                                label: Text(loc.translate('addItemBtn')),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
