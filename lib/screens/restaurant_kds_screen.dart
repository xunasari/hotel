import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/kitchen_order.dart';
import '../models/menu_catalog.dart';
import '../models/order_item.dart';
import '../models/transportation_trip.dart';
import '../providers/hotel_provider.dart';
import '../widgets/user_profile_button.dart';

class RestaurantKdsScreen extends StatefulWidget {
  const RestaurantKdsScreen({super.key});

  @override
  State<RestaurantKdsScreen> createState() => _RestaurantKdsScreenState();
}

class _RestaurantKdsScreenState extends State<RestaurantKdsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _kdsFilter = 'all'; // 'all', 'active', 'delivered'

  // Order Form State
  String? _selectedRoomNumber;
  MenuItemCatalog? _selectedCatalogItem;
  int _orderQuantity = 1;
  final TextEditingController _customItemController = TextEditingController();
  final TextEditingController _customPriceController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  OrderCategory _selectedCategory = OrderCategory.food;

  // Transportation Form State
  String? _transRoomNumber;
  String _selectedRoute = 'Najaf Int. Airport (VIP Shuttle)';
  String _selectedRouteAr = 'مطار النجف الأشرف الدولي (نقل خاص)';
  double _transCost = 45.0;
  final TextEditingController _driverNameController =
      TextEditingController(text: 'Karrar Al-Asadi');
  final TextEditingController _driverPhoneController =
      TextEditingController(text: '+964 780 123 4567');
  final TextEditingController _vehiclePlateController =
      TextEditingController(text: 'Baghdad 84210 (GMC Yukon)');
  bool _billToRoom = true;

  final List<Map<String, dynamic>> _shuttleRoutes = [
    {
      'en': 'Najaf Int. Airport (VIP Shuttle)',
      'ar': 'مطار النجف الأشرف الدولي (نقل خاص)',
      'cost': 45.0,
      'driver': 'Karrar Al-Asadi',
      'plate': 'Najaf 44120 (Toyota HiAce VIP)'
    },
    {
      'en': 'Baghdad Int. Airport Direct Transfer',
      'ar': 'مطار بغداد الدولي (نقل مباشر)',
      'cost': 90.0,
      'driver': 'Mustafa Al-Gharawi',
      'plate': 'Baghdad 91024 (Chevrolet Suburban)'
    },
    {
      'en': 'Haram Holy Shrine Continuous Shuttle',
      'ar': 'نقل مباشر إلى العتبتين المقدستين',
      'cost': 10.0,
      'driver': 'Hassan Al-Zubaidi',
      'plate': 'Karbala 1150 (Electric Minibus)'
    },
    {
      'en': 'Al-Hurr & Awn Shrines Pilgrimage Tour',
      'ar': 'زيارة مرقد الحر والشهيد عون عليهما السلام',
      'cost': 30.0,
      'driver': 'Ali Al-Janabi',
      'plate': 'Karbala 8820 (Hyundai Staria)'
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _customItemController.dispose();
    _customPriceController.dispose();
    _notesController.dispose();
    _driverNameController.dispose();
    _driverPhoneController.dispose();
    _vehiclePlateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hotelProvider = context.watch<HotelProvider>();

    final pendingCount = hotelProvider.pendingKitchenOrders.length;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              localizations.translate('restaurantKds'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              localizations.translate('kdsSubtitle'),
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white70 : Colors.black54,
              ),
            ),
          ],
        ),
        actions: const [
          UserProfileButton(),
          SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              icon: Badge(
                isLabelVisible: pendingCount > 0,
                label: Text('$pendingCount'),
                child: const Icon(Icons.kitchen_rounded),
              ),
              text: localizations.translate('liveKitchenDisplay'),
            ),
            Tab(
              icon: const Icon(Icons.restaurant_menu_rounded),
              text: localizations.translate('orderFoodRoomService'),
            ),
            Tab(
              icon: const Icon(Icons.airport_shuttle_rounded),
              text: localizations.translate('transportation'),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildKdsView(context, hotelProvider, localizations),
          _buildOrderPlacementView(context, hotelProvider, localizations),
          _buildTransportationView(context, hotelProvider, localizations),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 1: KITCHEN DISPLAY SYSTEM (KDS)
  // ===========================================================================
  Widget _buildKdsView(
    BuildContext context,
    HotelProvider hotelProvider,
    AppLocalizations localizations,
  ) {
    final orders = hotelProvider.kitchenOrders;
    final filtered = orders.where((o) {
      if (_kdsFilter == 'active') {
        return o.status == KitchenOrderStatus.pending ||
            o.status == KitchenOrderStatus.preparing ||
            o.status == KitchenOrderStatus.ready;
      }
      if (_kdsFilter == 'delivered') {
        return o.status == KitchenOrderStatus.delivered ||
            o.status == KitchenOrderStatus.cancelled;
      }
      return true;
    }).toList();

    return Column(
      children: [
        // Filter bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              FilterChip(
                selected: _kdsFilter == 'all',
                label: Text('${localizations.translate('allKdsOrders')} (${orders.length})'),
                onSelected: (_) => setState(() => _kdsFilter = 'all'),
              ),
              const SizedBox(width: 8),
              FilterChip(
                selected: _kdsFilter == 'active',
                avatar: const Icon(Icons.timer_outlined, size: 16),
                label: Text(
                  '${localizations.translate('activeOrders')} (${hotelProvider.pendingKitchenOrders.length})',
                ),
                onSelected: (_) => setState(() => _kdsFilter = 'active'),
              ),
              const SizedBox(width: 8),
              FilterChip(
                selected: _kdsFilter == 'delivered',
                avatar: const Icon(Icons.check_circle_outline, size: 16),
                label: Text(localizations.translate('statusDelivered')),
                onSelected: (_) => setState(() => _kdsFilter = 'delivered'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // Orders List / Grid
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.kitchen_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      Text(
                        localizations.translate('noItemsLogged'),
                        style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 900;
                    return GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isWide ? 3 : (constraints.maxWidth >= 600 ? 2 : 1),
                        childAspectRatio: isWide ? 1.55 : 1.45,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        return _buildKitchenTicketCard(
                          context,
                          filtered[index],
                          hotelProvider,
                          localizations,
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildKitchenTicketCard(
    BuildContext context,
    KitchenOrder order,
    HotelProvider hotelProvider,
    AppLocalizations localizations,
  ) {
    final isArabic = localizations.isArabic;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    Color statusColor;
    IconData statusIcon;
    String statusText;

    switch (order.status) {
      case KitchenOrderStatus.pending:
        statusColor = Colors.amber.shade800;
        statusIcon = Icons.hourglass_top_rounded;
        statusText = localizations.translate('statusPending');
        break;
      case KitchenOrderStatus.preparing:
        statusColor = Colors.deepOrange;
        statusIcon = Icons.soup_kitchen_rounded;
        statusText = localizations.translate('statusPreparing');
        break;
      case KitchenOrderStatus.ready:
        statusColor = Colors.green.shade700;
        statusIcon = Icons.check_circle_rounded;
        statusText = localizations.translate('statusReady');
        break;
      case KitchenOrderStatus.delivered:
        statusColor = Colors.grey.shade600;
        statusIcon = Icons.done_all_rounded;
        statusText = localizations.translate('statusDelivered');
        break;
      case KitchenOrderStatus.cancelled:
        statusColor = Colors.red.shade700;
        statusIcon = Icons.cancel_rounded;
        statusText = localizations.translate('statusCancelled');
        break;
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: order.status == KitchenOrderStatus.pending
              ? Colors.amber.shade400
              : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Room badge and status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.meeting_room_rounded,
                          size: 16, color: theme.colorScheme.onPrimaryContainer),
                      const SizedBox(width: 6),
                      Text(
                        '${localizations.translate('room')} ${order.roomNumber}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 14, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Item Name & Quantity
            Row(
              children: [
                Expanded(
                  child: Text(
                    isArabic ? (order.itemNameAr ?? order.itemName) : order.itemName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'x${order.quantity}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),

            // Price & time
            Text(
              '${localizations.formatCurrency(order.totalPrice)} • ${_formatTimeAgo(order.timestamp)}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),

            if (order.notes != null && order.notes!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50.withValues(alpha: isDark ? 0.1 : 1.0),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.amber.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.notes_rounded, size: 14, color: Colors.amber.shade800),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        order.notes!,
                        style: TextStyle(fontSize: 11, color: isDark ? Colors.amber.shade200 : Colors.amber.shade900),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const Spacer(),

            // Action Buttons
            Row(
              children: [
                if (order.status == KitchenOrderStatus.pending)
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        hotelProvider.updateKitchenOrderStatus(
                          order.id,
                          KitchenOrderStatus.preparing,
                        );
                      },
                      icon: const Icon(Icons.soup_kitchen_rounded, size: 16),
                      label: Text(localizations.translate('markPreparing')),
                    ),
                  )
                else if (order.status == KitchenOrderStatus.preparing)
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: Colors.green.shade700),
                      onPressed: () {
                        hotelProvider.updateKitchenOrderStatus(
                          order.id,
                          KitchenOrderStatus.ready,
                        );
                      },
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: Text(localizations.translate('markReady')),
                    ),
                  )
                else if (order.status == KitchenOrderStatus.ready)
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: Colors.blue.shade700),
                      onPressed: () {
                        hotelProvider.updateKitchenOrderStatus(
                          order.id,
                          KitchenOrderStatus.delivered,
                        );
                      },
                      icon: const Icon(Icons.done_all_rounded, size: 16),
                      label: Text(localizations.translate('markDelivered')),
                    ),
                  )
                else
                  Text(
                    localizations.translate('autoBilledToRoom'),
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  ),

                if (order.status == KitchenOrderStatus.pending) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: localizations.translate('cancel'),
                    icon: const Icon(Icons.close_rounded, color: Colors.red),
                    onPressed: () {
                      hotelProvider.updateKitchenOrderStatus(
                        order.id,
                        KitchenOrderStatus.cancelled,
                      );
                    },
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 2: ROOM SERVICE ORDER ENTRY
  // ===========================================================================
  Widget _buildOrderPlacementView(
    BuildContext context,
    HotelProvider hotelProvider,
    AppLocalizations localizations,
  ) {
    final occupiedRooms =
        hotelProvider.allRooms.where((r) => r.isOccupied).toList();
    final isArabic = localizations.isArabic;
    final popularItems = hotelProvider.activeServiceCatalog;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Card(
            elevation: 3,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.room_service_rounded,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              localizations.translate('orderFoodRoomService'),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              localizations.translate('selectRoomHelper'),
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 32),

                  // 1. Target Room Dropdown
                  Text(
                    localizations.translate('selectOccupiedRoom'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  if (occupiedRooms.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: Text(
                        isArabic
                            ? 'لا توجد أي غرف مشغولة حالياً لتسجيل طلبات عليها.'
                            : 'No occupied rooms currently available to charge orders.',
                        style: TextStyle(color: Colors.amber.shade900),
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: _selectedRoomNumber,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        prefixIcon: const Icon(Icons.meeting_room_outlined),
                      ),
                      hint: Text(localizations.translate('selectOccupiedRoom')),
                      items: occupiedRooms.map((room) {
                        return DropdownMenuItem<String>(
                          value: room.roomNumber,
                          child: Text(
                            '${localizations.translate('room')} ${room.roomNumber} - ${room.guest?.name ?? ''}',
                          ),
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedRoomNumber = val),
                    ),
                  const SizedBox(height: 24),

                  // 2. Menu Catalog Picker
                  Text(
                    localizations.translate('popularMenu'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: popularItems.map((item) {
                      final isSelected = _selectedCatalogItem?.title == item.title;
                      return ChoiceChip(
                        selected: isSelected,
                        avatar: Icon(
                          item.category == OrderCategory.food
                              ? Icons.restaurant
                              : Icons.local_cafe,
                          size: 16,
                        ),
                        label: Text(
                          '${isArabic ? item.titleAr : item.title} (${localizations.formatCurrency(item.defaultPrice)})',
                        ),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedCatalogItem = item;
                              _selectedCategory = item.category;
                              _customItemController.text =
                                  isArabic ? item.titleAr : item.title;
                              _customPriceController.text =
                                  item.defaultPrice.toStringAsFixed(2);
                            } else {
                              _selectedCatalogItem = null;
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // Custom Item and Price Inputs
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: _customItemController,
                          decoration: InputDecoration(
                            labelText: localizations.translate('itemName'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            prefixIcon: const Icon(Icons.fastfood_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _customPriceController,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: localizations.translate('itemPrice'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            prefixIcon: const Icon(Icons.attach_money),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Quantity
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade400),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove, size: 18),
                              onPressed: () {
                                if (_orderQuantity > 1) {
                                  setState(() => _orderQuantity--);
                                }
                              },
                            ),
                            Text(
                              '$_orderQuantity',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add, size: 18),
                              onPressed: () => setState(() => _orderQuantity++),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Notes input
                  TextFormField(
                    controller: _notesController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: localizations.translate('specialCookingNotes'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      prefixIcon: const Icon(Icons.note_alt_outlined),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Submit button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.send_rounded),
                      label: Text(
                        localizations.translate('addItemBtn'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      onPressed: occupiedRooms.isEmpty || _selectedRoomNumber == null
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final name = _customItemController.text.trim();
                              final price = double.tryParse(_customPriceController.text.trim()) ?? 0.0;
                              if (name.isEmpty || price <= 0) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(localizations.translate('enterItemName')),
                                  ),
                                );
                                return;
                              }

                              final orderItem = OrderItem(
                                id: 'ord_${DateTime.now().millisecondsSinceEpoch}',
                                title: name,
                                titleAr: _selectedCatalogItem?.titleAr ?? name,
                                category: _selectedCategory,
                                unitPrice: price,
                                quantity: _orderQuantity,
                                timestamp: DateTime.now(),
                              );

                              await hotelProvider.placeKitchenOrder(
                                roomNumber: _selectedRoomNumber!,
                                item: orderItem,
                                notes: _notesController.text.trim().isEmpty
                                    ? null
                                    : _notesController.text.trim(),
                              );

                              if (!mounted) return;
                              messenger.showSnackBar(
                                SnackBar(
                                  backgroundColor: Colors.green.shade700,
                                  content: Text(
                                    localizations.translate('orderPlacedSuccess'),
                                  ),
                                ),
                              );

                              // Clear inputs
                              setState(() {
                                _customItemController.clear();
                                _customPriceController.clear();
                                _notesController.clear();
                                _selectedCatalogItem = null;
                                _orderQuantity = 1;
                              });

                              // Switch to KDS live tab to see ticket
                              _tabController.animateTo(0);
                            },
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

  // ===========================================================================
  // TAB 3: PILGRIMAGE TRANSPORTATION BOOKING
  // ===========================================================================
  Widget _buildTransportationView(
    BuildContext context,
    HotelProvider hotelProvider,
    AppLocalizations localizations,
  ) {
    final trips = hotelProvider.transportationTrips;
    final occupiedRooms =
        hotelProvider.allRooms.where((r) => r.isOccupied).toList();
    final isArabic = localizations.isArabic;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Booking Card
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.directions_bus_rounded,
                              color: Theme.of(context).colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  localizations.translate('transportationTitle'),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  localizations.translate('bookShuttle'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 32),

                      // Route Selector Chips
                      Text(
                        localizations.translate('route'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _shuttleRoutes.map((routeData) {
                          final isSelected = _selectedRoute == routeData['en'];
                          return ChoiceChip(
                            selected: isSelected,
                            avatar: const Icon(Icons.pin_drop_rounded, size: 16),
                            label: Text(
                              '${isArabic ? routeData['ar'] : routeData['en']} (${localizations.formatCurrency(routeData['cost'] as double)})',
                            ),
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _selectedRoute = routeData['en'] as String;
                                  _selectedRouteAr = routeData['ar'] as String;
                                  _transCost = routeData['cost'] as double;
                                  _driverNameController.text =
                                      routeData['driver'] as String;
                                  _vehiclePlateController.text =
                                      routeData['plate'] as String;
                                });
                              }
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),

                      // Room Dropdown & Cost
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              initialValue: _transRoomNumber,
                              decoration: InputDecoration(
                                labelText: localizations.translate('room'),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                prefixIcon: const Icon(Icons.meeting_room_outlined),
                              ),
                              hint: Text(localizations.translate('selectOccupiedRoom')),
                              items: occupiedRooms.map((room) {
                                return DropdownMenuItem<String>(
                                  value: room.roomNumber,
                                  child: Text(
                                    '${localizations.translate('room')} ${room.roomNumber} - ${room.guest?.name ?? ''}',
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) => setState(() => _transRoomNumber = val),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              initialValue: _transCost.toStringAsFixed(2),
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(
                                labelText: localizations.translate('tripCost'),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                prefixIcon: const Icon(Icons.attach_money),
                              ),
                              onChanged: (val) {
                                _transCost = double.tryParse(val) ?? _transCost;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Driver & Vehicle
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _driverNameController,
                              decoration: InputDecoration(
                                labelText: localizations.translate('driverName'),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                prefixIcon: const Icon(Icons.person_outline),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _vehiclePlateController,
                              decoration: InputDecoration(
                                labelText: localizations.translate('vehiclePlate'),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                prefixIcon: const Icon(Icons.car_rental),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      CheckboxListTile(
                        value: _billToRoom,
                        contentPadding: EdgeInsets.zero,
                        title: Text(localizations.translate('billToRoomFolio')),
                        subtitle: Text(localizations.translate('autoBilledToRoom')),
                        onChanged: (val) => setState(() => _billToRoom = val ?? true),
                      ),
                      const SizedBox(height: 16),

                      // Submit Trip
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton.icon(
                          icon: const Icon(Icons.check_circle_rounded),
                          label: Text(
                            localizations.translate('bookNewTrip'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final driver = _driverNameController.text.trim();
                            final plate = _vehiclePlateController.text.trim();

                            final guestName = occupiedRooms
                                    .where((r) => r.roomNumber == _transRoomNumber)
                                    .firstOrNull
                                    ?.guest
                                    ?.name ??
                                'Pilgrim Guest';

                            final newTrip = TransportationTrip(
                              id: 'trip_${DateTime.now().millisecondsSinceEpoch}',
                              roomNumber: _transRoomNumber ?? 'Lobby',
                              guestName: guestName,
                              driverName: driver.isEmpty ? 'Karbala Shuttle Driver' : driver,
                              vehiclePlate: plate.isEmpty ? 'Karbala Taxi VIP' : plate,
                              route: _selectedRoute,
                              routeAr: _selectedRouteAr,
                              cost: _transCost,
                              paidByRoom: _billToRoom,
                              timestamp: DateTime.now(),
                              notes: 'VIP Pilgrimage Transfer',
                            );

                            await hotelProvider.bookTransportation(newTrip);

                            if (!mounted) return;
                            messenger.showSnackBar(
                              SnackBar(
                                backgroundColor: Colors.green.shade700,
                                content: Text(
                                  localizations.translate('tripBookedSuccess'),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Active & Recent Trips Log
              Text(
                localizations.translate('activeTrips'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: trips.length,
                itemBuilder: (context, index) {
                  final trip = trips[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.teal.shade50,
                        child: Icon(Icons.airport_shuttle, color: Colors.teal.shade700),
                      ),
                      title: Text(
                        trip.localizedRoute(localizations.locale.languageCode),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${localizations.translate('driverName')}: ${trip.driverName} • ${trip.vehiclePlate} ${trip.roomNumber.isNotEmpty ? "• ${localizations.translate('room')} ${trip.roomNumber}" : ""}',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            localizations.formatCurrency(trip.cost),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              trip.paidByRoom
                                  ? localizations.translate('billToRoomFolio')
                                  : 'Cash',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.green.shade800,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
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

  String _formatTimeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}
