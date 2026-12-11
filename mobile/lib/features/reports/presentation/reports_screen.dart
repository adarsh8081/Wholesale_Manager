import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../backup/data/backup_service.dart';
import '../data/report_service.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.month;
  int _tabIndex = 0;

  Future<void> _exportCsv(ReportData data) async {
    final rows = <List<dynamic>>[];
    String name;
    switch (_tabIndex) {
      case 0:
        name = 'sales_report.csv';
        rows.add([
          'Bill No',
          'Date',
          'Net Sales (INR)',
          'Tax (INR)',
          'Total (INR)',
        ]);
        for (final b in data.bills) {
          rows.add([
            b.billNo,
            AppDates.formatIsoDate(AppDates.fromEpochMs(b.billDate)),
            Money(b.subtotalPaise - b.discountPaise).toPlainString(),
            Money(b.taxPaise).toPlainString(),
            Money(b.totalPaise).toPlainString(),
          ]);
        }
      case 1:
        name = 'top_products_report.csv';
        rows.add([
          'Product',
          'Unit',
          'Quantity',
          'Sales (INR)',
          'Profit (INR)',
        ]);
        for (final prod in data.topProducts) {
          rows.add([
            prod.productName,
            prod.unit,
            Qty(prod.qtyMilli).format(),
            Money(prod.salesPaise).toPlainString(),
            Money(prod.profitPaise).toPlainString(),
          ]);
        }
      case 2:
        name = 'top_customers_report.csv';
        rows.add(['Customer', 'Bills', 'Sales (INR)']);
        for (final c in data.topCustomers) {
          rows.add([
            c.customerName,
            c.billCount,
            Money(c.salesPaise).toPlainString(),
          ]);
        }
      default:
        name = 'brand_sales_report.csv';
        rows.add(['Brand', 'Sales (INR)']);
        for (final br in data.brandSales) {
          rows.add([br.brand, Money(br.salesPaise).toPlainString()]);
        }
    }

    final csvText = BackupService.encodeCsv(rows);
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, name));
    await file.writeAsString(csvText);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Wholesale Manager Report'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final service = ref.watch(reportServiceProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.reports)),
      body: FutureBuilder<ReportData>(
        future: service.generate(_period),
        builder: (context, snap) {
          final data = snap.data;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppTheme.space12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final entry in const [
                          (ReportPeriod.today, 'Today'),
                          (ReportPeriod.week, 'Week'),
                          (ReportPeriod.month, 'Month'),
                          (ReportPeriod.fy, 'FY'),
                        ])
                          ChoiceChip(
                            label: Text(entry.$2),
                            selected: _period == entry.$1,
                            onSelected: (_) =>
                                setState(() => _period = entry.$1),
                          ),
                      ],
                    ),
                    if (data != null)
                      IconButton(
                        icon: const Icon(Icons.download_outlined),
                        tooltip: 'Export CSV',
                        onPressed: () => _exportCsv(data),
                      ),
                  ],
                ),
              ),
              if (data == null)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.space12,
                    ),
                    children: [
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: AppTheme.space8,
                        mainAxisSpacing: AppTheme.space8,
                        childAspectRatio: 1.55,
                        children: [
                          MetricCard(
                            label: 'Net sales',
                            value: Money(data.netSalesPaise).format(),
                            icon: Icons.point_of_sale,
                          ),
                          MetricCard(
                            label: 'Cost of goods',
                            value: Money(data.costOfGoodsPaise).format(),
                            icon: Icons.shopping_cart_outlined,
                            accentColor: Colors.blueGrey,
                          ),
                          MetricCard(
                            label: 'Gross profit',
                            value: Money(data.grossProfitPaise).format(),
                            icon: Icons.trending_up,
                            accentColor: data.grossProfitPaise >= 0
                                ? AppTheme.success
                                : AppTheme.danger,
                          ),
                          MetricCard(
                            label: 'Stock value',
                            value: Money(data.stockValuationPaise).format(),
                            icon: Icons.inventory_2_outlined,
                          ),
                        ],
                      ),
                      if (data.dailySeries.isNotEmpty) ...[
                        const SizedBox(height: AppTheme.space16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppTheme.space16),
                            child: SizedBox(
                              height: 180,
                              child: BarChart(
                                BarChartData(
                                  borderData: FlBorderData(show: false),
                                  titlesData: const FlTitlesData(
                                    topTitles: AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                    rightTitles: AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                  ),
                                  barGroups: [
                                    for (
                                      var i = 0;
                                      i < data.dailySeries.length;
                                      i++
                                    )
                                      BarChartGroupData(
                                        x: i,
                                        barRods: [
                                          BarChartRodData(
                                            toY:
                                                data.dailySeries[i].totalPaise /
                                                100,
                                            color: AppTheme.primary,
                                            width: 14,
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppTheme.space12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final tab in const [
                              (0, 'Sales'),
                              (1, 'Top products'),
                              (2, 'Top customers'),
                              (3, 'Brands'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(tab.$2),
                                  selected: _tabIndex == tab.$1,
                                  onSelected: (_) =>
                                      setState(() => _tabIndex = tab.$1),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTheme.space8),
                      ..._buildTabRows(data),
                      const SizedBox(height: AppTheme.space24),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildTabRows(ReportData data) {
    if (_tabIndex == 0) {
      if (data.bills.isEmpty) {
        return const [
          EmptyStateWidget(
            icon: Icons.bar_chart,
            title: 'No sales in this period',
          ),
        ];
      }
      return data.bills
          .map(
            (b) => Card(
              margin: const EdgeInsets.only(bottom: AppTheme.space8),
              child: ListTile(
                title: Text(b.billNo),
                subtitle: Text(AppDates.formatDisplayEpoch(b.billDate)),
                trailing: Text(
                  Money(b.totalPaise).format(),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          )
          .toList();
    }
    if (_tabIndex == 1) {
      return data.topProducts
          .map(
            (p) => Card(
              margin: const EdgeInsets.only(bottom: AppTheme.space8),
              child: ListTile(
                title: Text(p.productName),
                subtitle: Text(
                  '${Qty(p.qtyMilli).format(unit: p.unit)} · Profit: ${Money(p.profitPaise).format()}',
                ),
                trailing: Text(
                  Money(p.salesPaise).format(),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          )
          .toList();
    }
    if (_tabIndex == 2) {
      return data.topCustomers
          .map(
            (c) => Card(
              margin: const EdgeInsets.only(bottom: AppTheme.space8),
              child: ListTile(
                title: Text(c.customerName),
                subtitle: Text('${c.billCount} bills'),
                trailing: Text(
                  Money(c.salesPaise).format(),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          )
          .toList();
    }
    return data.brandSales
        .map(
          (b) => Card(
            margin: const EdgeInsets.only(bottom: AppTheme.space8),
            child: ListTile(
              title: Text(b.brand),
              trailing: Text(
                Money(b.salesPaise).format(),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        )
        .toList();
  }
}
