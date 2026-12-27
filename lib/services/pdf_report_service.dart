import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/accounting_audit.dart';
import '../models/expense_item.dart';
import '../models/folio.dart';
import '../providers/hotel_provider.dart';

enum ReportTier {
  executiveSummary,
  detailedLedger,
}

class PdfReportOptions {
  final ReportTier tier;
  final String languageCode; // 'en' or 'ar'
  final String periodName;
  final double periodMultiplier;
  final String generatedByName;
  final String generatedByRole;
  final DateTime generatedAt;

  const PdfReportOptions({
    required this.tier,
    required this.languageCode,
    required this.periodName,
    this.periodMultiplier = 1.0,
    required this.generatedByName,
    required this.generatedByRole,
    required this.generatedAt,
  });

  bool get isArabic => languageCode == 'ar';
}

class PdfReportService {
  /// Generate a PDF document and return its raw byte array
  static Future<Uint8List> generateReport({
    required HotelProvider hotelProvider,
    required PdfReportOptions options,
  }) async {
    final doc = pw.Document();

    // 1. Load bundled Arabic Unicode TTF fonts first (offline-safe), with Google Fonts & Helvetica fallbacks
    pw.Font baseFont;
    pw.Font boldFont;
    try {
      final regularData = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
      baseFont = pw.Font.ttf(regularData);
      boldFont = pw.Font.ttf(boldData);
    } catch (_) {
      try {
        baseFont = await PdfGoogleFonts.cairoRegular();
        boldFont = await PdfGoogleFonts.cairoBold();
      } catch (_) {
        baseFont = pw.Font.helvetica();
        boldFont = pw.Font.helveticaBold();
      }
    }

    final isAr = options.isArabic;
    final textDir = isAr ? pw.TextDirection.rtl : pw.TextDirection.ltr;

    final theme = pw.ThemeData.withFont(
      base: baseFont,
      bold: boldFont,
    );

    final pageTheme = pw.PageTheme(
      theme: theme,
      textDirection: textDir,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
    );

    // Financial calculations scaled by period multiplier
    final mult = options.periodMultiplier;
    final grossRevenue = hotelProvider.todaysTotalRevenue * mult;
    final roomRev = hotelProvider.roomTotalRevenue * mult;
    final diningRev = hotelProvider.restaurantTotalRevenue * mult;
    final transportRev = hotelProvider.transportTotalRevenue * mult;
    final expenses = hotelProvider.totalOperatingExpenses * mult;
    final netProfit = grossRevenue - expenses;
    final receivables = hotelProvider.totalAccountsReceivable;

    if (options.tier == ReportTier.executiveSummary) {
      // =======================================================================
      // TIER 1: EXECUTIVE SUMMARY (OWNER'S VIEW)
      // =======================================================================
      doc.addPage(
        pw.MultiPage(
          pageTheme: pageTheme,
          header: (pw.Context ctx) => _buildReportHeader(
            ctx: ctx,
            options: options,
            titleEn: 'EXECUTIVE FINANCIAL SUMMARY',
            titleAr: 'الملخص المالي التنفيذي للإدارة',
            isArabic: isAr,
          ),
          footer: (pw.Context ctx) => _buildReportFooter(ctx, isAr),
          build: (pw.Context ctx) => [
            pw.SizedBox(height: 10),

            // Top KPI Summary Cards (2 rows of 3)
            pw.Text(
              isAr ? 'المؤشرات المالية الرئيسية' : 'Key Financial Indicators',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13),
            ),
            pw.SizedBox(height: 6),
            pw.Row(
              children: [
                pw.Expanded(
                  child: _kpiCard(
                    title: isAr ? 'إجمالي الإيرادات' : 'Gross Revenue',
                    value: '\$${grossRevenue.toStringAsFixed(2)}',
                    color: PdfColors.blue800,
                    isArabic: isAr,
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: _kpiCard(
                    title: isAr ? 'المصروفات التشغيلية' : 'Operating Expenses',
                    value: '\$${expenses.toStringAsFixed(2)}',
                    color: PdfColors.red800,
                    isArabic: isAr,
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: _kpiCard(
                    title: isAr ? 'صافي الدخل التشغيلي (سود خالص)' : 'Net Operating Income',
                    value: '\$${netProfit.toStringAsFixed(2)}',
                    color: netProfit >= 0 ? PdfColors.green800 : PdfColors.red900,
                    isArabic: isAr,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Row(
              children: [
                pw.Expanded(
                  child: _kpiCard(
                    title: isAr ? 'نسبة إشغال الغرف' : 'Room Occupancy Rate',
                    value: '${hotelProvider.occupancyRate.toStringAsFixed(1)}%',
                    subtitle: '${hotelProvider.occupiedRoomsCount} / ${hotelProvider.totalRoomsCount} ${isAr ? "غرفة مشغولة" : "Rooms Occupied"}',
                    color: PdfColors.purple800,
                    isArabic: isAr,
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: _kpiCard(
                    title: isAr ? 'إجمالي الذمم المدينة' : 'Accounts Receivable',
                    value: '\$${receivables.toStringAsFixed(2)}',
                    subtitle: isAr ? 'أرصدة الفوليو المستحقة' : 'Active Folio Balances',
                    color: PdfColors.amber900,
                    isArabic: isAr,
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: _kpiCard(
                    title: isAr ? 'النزلاء المقيمون' : 'In-House Guests',
                    value: '${hotelProvider.activeGuestsCount}',
                    subtitle: isAr ? 'نزيل مسجل حالياً' : 'Registered Pilgrims',
                    color: PdfColors.teal800,
                    isArabic: isAr,
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 16),
            pw.Divider(color: PdfColors.grey300),
            pw.SizedBox(height: 10),

            // Departmental Revenue Contribution Breakdown
            pw.Text(
              isAr ? 'توزيع الإيرادات حسب الأقسام' : 'Departmental Revenue Breakdown',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13),
            ),
            pw.SizedBox(height: 6),
            _buildDepartmentRevenueTable(
              isAr: isAr,
              roomRev: roomRev,
              diningRev: diningRev,
              transportRev: transportRev,
              grossRev: grossRevenue,
            ),

            pw.SizedBox(height: 16),
            pw.Divider(color: PdfColors.grey300),
            pw.SizedBox(height: 10),

            // Room Inventory Status Summary
            pw.Text(
              isAr
                  ? 'حالة مخزون الغرف (${hotelProvider.totalRoomsCount} غرفة)'
                  : 'Room Inventory Status (${hotelProvider.totalRoomsCount} Rooms)',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13),
            ),
            pw.SizedBox(height: 6),
            _buildInventoryGrid(hotelProvider, isAr),

            pw.SizedBox(height: 16),
            pw.Divider(color: PdfColors.grey300),
            pw.SizedBox(height: 10),

            // Operating Outlays Summary by Category
            pw.Text(
              isAr ? 'ملخص المصروفات التشغيلية حسب البند' : 'Operating Outlays by Category',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13),
            ),
            pw.SizedBox(height: 6),
            _buildExpensesCategorySummary(hotelProvider, isAr),

            pw.SizedBox(height: 24),

            // Executive Sign-off Block
            _buildExecutiveSignOff(options, isAr),
          ],
        ),
      );
    } else {
      // =======================================================================
      // TIER 2: DETAILED ACCOUNTING & AUDIT LEDGER (AUDITOR'S VIEW)
      // =======================================================================
      doc.addPage(
        pw.MultiPage(
          pageTheme: pageTheme,
          header: (pw.Context ctx) => _buildReportHeader(
            ctx: ctx,
            options: options,
            titleEn: 'DETAILED ACCOUNTING & AUDIT LEDGER',
            titleAr: 'دفتر الأستاذ والمراجعة المالية والتدقيق المفصل',
            isArabic: isAr,
          ),
          footer: (pw.Context ctx) => _buildReportFooter(ctx, isAr),
          build: (pw.Context ctx) => [
            pw.SizedBox(height: 8),

            // Section 1: Executive Financial Recap Box
            _buildFinancialRecapBanner(
              grossRevenue: grossRevenue,
              expenses: expenses,
              netProfit: netProfit,
              receivables: receivables,
              isAr: isAr,
            ),

            pw.SizedBox(height: 16),

            // Section 2: Itemized Guest Folios Ledger
            pw.Text(
              isAr ? 'سجل فواتير النزلاء والفوليو' : 'Guest Folios & Receivables Ledger',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
            ),
            pw.SizedBox(height: 5),
            _buildFoliosLedgerTable(hotelProvider.folios, isAr),

            pw.SizedBox(height: 16),

            // Section 3: Cashier Shift Handovers & Drawer Reconciliations
            pw.Text(
              isAr ? 'ورديات الكاشير وتطابق صندوق النقد' : 'Cashier Shifts & Drawer Reconciliations',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
            ),
            pw.SizedBox(height: 5),
            _buildShiftAuditsTable(hotelProvider.accountingAudits, isAr),

            pw.SizedBox(height: 16),

            // Section 4: Operating Expenses & Petty Cash Ledger
            pw.Text(
              isAr ? 'سجل المصروفات التشغيلية والنثريات' : 'Operating Expenses & Petty Cash Ledger',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
            ),
            pw.SizedBox(height: 5),
            _buildExpensesLedgerTable(hotelProvider.expenses, isAr),

            pw.SizedBox(height: 24),

            // Section 5: Dual Auditor / General Manager Sign-off
            _buildDualSignOff(options, isAr),
          ],
        ),
      );
    }

    return doc.save();
  }

  // ===========================================================================
  // REPORT HEADER & INSTITUTIONAL BRANDING
  // ===========================================================================
  static pw.Widget _buildReportHeader({
    required pw.Context ctx,
    required PdfReportOptions options,
    required String titleEn,
    required String titleAr,
    required bool isArabic,
  }) {
    final dateStr = DateFormat('yyyy-MM-dd HH:mm').format(options.generatedAt);
    final hotelName = isArabic ? 'فندق جراند أويسس - كربلاء' : 'Grand Oasis Hotel - Karbala';
    final location = isArabic ? 'كربلاء المقدسة، جمهورية العراق' : 'Karbala Al-Muqaddasa, Iraq';
    final reportTitle = isArabic ? titleAr : titleEn;

    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.blue900, width: 2),
        ),
      ),
      padding: const pw.EdgeInsets.only(bottom: 8),
      margin: const pw.EdgeInsets.only(bottom: 12),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Hotel Identity & Title
          pw.Column(
            crossAxisAlignment:
                isArabic ? pw.CrossAxisAlignment.end : pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                hotelName,
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue900,
                ),
              ),
              pw.Text(
                location,
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                reportTitle,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.amber900,
                ),
              ),
            ],
          ),

          // Meta: Period, Timestamp, Staff
          pw.Column(
            crossAxisAlignment:
                isArabic ? pw.CrossAxisAlignment.start : pw.CrossAxisAlignment.end,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: pw.BoxDecoration(
                  color: PdfColors.blue50,
                  borderRadius: pw.BorderRadius.circular(4),
                  border: pw.Border.all(color: PdfColors.blue200),
                ),
                child: pw.Text(
                  '${isArabic ? "الفترة" : "Period"}: ${options.periodName}',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue900,
                  ),
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                '${isArabic ? "تاريخ الإصدار" : "Issued"}: $dateStr',
                style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
              ),
              pw.Text(
                '${isArabic ? "المصدر" : "By"}: ${options.generatedByName} (${options.generatedByRole})',
                style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // REPORT FOOTER
  // ===========================================================================
  static pw.Widget _buildReportFooter(pw.Context ctx, bool isArabic) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey300, width: 0.8),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            isArabic
                ? 'وثيقة مالية سرية - إدارة فندق جراند أويسس، كربلاء'
                : 'Confidential Financial Statement - Grand Oasis Hotel, Karbala',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
          pw.Text(
            isArabic
                ? 'صفحة ${ctx.pageNumber} من ${ctx.pagesCount}'
                : 'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey700,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // HELPER WIDGETS (KPI CARD, TABLES, SIGN-OFF)
  // ===========================================================================
  static pw.Widget _kpiCard({
    required String title,
    required String value,
    String? subtitle,
    required PdfColor color,
    required bool isArabic,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: color, width: 1.2),
      ),
      child: pw.Column(
        crossAxisAlignment:
            isArabic ? pw.CrossAxisAlignment.end : pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.black,
            ),
          ),
          if (subtitle != null) ...[
            pw.SizedBox(height: 1),
            pw.Text(
              subtitle,
              style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildFinancialRecapBanner({
    required double grossRevenue,
    required double expenses,
    required double netProfit,
    required double receivables,
    required bool isAr,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.blue50,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColors.blue300),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        children: [
          _recapItem(
            label: isAr ? 'إجمالي الدخل' : 'Gross Revenue',
            val: '\$${grossRevenue.toStringAsFixed(2)}',
            color: PdfColors.blue900,
          ),
          _recapItem(
            label: isAr ? 'المصروفات التشغيلية' : 'Operating Expenses',
            val: '\$${expenses.toStringAsFixed(2)}',
            color: PdfColors.red800,
          ),
          _recapItem(
            label: isAr ? 'صافي الدخل (سود خالص)' : 'Net Operating Income',
            val: '\$${netProfit.toStringAsFixed(2)}',
            color: netProfit >= 0 ? PdfColors.green800 : PdfColors.red900,
          ),
          _recapItem(
            label: isAr ? 'الذمم المستحقة' : 'Receivables',
            val: '\$${receivables.toStringAsFixed(2)}',
            color: PdfColors.amber900,
          ),
        ],
      ),
    );
  }

  static pw.Widget _recapItem({
    required String label,
    required String val,
    required PdfColor color,
  }) {
    return pw.Column(
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          val,
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildDepartmentRevenueTable({
    required bool isAr,
    required double roomRev,
    required double diningRev,
    required double transportRev,
    required double grossRev,
  }) {
    final roomPct = grossRev > 0 ? (roomRev / grossRev) * 100 : 0.0;
    final diningPct = grossRev > 0 ? (diningRev / grossRev) * 100 : 0.0;
    final transPct = grossRev > 0 ? (transportRev / grossRev) * 100 : 0.0;

    final headers = isAr
        ? ['القسم / المصدر', 'الإيراد المحقق', 'نسبة المساهمة (%)', 'الحالة']
        : ['Department / Stream', 'Revenue', 'Contribution Share', 'Status'];

    final rows = [
      [
        isAr ? 'الإقامة والغرف الفندقية' : 'Room Accommodation',
        '\$${roomRev.toStringAsFixed(2)}',
        '${roomPct.toStringAsFixed(1)}%',
        isAr ? 'المصدر الأساسي' : 'Primary Core'
      ],
      [
        isAr ? 'المطعم وخدمة الغرف (KDS)' : 'Restaurant & Dining (KDS)',
        '\$${diningRev.toStringAsFixed(2)}',
        '${diningPct.toStringAsFixed(1)}%',
        isAr ? 'نشط' : 'Active F&B'
      ],
      [
        isAr ? 'ترانسفر المطار ونقل العتبات' : 'Airport Shuttles & Fleet',
        '\$${transportRev.toStringAsFixed(2)}',
        '${transPct.toStringAsFixed(1)}%',
        isAr ? 'خدمة الزوار' : 'Pilgrim Logistics'
      ],
      [
        isAr ? 'الإجمالي الكلي' : 'Total Gross Revenue',
        '\$${grossRev.toStringAsFixed(2)}',
        '100.0%',
        isAr ? 'مطابق' : 'Balanced'
      ],
    ];

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: rows,
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      headerStyle: pw.TextStyle(
        fontSize: 8.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
      cellStyle: const pw.TextStyle(fontSize: 8),
      cellAlignment: pw.Alignment.center,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    );
  }

  static pw.Widget _buildInventoryGrid(HotelProvider provider, bool isAr) {
    return pw.Row(
      children: [
        pw.Expanded(
          child: _statusBox(
            label: isAr ? 'الغرف المتاحة' : 'Available',
            count: provider.availableRoomsCount,
            color: PdfColors.green700,
          ),
        ),
        pw.SizedBox(width: 6),
        pw.Expanded(
          child: _statusBox(
            label: isAr ? 'الغرف المشغولة' : 'Occupied',
            count: provider.occupiedRoomsCount,
            color: PdfColors.red700,
          ),
        ),
        pw.SizedBox(width: 6),
        pw.Expanded(
          child: _statusBox(
            label: isAr ? 'الغرف المحجوزة' : 'Reserved',
            count: provider.reservedRoomsCount,
            color: PdfColors.blue700,
          ),
        ),
        pw.SizedBox(width: 6),
        pw.Expanded(
          child: _statusBox(
            label: isAr ? 'قيد التنظيف' : 'In Cleaning',
            count: provider.cleaningRoomsCount,
            color: PdfColors.amber800,
          ),
        ),
      ],
    );
  }

  static pw.Widget _statusBox({
    required String label,
    required int count,
    required PdfColor color,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: color, width: 1),
      ),
      child: pw.Column(
        children: [
          pw.Text(
            '$count',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
          pw.Text(
            label,
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildExpensesCategorySummary(HotelProvider provider, bool isAr) {
    final expenses = provider.expenses;
    final total = provider.totalAllExpenses;

    final categories = ExpenseCategory.values.map((cat) {
      final catTotal = expenses
          .where((e) => e.category == cat)
          .fold(0.0, (sum, e) => sum + e.amount);
      final pct = total > 0 ? (catTotal / total) * 100 : 0.0;
      return [
        cat.localizedLabel(isAr ? 'ar' : 'en'),
        '\$${catTotal.toStringAsFixed(2)}',
        '${pct.toStringAsFixed(1)}%',
      ];
    }).toList();

    final headers = isAr
        ? ['بند المصروف', 'المبلغ', 'النسبة (%)']
        : ['Expense Category', 'Amount', 'Share (%)'];

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: categories,
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      headerStyle: pw.TextStyle(
        fontSize: 8.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.red800),
      cellStyle: const pw.TextStyle(fontSize: 8),
      cellAlignment: pw.Alignment.center,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
    );
  }

  static pw.Widget _buildFoliosLedgerTable(List<Folio> folios, bool isAr) {
    final headers = isAr
        ? ['رقم الفاتورة', 'الغرفة', 'النزيل', 'الإقامة', 'المطعم', 'الخصم', 'الإجمالي', 'المدفوع', 'المتبقي', 'الحالة']
        : ['Invoice #', 'Room', 'Guest Name', 'Stay', 'Dining', 'Disc.', 'Total', 'Paid', 'Balance', 'Status'];

    final data = folios.map((f) {
      return [
        f.invoiceNumber,
        f.roomNumber,
        f.guestName,
        '\$${f.roomStayTotal.toStringAsFixed(0)}',
        '\$${f.foodBeverageTotal.toStringAsFixed(0)}',
        '\$${f.effectiveDiscountAmount.toStringAsFixed(0)}',
        '\$${f.grandTotal.toStringAsFixed(0)}',
        '\$${f.paidAmount.toStringAsFixed(0)}',
        '\$${f.balanceDue.toStringAsFixed(0)}',
        f.isSettled ? (isAr ? 'مسدد' : 'Settled') : (isAr ? 'مستحق' : 'Due'),
      ];
    }).toList();

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: data,
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      headerStyle: pw.TextStyle(
        fontSize: 7.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
      cellStyle: const pw.TextStyle(fontSize: 7),
      cellAlignment: pw.Alignment.center,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
    );
  }

  static pw.Widget _buildShiftAuditsTable(List<AccountingAudit> audits, bool isAr) {
    final headers = isAr
        ? ['رمز الوردية', 'النوع', 'الكاشير', 'الافتتاحي', 'المقبوض نقداً', 'المصروفات', 'المتوقع', 'الفعلي', 'الفارق', 'التطابق']
        : ['Shift ID', 'Type', 'Cashier', 'Opening', 'Cash In', 'Expenses', 'Expected', 'Actual', 'Variance', 'Status'];

    final data = audits.map((a) {
      final shiftTypeLabel = isAr
          ? (a.shiftType == ShiftType.morning
              ? 'صباحي'
              : a.shiftType == ShiftType.evening
                  ? 'مسائي'
                  : 'ليلي')
          : a.shiftType.name.toUpperCase();

      return [
        a.shiftId,
        shiftTypeLabel,
        a.cashierName,
        '\$${a.openingCash.toStringAsFixed(0)}',
        '\$${a.cashCollected.toStringAsFixed(0)}',
        '\$${a.expenses.toStringAsFixed(0)}',
        '\$${a.expectedCash.toStringAsFixed(0)}',
        '\$${(a.actualCashCount ?? a.expectedCash).toStringAsFixed(0)}',
        '\$${a.discrepancy.toStringAsFixed(0)}',
        a.status == AuditStatus.reconciled ? (isAr ? 'مطابق' : 'Balanced') : (isAr ? 'مغلق' : 'Closed'),
      ];
    }).toList();

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: data,
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      headerStyle: pw.TextStyle(
        fontSize: 7.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.indigo800),
      cellStyle: const pw.TextStyle(fontSize: 7),
      cellAlignment: pw.Alignment.center,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
    );
  }

  static pw.Widget _buildExpensesLedgerTable(List<ExpenseItem> expenses, bool isAr) {
    final headers = isAr
        ? ['رقم السند', 'البيان والتفاصيل', 'البند', 'المبلغ', 'طريقة الدفع', 'المسؤول', 'التاريخ']
        : ['Receipt #', 'Expense Title', 'Category', 'Amount', 'Method', 'Recorded By', 'Date'];

    final data = expenses.map((e) {
      return [
        e.receiptNumber ?? '-',
        e.localizedTitle(isAr ? 'ar' : 'en'),
        e.category.localizedLabel(isAr ? 'ar' : 'en'),
        '\$${e.amount.toStringAsFixed(2)}',
        e.paymentMethod.localizedLabel(isAr ? 'ar' : 'en'),
        e.recordedBy,
        DateFormat('MM-dd HH:mm').format(e.timestamp),
      ];
    }).toList();

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: data,
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      headerStyle: pw.TextStyle(
        fontSize: 7.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.red800),
      cellStyle: const pw.TextStyle(fontSize: 7),
      cellAlignment: pw.Alignment.center,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
    );
  }

  // ===========================================================================
  // SIGN-OFF BLOCKS (EXECUTIVE & DUAL AUDITOR)
  // ===========================================================================
  static pw.Widget _buildExecutiveSignOff(PdfReportOptions options, bool isAr) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Column(
          crossAxisAlignment:
              isAr ? pw.CrossAxisAlignment.end : pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              isAr ? 'اعتماد ومصادقة المالك / المدير العام:' : 'Executive Owner / General Manager Approval:',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 18),
            pw.Container(
              width: 180,
              decoration: const pw.BoxDecoration(
                border: pw.Border(top: pw.BorderSide(color: PdfColors.black, width: 1)),
              ),
              padding: const pw.EdgeInsets.only(top: 4),
              child: pw.Text(
                '${options.generatedByName} (${options.generatedByRole})',
                style: const pw.TextStyle(fontSize: 8.5),
              ),
            ),
          ],
        ),
        pw.Container(
          width: 90,
          height: 60,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.blue800, width: 1.5),
            borderRadius: pw.BorderRadius.circular(6),
          ),
          alignment: pw.Alignment.center,
          child: pw.Text(
            isAr ? 'ختم التدقيق المالي\nالمعتمد' : 'OFFICIAL\nHOTEL SEAL',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blue800,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildDualSignOff(PdfReportOptions options, bool isAr) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        // Prepared by
        pw.Column(
          crossAxisAlignment:
              isAr ? pw.CrossAxisAlignment.end : pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              isAr ? 'إعداد المحاسب / مسؤول الوردية:' : 'Prepared by (Accountant / Shift Lead):',
              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 16),
            pw.Container(
              width: 150,
              decoration: const pw.BoxDecoration(
                border: pw.Border(top: pw.BorderSide(color: PdfColors.black, width: 0.8)),
              ),
              padding: const pw.EdgeInsets.only(top: 2),
              child: pw.Text(
                'Mustafa Al-Bayati (Accounts Lead)',
                style: const pw.TextStyle(fontSize: 8),
              ),
            ),
          ],
        ),

        // Approved by General Manager
        pw.Column(
          crossAxisAlignment:
              isAr ? pw.CrossAxisAlignment.end : pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              isAr ? 'مصادقة واعتماد المدير العام:' : 'Audited & Approved by (General Manager):',
              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 16),
            pw.Container(
              width: 150,
              decoration: const pw.BoxDecoration(
                border: pw.Border(top: pw.BorderSide(color: PdfColors.black, width: 0.8)),
              ),
              padding: const pw.EdgeInsets.only(top: 2),
              child: pw.Text(
                'Sayyid Murtadha Al-Husseini (GM)',
                style: const pw.TextStyle(fontSize: 8),
              ),
            ),
          ],
        ),

        // Official Stamp
        pw.Container(
          width: 80,
          height: 55,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.blue900, width: 1.2),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          alignment: pw.Alignment.center,
          child: pw.Text(
            isAr ? 'ختم الإدارة\nالمالية' : 'AUDIT SEAL\nKARBALA',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 7,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blue900,
            ),
          ),
        ),
      ],
    );
  }
}
