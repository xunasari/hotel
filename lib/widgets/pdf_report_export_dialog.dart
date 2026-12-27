import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../localization/app_localizations.dart';
import '../localization/language_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/hotel_provider.dart';
import '../services/pdf_report_service.dart';

/// Modal dialog for configuring and launching bilingual PDF reports
class PdfReportExportDialog extends StatefulWidget {
  final String initialPeriod;
  final double initialPeriodMultiplier;

  const PdfReportExportDialog({
    super.key,
    this.initialPeriod = 'today',
    this.initialPeriodMultiplier = 1.0,
  });

  @override
  State<PdfReportExportDialog> createState() => _PdfReportExportDialogState();
}

class _PdfReportExportDialogState extends State<PdfReportExportDialog> {
  late ReportTier _selectedTier;
  late String _selectedLanguage;
  late String _selectedPeriod;
  late double _periodMultiplier;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _selectedTier = ReportTier.executiveSummary;
    _selectedPeriod = widget.initialPeriod;
    _periodMultiplier = widget.initialPeriodMultiplier;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Default document language to match the active app language
    final langProvider = Provider.of<LanguageProvider>(context, listen: false);
    _selectedLanguage = langProvider.locale.languageCode;
  }

  void _onPeriodChanged(String period) {
    setState(() {
      _selectedPeriod = period;
      switch (period) {
        case 'today':
          _periodMultiplier = 1.0;
          break;
        case 'yesterday':
          _periodMultiplier = 0.95;
          break;
        case 'this_week':
          _periodMultiplier = 6.8;
          break;
        case 'past_30_days':
          _periodMultiplier = 29.5;
          break;
        case 'arbaeen':
          _periodMultiplier = 3.5;
          break;
        default:
          _periodMultiplier = 1.0;
      }
    });
  }

  PdfReportOptions _buildOptions(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.currentUser;
    final isAr = _selectedLanguage == 'ar';

    final periodLabel = _getPeriodLabel(_selectedPeriod, isAr);

    return PdfReportOptions(
      tier: _selectedTier,
      languageCode: _selectedLanguage,
      periodName: periodLabel,
      periodMultiplier: _periodMultiplier,
      generatedByName: user.localizedName(_selectedLanguage),
      generatedByRole: user.localizedRole(_selectedLanguage),
      generatedAt: DateTime.now(),
    );
  }

  String _getPeriodLabel(String period, bool isAr) {
    switch (period) {
      case 'today':
        return isAr ? 'اليوم (24 ساعة)' : 'Today (24 Hours)';
      case 'yesterday':
        return isAr ? 'يوم أمس' : 'Yesterday';
      case 'this_week':
        return isAr ? 'هذا الأسبوع' : 'This Week (7 Days)';
      case 'past_30_days':
        return isAr ? 'آخر 30 يوماً' : 'Past 30 Days';
      case 'arbaeen':
        return isAr ? 'موسم زيارة الأربعين المقدسة' : 'Arbaeen Pilgrimage Season';
      default:
        return isAr ? 'فترة مخصصة' : 'Custom Period';
    }
  }

  String _getFileName(PdfReportOptions options) {
    final dateStr = DateFormat('yyyyMMdd_HHmm').format(options.generatedAt);
    final tierStr = options.tier == ReportTier.executiveSummary ? 'Executive' : 'DetailedLedger';
    final langStr = options.isArabic ? 'AR' : 'EN';
    return 'GrandOasis_${tierStr}_${langStr}_$dateStr.pdf';
  }

  Future<void> _openPreview(BuildContext context) async {
    final hotelProvider = Provider.of<HotelProvider>(context, listen: false);
    final localizations = AppLocalizations.of(context);
    final options = _buildOptions(context);
    final fileName = _getFileName(options);

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _PdfPreviewDialog(
        hotelProvider: hotelProvider,
        options: options,
        fileName: fileName,
        localizations: localizations,
      ),
    );
  }

  Future<void> _printDirectly(BuildContext context) async {
    setState(() => _isProcessing = true);
    final hotelProvider = Provider.of<HotelProvider>(context, listen: false);
    final options = _buildOptions(context);
    final fileName = _getFileName(options);

    try {
      await Printing.layoutPdf(
        name: fileName,
        onLayout: (format) => PdfReportService.generateReport(
          hotelProvider: hotelProvider,
          options: options,
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error printing report: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _saveDirectly(BuildContext context) async {
    setState(() => _isProcessing = true);
    final hotelProvider = Provider.of<HotelProvider>(context, listen: false);
    final options = _buildOptions(context);
    final fileName = _getFileName(options);

    try {
      final pdfBytes = await PdfReportService.generateReport(
        hotelProvider: hotelProvider,
        options: options,
      );
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: fileName,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Banner
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: Color(0xFFC62828),
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            localizations.translate('exportPdfReport'),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            localizations.translate('pdfReportingModule'),
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? Colors.white70 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Section 1: Report Scope / Tier Selection
                Text(
                  localizations.translate('reportTier'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 10),

                // Option 1: Executive Summary Card
                InkWell(
                  onTap: () => setState(() => _selectedTier = ReportTier.executiveSummary),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _selectedTier == ReportTier.executiveSummary
                          ? theme.colorScheme.primary.withAlpha(25)
                          : isDark
                              ? Colors.grey.shade900
                              : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _selectedTier == ReportTier.executiveSummary
                            ? theme.colorScheme.primary
                            : isDark
                                ? Colors.grey.shade800
                                : Colors.grey.shade300,
                        width: _selectedTier == ReportTier.executiveSummary ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            _selectedTier == ReportTier.executiveSummary
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: _selectedTier == ReportTier.executiveSummary
                                ? theme.colorScheme.primary
                                : Colors.grey,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.workspace_premium_rounded,
                                      color: Colors.amber, size: 18),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      localizations.translate('tierExecutive'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                localizations.translate('tierExecutiveDesc'),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? Colors.white70 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Option 2: Detailed Accounting Ledger Card
                InkWell(
                  onTap: () => setState(() => _selectedTier = ReportTier.detailedLedger),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _selectedTier == ReportTier.detailedLedger
                          ? theme.colorScheme.primary.withAlpha(25)
                          : isDark
                              ? Colors.grey.shade900
                              : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _selectedTier == ReportTier.detailedLedger
                            ? theme.colorScheme.primary
                            : isDark
                                ? Colors.grey.shade800
                                : Colors.grey.shade300,
                        width: _selectedTier == ReportTier.detailedLedger ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            _selectedTier == ReportTier.detailedLedger
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: _selectedTier == ReportTier.detailedLedger
                                ? theme.colorScheme.primary
                                : Colors.grey,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.account_balance_rounded,
                                      color: Colors.teal, size: 18),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      localizations.translate('tierDetailed'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                localizations.translate('tierDetailedDesc'),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? Colors.white70 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Section 2: Document Language Selection
                Text(
                  localizations.translate('reportLanguage'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        avatar: const Text('🇺🇸', style: TextStyle(fontSize: 15)),
                        label: const Text('English (LTR)'),
                        selected: _selectedLanguage == 'en',
                        onSelected: (val) {
                          if (val) setState(() => _selectedLanguage = 'en');
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ChoiceChip(
                        avatar: const Text('🇮🇶', style: TextStyle(fontSize: 15)),
                        label: const Text('العربية (RTL - كربلاء)'),
                        selected: _selectedLanguage == 'ar',
                        onSelected: (val) {
                          if (val) setState(() => _selectedLanguage = 'ar');
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Section 3: Accounting Reporting Period
                Text(
                  localizations.translate('reportPeriod'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(localizations.translate('filterToday')),
                      selected: _selectedPeriod == 'today',
                      onSelected: (val) {
                        if (val) _onPeriodChanged('today');
                      },
                    ),
                    ChoiceChip(
                      label: Text(localizations.translate('filterYesterday')),
                      selected: _selectedPeriod == 'yesterday',
                      onSelected: (val) {
                        if (val) _onPeriodChanged('yesterday');
                      },
                    ),
                    ChoiceChip(
                      label: Text(localizations.translate('filterThisWeek')),
                      selected: _selectedPeriod == 'this_week',
                      onSelected: (val) {
                        if (val) _onPeriodChanged('this_week');
                      },
                    ),
                    ChoiceChip(
                      label: Text(localizations.translate('filterPast30Days')),
                      selected: _selectedPeriod == 'past_30_days',
                      onSelected: (val) {
                        if (val) _onPeriodChanged('past_30_days');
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
                        if (val) _onPeriodChanged('arbaeen');
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Section 4: Authorized Signatory Metadata Box
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey.shade900 : Colors.blueGrey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark ? Colors.grey.shade800 : Colors.blueGrey.shade200,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.verified_user_rounded,
                          size: 20, color: theme.colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${localizations.translate('preparedBy')}: ${user.displayName} (${user.localizedRole(localizations.locale.languageCode)})',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Section 5: Action Buttons
                if (_isProcessing)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Primary Button: Interactive Preview & Print
                      FilledButton.icon(
                        icon: const Icon(Icons.preview_rounded),
                        label: Text(localizations.translate('previewAndPrint')),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          backgroundColor: const Color(0xFFC62828),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () => _openPreview(context),
                      ),
                      const SizedBox(height: 10),

                      // Secondary Buttons Row: Direct Print & Direct Save
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.print_rounded, size: 18),
                              label: Text(localizations.translate('printDirect')),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () => _printDirectly(context),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.download_rounded, size: 18),
                              label: Text(localizations.translate('savePdf')),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () => _saveDirectly(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full interactive preview dialog powered by package:printing
class _PdfPreviewDialog extends StatelessWidget {
  final HotelProvider hotelProvider;
  final PdfReportOptions options;
  final String fileName;
  final AppLocalizations localizations;

  const _PdfPreviewDialog({
    required this.hotelProvider,
    required this.options,
    required this.fileName,
    required this.localizations,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = options.tier == ReportTier.executiveSummary
        ? localizations.translate('executiveSummaryTitle')
        : localizations.translate('detailedLedgerTitle');

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 950,
          height: 850,
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: theme.colorScheme.surface,
              title: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
              actions: [
                Chip(
                  label: Text(
                    options.isArabic ? 'العربية (RTL)' : 'English',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  backgroundColor: theme.colorScheme.primary.withAlpha(30),
                ),
                const SizedBox(width: 12),
              ],
            ),
            body: PdfPreview(
              build: (format) => PdfReportService.generateReport(
                hotelProvider: hotelProvider,
                options: options,
              ),
              pdfFileName: fileName,
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
              loadingWidget: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Rendering Bilingual PDF...'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
