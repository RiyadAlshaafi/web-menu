import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/money.dart';
import '../core/profit_report.dart';
import '../data/profit_sales_source.dart';
import '../l10n/l10n_ext.dart';
import '../state/cafe_store.dart';
import '../theme/cafe_theme.dart';
import '../widgets/cafe_date_picker.dart';
import '../widgets/tawla_ui.dart';
import 'admin_costs_screen.dart';
import 'admin_costs_wages_panel.dart';

/// The longest Profit report, in months.
const maxProfitMonths = 12;

/// Materials & Costs → Profit report: month by month, sales less material costs at the price of
/// the time, till expenses the owner counts, and monthly costs; then each dish's share.
class CostsReportTab extends StatefulWidget {
  const CostsReportTab({super.key, required this.view});

  final CostsView view;

  @override
  State<CostsReportTab> createState() => _CostsReportTabState();
}

class _CostsReportTabState extends State<CostsReportTab> {
  late DateTime thisMonth = monthOf(widget.view.today);
  late DateTime from = DateTime(thisMonth.year, 1);
  late DateTime to = thisMonth;
  ProfitReport? report;
  String? error;
  bool loading = true;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CostsReportTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.view.data, widget.view.data)) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final store = context.read<CafeStore>();
    final view = widget.view;
    final names = {for (final item in store.menuItems) item.id: item.displayName(store.locale)};
    setState(() {
      loading = true;
      error = null;
    });
    final result = await loadProfitReport(
      sales: view.sales,
      from: from,
      to: to,
      today: view.today,
      materials: view.materials,
      lines: view.lines,
      prices: view.prices,
      fixedCosts: view.data.fixedCosts,
      excludedExpenseKeys: view.data.settings.excludedFor(store.expenseCategories),
      wages: view.data.settings.wages,
      nameOf: (dish) => names[dish.id] ?? dish.name,
    );
    if (!mounted || request != _request) return;
    setState(() {
      loading = false;
      report = result.report;
      error = result.error;
    });
  }

  int _monthsApart(DateTime a, DateTime b) => (b.year - a.year) * 12 + b.month - a.month;

  Future<void> _pick({required bool start}) async {
    final picked = await showCafeMonthPicker(context: context, value: start ? from : to, firstMonth: DateTime(2020), lastMonth: thisMonth);
    if (picked == null || !mounted) return;
    final month = monthOf(picked);
    setState(() {
      if (start) {
        from = month;
        if (to.isBefore(from) || _monthsApart(from, to) >= maxProfitMonths) {
          final end = DateTime(from.year, from.month + maxProfitMonths - 1);
          to = end.isAfter(thisMonth) ? thisMonth : end;
        }
      } else {
        to = month;
        if (from.isAfter(to) || _monthsApart(from, to) >= maxProfitMonths) {
          from = DateTime(to.year, to.month - maxProfitMonths + 1);
        }
      }
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = context.watch<CafeStore>().currency;
    final shown = report;
    return ListView(
      children: [
        Text(l10n.costsReportHelp, style: const TextStyle(color: TawlaTokens.muted, fontSize: 14)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l10n.costsReportFrom, style: const TextStyle(fontWeight: FontWeight.w700)),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: Text(formatCostMonth(context, from)),
              onPressed: loading ? null : () => _pick(start: true),
            ),
            Text(l10n.costsReportTo, style: const TextStyle(fontWeight: FontWeight.w700)),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: Text(formatCostMonth(context, to)),
              onPressed: loading ? null : () => _pick(start: false),
            ),
            IconButton(tooltip: l10n.costsReportRefresh, onPressed: loading ? null : _load, icon: const Icon(Icons.refresh)),
          ],
        ),
        const SizedBox(height: 16),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (error != null || shown == null)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(l10n.costsReportFailed, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _load, child: Text(l10n.guestRetry)),
              ],
            ),
          )
        else ...[
          _Summary(total: shown.total, money: money),
          const SizedBox(height: 10),
          Text(l10n.costsReportBasis, style: const TextStyle(color: TawlaTokens.muted, fontSize: 13)),
          const SizedBox(height: 6),
          Text(
            switch (widget.view.data.settings.wages) {
              final wages? => l10n.costsReportWages(wageSourceLabel(context, wages.source)),
              null => l10n.costsReportWagesNotChosen,
            },
            key: const ValueKey('profit-wage-source'),
            style: const TextStyle(color: TawlaTokens.muted, fontSize: 13),
          ),
          const SizedBox(height: 20),
          PanelTitle(l10n.costsReportByMonth),
          const SizedBox(height: 8),
          _MonthsTable(report: shown, money: money),
          const SizedBox(height: 24),
          PanelTitle(l10n.costsReportByItem),
          const SizedBox(height: 8),
          if (shown.items.isEmpty)
            Text(l10n.costsReportNoSales, style: const TextStyle(color: TawlaTokens.muted))
          else
            _ItemsTable(items: shown.items, money: money),
          const SizedBox(height: 16),
          _Notes(report: shown, money: money, partMonth: !to.isBefore(thisMonth)),
        ],
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.total, required this.money});

  final ProfitTotals total;
  final CafeMoney money;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cards = [
      FigureCard(label: l10n.costsReportSales, value: money.format(total.sales)),
      FigureCard(label: l10n.costsReportMaterials, value: money.format(total.materials)),
      FigureCard(label: l10n.costsReportTillCosts, value: money.format(total.tillCosts)),
      FigureCard(label: l10n.costsReportFixedCosts, value: money.format(total.fixedCosts)),
      FigureCard(
        label: l10n.costsReportProfitEstimate,
        value: money.format(total.left),
        valueColor: total.left < 0 ? CafeColors.alert : null,
        dark: total.left >= 0,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000 ? 5 : (constraints.maxWidth >= 600 ? 3 : 2);
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final card in cards) SizedBox(width: width, child: card)],
        );
      },
    );
  }
}

/// A table that scrolls sideways when the window is narrow.
class _Table extends StatelessWidget {
  const _Table({required this.columns, required this.rows});

  final List<String> columns;
  final List<DataRow> rows;

  @override
  Widget build(BuildContext context) {
    return TawlaPanel(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 40,
          dataRowMinHeight: 40,
          dataRowMaxHeight: 52,
          columnSpacing: 22,
          columns: [for (var i = 0; i < columns.length; i++) DataColumn(label: TableHead(columns[i]), numeric: i > 0)],
          rows: rows,
        ),
      ),
    );
  }
}

DataCell _cell(String text, {bool bold = false, Color? color}) => DataCell(
  Text(
    text,
    style: TextStyle(
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      color: color ?? CafeColors.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  ),
);

class _MonthsTable extends StatelessWidget {
  const _MonthsTable({required this.report, required this.money});

  final ProfitReport report;
  final CafeMoney money;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    DataRow row(String label, ProfitTotals totals, {bool bold = false}) {
      final breakEven = totals.breakEvenItems;
      return DataRow(
        color: bold ? WidgetStatePropertyAll(CafeSurfaces.of(context).cardSurface) : null,
        cells: [
          _cell(label, bold: bold),
          _cell(money.amount(totals.sales), bold: bold),
          _cell(money.amount(totals.materials), bold: bold),
          _cell(money.amount(totals.tillCosts), bold: bold),
          _cell(money.amount(totals.fixedCosts), bold: bold),
          _cell(money.amount(totals.left), bold: true, color: totals.left < 0 ? CafeColors.alert : null),
          _cell('${totals.itemsSold}', bold: bold),
          _cell(breakEven == null ? '—' : '$breakEven', bold: bold),
        ],
      );
    }

    final rows = [
      for (final month in report.months) row(formatCostMonth(context, month.from), month),
    ];
    rows.add(row(l10n.costsReportTotal, report.total, bold: true));
    return _Table(
      columns: [
        l10n.costsReportMonth,
        l10n.costsReportSales,
        l10n.costsReportMaterials,
        l10n.costsReportTillCosts,
        l10n.costsReportFixedCosts,
        l10n.costsReportLeft,
        l10n.costsReportItemsSold,
        l10n.costsReportBreakEven,
      ],
      rows: rows,
    );
  }
}

class _ItemsTable extends StatelessWidget {
  const _ItemsTable({required this.items, required this.money});

  final List<ProfitItem> items;
  final CafeMoney money;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _Table(
      columns: [
        l10n.costsReportItem,
        l10n.costsReportSold,
        l10n.costsReportPriceEach,
        l10n.costsReportMaterialEach,
        l10n.costsReportShareEach,
        l10n.costsReportFullCostEach,
        l10n.costsReportLeftEach,
        l10n.costsReportLeftTotal,
      ],
      rows: [
        for (final item in items)
          DataRow(
            cells: [
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: CafeColors.ink),
                    ),
                    if (!item.complete) ...[
                      const SizedBox(width: 6),
                      Tooltip(
                        message: item.noRecipe ? l10n.costsGapNoRecipe : l10n.costsReportIncompleteRecipe,
                        child: const Icon(Icons.error_outline, size: 16, color: CafeColors.alert),
                      ),
                    ],
                  ],
                ),
              ),
              _cell('${item.sold}'),
              _cell(money.amount(item.priceEach)),
              _cell(costRangeAmount(money, item.lowEach, item.highEach)),
              _cell(money.amount(item.overheadEach)),
              _cell(money.amount(item.fullCostEach)),
              _cell(money.amount(item.leftEach), color: item.leftEach < 0 ? CafeColors.alert : null),
              _cell(money.amount(item.left), bold: true, color: item.left < 0 ? CafeColors.alert : null),
            ],
          ),
      ],
    );
  }
}

/// "1.880" or "1.880 – 2.000" when the material cost changed over the range.
String costRangeAmount(CafeMoney money, double low, double high) {
  if ((high - low).abs() < 0.0005) return money.amount(low);
  return '${money.amount(low)} – ${money.amount(high)}';
}

class _Notes extends StatelessWidget {
  const _Notes({required this.report, required this.money, required this.partMonth});

  final ProfitReport report;
  final CafeMoney money;
  final bool partMonth;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final noRecipe = [
      for (final item in report.items)
        if (item.noRecipe) item.name,
    ];
    final incomplete = [
      for (final item in report.items)
        if (!item.complete && !item.noRecipe) item.name,
    ];
    final comma = Localizations.localeOf(context).languageCode == 'ar' ? '، ' : ', ';
    final notes = [
      if (report.coverage < 0.9995) l10n.costsReportCoverage('${(report.coverage * 100).toStringAsFixed(0)}%'),
      if (noRecipe.isNotEmpty) l10n.costsReportNoRecipe(noRecipe.join(comma)),
      if (incomplete.isNotEmpty) l10n.costsReportIncomplete(incomplete.join(comma)),
      if (report.estimatedMaterials.isNotEmpty) l10n.costsReportEstimated(report.estimatedMaterials.join(comma)),
      if (report.unsharedOverhead > 0.0005) l10n.costsReportUnshared(money.format(report.unsharedOverhead)),
      if (partMonth) l10n.costsReportPartMonth,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final note in notes)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, size: 16, color: TawlaTokens.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(note, style: const TextStyle(color: TawlaTokens.muted, fontSize: 13)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
