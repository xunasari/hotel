import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../models/app_user.dart';
import '../models/global_campaign.dart';
import '../providers/auth_provider.dart';
import '../providers/hotel_provider.dart';
import 'permission_guard.dart';

class CampaignEditorDialog extends StatefulWidget {
  final GlobalCampaign? campaign;

  const CampaignEditorDialog({
    super.key,
    this.campaign,
  });

  /// Static helper method to verify manager permissions before launching editor
  static Future<void> show(BuildContext context, {GlobalCampaign? campaign}) async {
    final loc = AppLocalizations.of(context);
    final actionTitle = campaign != null
        ? loc.translate('editCampaign')
        : loc.translate('newCampaign');

    final authorized = await PermissionGuard.verifyOrPromptManager(
      context,
      permission: AppPermission.manageCampaigns,
      actionTitle: actionTitle,
    );

    if (!authorized || !context.mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => CampaignEditorDialog(campaign: campaign),
    );
  }

  @override
  State<CampaignEditorDialog> createState() => _CampaignEditorDialogState();
}

class _CampaignEditorDialogState extends State<CampaignEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _titleArController;
  late TextEditingController _descController;

  late CampaignType _selectedType;
  late CampaignScope _selectedScope;
  late double _percentage;
  late bool _appliesToRooms;
  late bool _appliesToDining;
  late bool _appliesToTransport;
  late DateTime _startDate;
  late DateTime _endDate;
  late bool _isActive;

  static const List<double> _presetSteps = [5.0, 10.0, 15.0, 20.0, 25.0, 50.0];

  @override
  void initState() {
    super.initState();
    final c = widget.campaign;
    final now = DateTime.now();

    _titleController = TextEditingController(text: c?.title ?? '');
    _titleArController = TextEditingController(text: c?.titleAr ?? '');
    _descController = TextEditingController(text: c?.description ?? '');

    _selectedType = c?.type ?? CampaignType.discount;
    _selectedScope = c?.scope ?? CampaignScope.entireHotel;
    _percentage = c?.percentage ?? 10.0;
    _appliesToRooms = c?.appliesToRooms ?? true;
    _appliesToDining = c?.appliesToDining ?? true;
    _appliesToTransport = c?.appliesToTransportation ?? true;
    _startDate = c?.startDate ?? now;
    _endDate = c?.endDate ?? now.add(const Duration(days: 14));
    _isActive = c?.isActive ?? true;

    _updateScopeFlags(_selectedScope);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _titleArController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _updateScopeFlags(CampaignScope scope) {
    switch (scope) {
      case CampaignScope.entireHotel:
        _appliesToRooms = true;
        _appliesToDining = true;
        _appliesToTransport = true;
        break;
      case CampaignScope.roomsOnly:
        _appliesToRooms = true;
        _appliesToDining = false;
        _appliesToTransport = false;
        break;
      case CampaignScope.restaurantOnly:
        _appliesToRooms = false;
        _appliesToDining = true;
        _appliesToTransport = false;
        break;
      case CampaignScope.custom:
        // Keep whatever custom checkboxes are checked
        if (!_appliesToRooms && !_appliesToDining && !_appliesToTransport) {
          _appliesToRooms = true;
        }
        break;
    }
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate.add(const Duration(days: 7));
        }
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate.isAfter(_startDate) ? _endDate : _startDate,
      firstDate: _startDate,
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked != null) {
      setState(() {
        _endDate = picked;
      });
    }
  }

  void _setPresetDuration(int days) {
    setState(() {
      _startDate = DateTime.now();
      _endDate = _startDate.add(Duration(days: days));
    });
  }

  void _saveCampaign() {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedScope == CampaignScope.custom &&
        !_appliesToRooms &&
        !_appliesToDining &&
        !_appliesToTransport) {
      final loc = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(loc.translate('selectAtLeastOneDepartment')),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    final loc = AppLocalizations.of(context);
    final auth = context.read<AuthProvider>();
    final hotel = context.read<HotelProvider>();
    final isEditing = widget.campaign != null;

    final updated = GlobalCampaign.create(
      id: widget.campaign?.id ?? 'camp_${DateTime.now().millisecondsSinceEpoch}',
      title: _titleController.text.trim(),
      titleAr: _titleArController.text.trim().isNotEmpty ? _titleArController.text.trim() : null,
      type: _selectedType,
      percentage: _percentage,
      scope: _selectedScope,
      appliesToRooms: _appliesToRooms,
      appliesToDining: _appliesToDining,
      appliesToTransportation: _appliesToTransport,
      startDate: _startDate,
      endDate: _endDate,
      isActive: _isActive,
      createdBy: widget.campaign?.createdBy ??
          auth.currentUser.localizedName(loc.locale.languageCode),
      description: _descController.text.trim().isNotEmpty ? _descController.text.trim() : null,
      createdAt: widget.campaign?.createdAt ?? DateTime.now(),
    );

    if (isEditing) {
      hotel.updateCampaign(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(loc.translate('campaignUpdatedSuccess')),
          backgroundColor: Colors.teal.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      hotel.addCampaign(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(loc.translate('campaignCreatedSuccess')),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isEditing = widget.campaign != null;
    final isDiscount = _selectedType == CampaignType.discount;
    final themeColor = isDiscount ? Colors.teal : Colors.deepOrange;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 780),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: themeColor.withValues(alpha: isDark ? 0.25 : 0.12),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                border: Border(
                  bottom: BorderSide(color: themeColor.withValues(alpha: 0.3)),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: themeColor.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isDiscount ? Icons.discount_rounded : Icons.trending_up_rounded,
                      color: themeColor,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEditing
                              ? loc.translate('editCampaign')
                              : loc.translate('newCampaign'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          loc.translate('campaignsSubtitle'),
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Form Body
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  children: [
                    // Campaign Type Selection (Discount vs Surcharge)
                    Text(
                      loc.translate('campaignType'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => _selectedType = CampaignType.discount),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                              decoration: BoxDecoration(
                                color: isDiscount
                                    ? Colors.teal.withValues(alpha: isDark ? 0.3 : 0.15)
                                    : (isDark ? Colors.grey.shade900 : Colors.grey.shade100),
                                border: Border.all(
                                  color: isDiscount ? Colors.teal : Colors.grey.shade400,
                                  width: isDiscount ? 2 : 1,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.discount_rounded,
                                    color: isDiscount ? Colors.teal : Colors.grey,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      loc.translate('bulkDiscount'),
                                      style: TextStyle(
                                        fontWeight: isDiscount ? FontWeight.bold : FontWeight.normal,
                                        color: isDiscount ? Colors.teal : null,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => _selectedType = CampaignType.surcharge),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                              decoration: BoxDecoration(
                                color: !isDiscount
                                    ? Colors.deepOrange.withValues(alpha: isDark ? 0.3 : 0.15)
                                    : (isDark ? Colors.grey.shade900 : Colors.grey.shade100),
                                border: Border.all(
                                  color: !isDiscount ? Colors.deepOrange : Colors.grey.shade400,
                                  width: !isDiscount ? 2 : 1,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.trending_up_rounded,
                                    color: !isDiscount ? Colors.deepOrange : Colors.grey,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      loc.translate('bulkSurcharge'),
                                      style: TextStyle(
                                        fontWeight: !isDiscount ? FontWeight.bold : FontWeight.normal,
                                        color: !isDiscount ? Colors.deepOrange : null,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Title Inputs
                    TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: loc.translate('campaignTitle'),
                        hintText: loc.translate('campaignTitleHint'),
                        prefixIcon: const Icon(Icons.title_rounded),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return loc.translate('fieldRequired');
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _titleArController,
                      decoration: InputDecoration(
                        labelText: loc.translate('campaignTitleAr'),
                        hintText: 'مثال: تخفيض الأربعين 10%',
                        prefixIcon: const Icon(Icons.language_rounded),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Step-Based Percentage Slider
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: themeColor.withValues(alpha: isDark ? 0.15 : 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: themeColor.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                loc.translate('campaignPercentage'),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: themeColor,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${isDiscount ? "-" : "+"}${_percentage.toStringAsFixed(0)}%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Slider(
                            value: _percentage,
                            min: 5.0,
                            max: 100.0,
                            divisions: 19, // Exactly 5% steps
                            activeColor: themeColor,
                            label: '${_percentage.toStringAsFixed(0)}%',
                            onChanged: (val) {
                              setState(() {
                                _percentage = (val / 5.0).round() * 5.0;
                              });
                            },
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: _presetSteps.map((step) {
                              final isSelected = (_percentage - step).abs() < 0.1;
                              return ChoiceChip(
                                label: Text('${step.toStringAsFixed(0)}%'),
                                selected: isSelected,
                                selectedColor: themeColor,
                                labelStyle: TextStyle(
                                  color: isSelected ? Colors.white : null,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  fontSize: 12,
                                ),
                                onSelected: (_) {
                                  setState(() => _percentage = step);
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Target Scope Selection
                    Text(
                      loc.translate('targetScope'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<CampaignScope>(
                      initialValue: _selectedScope,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                        prefixIcon: Icon(Icons.tune_rounded),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: CampaignScope.entireHotel,
                          child: Text(
                            loc.translate('scopeEntireHotel'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: CampaignScope.roomsOnly,
                          child: Text(
                            loc.translate('scopeRoomsOnly'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: CampaignScope.restaurantOnly,
                          child: Text(
                            loc.translate('scopeRestaurantOnly'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: CampaignScope.custom,
                          child: Text(
                            loc.translate('scopeCustom'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedScope = val;
                            _updateScopeFlags(val);
                          });
                        }
                      },
                    ),

                    if (_selectedScope == CampaignScope.custom) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade400),
                        ),
                        child: Column(
                          children: [
                            CheckboxListTile(
                              title: Text(loc.translate('departmentRooms')),
                              value: _appliesToRooms,
                              dense: true,
                              activeColor: themeColor,
                              onChanged: (v) => setState(() => _appliesToRooms = v ?? false),
                            ),
                            CheckboxListTile(
                              title: Text(loc.translate('departmentDining')),
                              value: _appliesToDining,
                              dense: true,
                              activeColor: themeColor,
                              onChanged: (v) => setState(() => _appliesToDining = v ?? false),
                            ),
                            CheckboxListTile(
                              title: Text(loc.translate('departmentTransportation')),
                              value: _appliesToTransport,
                              dense: true,
                              activeColor: themeColor,
                              onChanged: (v) => setState(() => _appliesToTransport = v ?? false),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),

                    // Date Range
                    Text(
                      loc.translate('campaignDateRange'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today_rounded, size: 16),
                            label: Text(
                              DateFormat.yMMMd().format(_startDate),
                              style: const TextStyle(fontSize: 12),
                            ),
                            onPressed: _pickStartDate,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(Icons.arrow_forward_rounded, size: 16),
                        ),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.event_rounded, size: 16),
                            label: Text(
                              DateFormat.yMMMd().format(_endDate),
                              style: const TextStyle(fontSize: 12),
                            ),
                            onPressed: _pickEndDate,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('1 Week', style: TextStyle(fontSize: 11)),
                          onPressed: () => _setPresetDuration(7),
                        ),
                        ActionChip(
                          label: const Text('2 Weeks', style: TextStyle(fontSize: 11)),
                          onPressed: () => _setPresetDuration(14),
                        ),
                        ActionChip(
                          label: const Text('30 Days', style: TextStyle(fontSize: 11)),
                          onPressed: () => _setPresetDuration(30),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Active Status Switch
                    SwitchListTile(
                      title: Text(
                        loc.translate('activeStatus'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        loc.translate('activeStatusSubtitle'),
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: _isActive,
                      activeTrackColor: themeColor,
                      contentPadding: EdgeInsets.zero,
                      onChanged: (val) => setState(() => _isActive = val),
                    ),
                    const SizedBox(height: 12),

                    // Description
                    TextFormField(
                      controller: _descController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: loc.translate('expenseDescription'),
                        hintText: 'e.g., Seasonal VIP promotion or weekend surge pricing',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                border: Border(
                  top: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(loc.translate('cancel')),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: themeColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.check_circle_rounded, size: 18),
                    label: Text(
                      isEditing ? loc.translate('save') : loc.translate('confirm'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: _saveCampaign,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
