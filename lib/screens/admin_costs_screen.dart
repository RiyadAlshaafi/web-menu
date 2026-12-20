import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/cost_calc.dart';
import '../core/material_stock.dart';
import '../core/money.dart';
import '../core/sales_report.dart' show tripoliDay;
import '../data/cost_repository.dart';
import '../data/error_codes.dart';
import '../data/profit_sales_source.dart';
import '../features/app_feature.dart';
import '../l10n/l10n_ext.dart';
import '../models/models.dart';
import '../state/cafe_store.dart';
import '../theme/cafe_theme.dart';
import '../widgets/tawla_ui.dart';
import 'admin_costs_dialogs.dart';
import 'admin_costs_fixed_tab.dart';
import 'admin_costs_materials_tab.dart';
import 'admin_costs_report_tab.dart';
import 'admin_stock_screen.dart';

/// Admin → Stock & Costs: the owner's materials with their stock and dated purchases, the
/// dishes counted one by one, the Cost Calculator that prices one dish's recipe, monthly costs
/// paid outside the till, and the Profit report. Owner-only; the server refuses these rows to
/// cashier and waiter sessions. With the Cost Calculator off it is the Dishes list alone; with
/// dish Stock off there is no Dishes tab.
class AdminCostsScreen extends StatefulWidget {
  const AdminCostsScreen({super.key, this.repository, this.sales, this.today, this.initialTab});

  /// The Dishes tab opens first for [dishesTab]; otherwise the Cost Calculator.
  static const dishesTab = 'dishes';

  /// Where cost rows are read and saved; the café's server (or this PC offline) when null.
  /// Tests pass a fake.
  final CostRepository? repository;

  /// Where the Profit report reads sales; the café's database when null. Tests pass a fake.
  final ProfitSalesSource? sales;

  /// Today's Tripoli date; the real one when null. Tests pass a fixed day.
  final DateTime? today;

  /// Which tab opens first: [dishesTab], or null for the Cost Calculator.
  final String? initialTab;

  @override
  State<AdminCostsScreen> createState() => _AdminCostsScreenState();
}

/// One load of the owner's cost rows, and how the tabs save: [run] writes, reloads on success
/// and shows any error. True when it worked.
class CostsView {
  const CostsView({
    required this.data,
    required this.prices,
    required this.today,
    required this.run,
    required this.sales,
    required this.loadMoves,
  });

  final CostData data;
  final CostPriceBook prices;
  final DateTime today;
  final ProfitSalesSource sales;
  final Future<bool> Function(Future<String?> Function(CostRepository repo) write) run;

  /// One material's latest stock changes, newest first.
  final Future<({List<CostStockMove> moves, String? error})> Function(String materialId) loadMoves;

  List<CostMaterial> get materials => data.materials;
  List<CostRecipeLine> get lines => data.lines;
}

class _AdminCostsScreenState extends State<AdminCostsScreen> {
  late final CostRepository repo = widget.repository ?? CostRepository(context.read<CafeStore>().db);
  late final ProfitSalesSource sales = widget.sales ?? ProfitSalesSource(context.read<CafeStore>().db);
  CostData? data;
  bool loading = true;
  String? loadError;

  /// With the Cost Calculator off there is nothing to load: only the Dishes list shows.
  bool get _costsOn => context.read<CafeStore>().features.allows(AppFeature.costCalculator);

  @override
  void initState() {
    super.initState();
    if (widget.repository != null || _costsOn) {
      _load();
    } else {
      loading = false;
    }
  }

  Future<void> _load() async {
    final result = await repo.load();
    if (!mounted) return;
    setState(() {
      loading = false;
      loadError = result.error;
      if (result.error == null) data = result;
    });
  }

  /// Runs a write, reloads on success, and shows the outcome. True when it worked.
  Future<bool> _run(Future<String?> Function(CostRepository repo) write) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final error = await write(repo);
    if (!mounted) return false;
    if (error != null) {
      final text = switch (error) {
        CostRepository.duplicateName => l10n.costsDuplicateName,
        CostRepository.unitInUse => l10n.costsUnitInUse,
        _ => l10n.errorText(error),
      };
      messenger.showSnackBar(SnackBar(content: Text(text)));
      return false;
    }
    await _load();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final features = context.watch<CafeStore>().features;
    final dishes = features.allows(AppFeature.stock);
    if (widget.repository == null && !features.allows(AppFeature.costCalculator)) return const AdminStockScreen();
    if (loading) return const Center(child: CircularProgressIndicator());
    final error = loadError;
    final loaded = data;
    if (error != null || loaded == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.errorText(error ?? ErrorCodes.failed), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                setState(() => loading = true);
                _load();
              },
              child: Text(l10n.guestRetry),
            ),
          ],
        ),
      );
    }
    final view = CostsView(
      data: loaded,
      prices: CostPriceBook(loaded.purchases),
      today: widget.today ?? tripoliDay(DateTime.now()),
      run: _run,
      sales: sales,
      loadMoves: repo.loadMoves,
    );
    final opensDishes = dishes && widget.initialTab == AdminCostsScreen.dishesTab;
    return DefaultTabController(
      length: dishes ? 5 : 4,
      initialIndex: opensDishes ? 1 : (dishes ? 2 : 1),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: l10n.costsTabMaterials),
                if (dishes) Tab(text: l10n.costsTabDishes),
                Tab(text: l10n.costsTabCalculator),
                Tab(text: l10n.costsTabMonthly),
                Tab(text: l10n.costsTabReport),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: TabBarView(
                children: [
                  CostsMaterialsTab(view: view),
                  if (dishes) const AdminStockScreen(embedded: true),
                  _CalculatorTab(view: view),
                  CostsFixedTab(view: view),
                  CostsReportTab(view: view),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _qtyFormat = NumberFormat('#,##0.###', 'en');

/// A plain number: "2", "0.25".
String formatCostNumber(double value) => _qtyFormat.format(value);

/// A quantity with its unit: "18 g", "0.25 L".
String formatCostQty(BuildContext context, double value, CostUnit unit) =>
    '${_qtyFormat.format(value)} ${costUnitLabel(context, unit)}';

String costUnitLabel(BuildContext context, CostUnit unit) {
  final l10n = context.l10n;
  return switch (unit) {
    CostUnit.g => l10n.costsUnitG,
    CostUnit.kg => l10n.costsUnitKg,
    CostUnit.ml => l10n.costsUnitMl,
    CostUnit.l => l10n.costsUnitL,
    CostUnit.piece => l10n.costsUnitPiece,
  };
}

/// "Mar 5, 2026" in the app's language.
String formatCostDate(BuildContext context, DateTime day) => DateFormat.yMMMd(Localizations.localeOf(context).toString()).format(day);

/// "March 2026" in the app's language.
String formatCostMonth(BuildContext context, DateTime month) => MaterialLocalizations.of(context).formatMonthYear(month);

/// "1.880 LYD" or "1.880 – 2.000 LYD" when the range is wide.
String costRange(CafeMoney money, double low, double high) {
  if ((high - low).abs() < 0.0005) return money.format(low);
  return '${money.amount(low)} – ${money.format(high)}';
}

class _CalculatorTab extends StatefulWidget {
  const _CalculatorTab({required this.view});

  final CostsView view;

  @override
  State<_CalculatorTab> createState() => _CalculatorTabState();
}

class _CalculatorTabState extends State<_CalculatorTab> {
  String? dishId;

  List<MenuItem> _dishes(CafeStore store) => [
        for (final category in store.orderedCategories) ...store.dishesIn(category.id),
      ];

  Future<void> _editLine(MenuItem dish, List<CostRecipeLine> recipe, [CostRecipeLine? line]) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final materials = widget.view.materials;
    final used = recipe.map((item) => item.materialId).toSet();
    final choices = line != null ? materials : materials.where((m) => !used.contains(m.id)).toList();
    if (materials.isEmpty || choices.isEmpty) {
      messenger.showSnackBar(SnackBar(
        content: Text(materials.isEmpty ? l10n.costsNeedMaterialsFirst : l10n.costsAllMaterialsUsed),
      ));
      return;
    }
    await showCostLineDialog(
      context,
      dishId: dish.id,
      materials: choices,
      line: line,
      onSave: (line) => widget.view.run((repo) => repo.saveLine(line)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = context.watch<CafeStore>();
    final dishes = _dishes(store);
    if (dishes.isEmpty) return Center(child: Text(l10n.costsNoDishes));
    final dish = dishes.firstWhere((item) => item.id == dishId, orElse: () => dishes.first);
    final view = widget.view;
    final recipe = view.lines.where((line) => line.menuItemId == dish.id).toList();
    final byId = {for (final material in view.materials) material.id: material};
    final result = calculateItemCost(sellingPrice: dish.price, recipe: recipe, materials: byId, prices: view.prices, day: view.today);
    final picker = SelectBox<String>(
      value: dish.id,
      minWidth: 260,
      items: [
        for (final item in dishes) DropdownMenuItem(value: item.id, child: Text(item.displayName(store.locale))),
      ],
      onChanged: (value) => setState(() => dishId = value),
    );
    final recipePanel = _RecipePanel(
      result: result,
      money: store.currency,
      onAdd: () => _editLine(dish, recipe),
      onEdit: (line) => _editLine(dish, recipe, line),
      onRemove: (line) => view.run((repo) => repo.deleteLine(line.id)),
    );
    final summary = _SummaryPanel(result: result, money: store.currency);
    return ListView(
      children: [
        Text(l10n.costsCalculatorHelp, style: const TextStyle(color: TawlaTokens.muted, fontSize: 14)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [Text(l10n.costsPickDish, style: const TextStyle(fontWeight: FontWeight.w700)), picker],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 900) {
              return Column(children: [recipePanel, const SizedBox(height: 16), summary]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: recipePanel),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: summary),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _RecipePanel extends StatelessWidget {
  const _RecipePanel({required this.result, required this.money, required this.onAdd, required this.onEdit, required this.onRemove});

  final CostResult result;
  final CafeMoney money;
  final VoidCallback onAdd;
  final void Function(CostRecipeLine line) onEdit;
  final Future<bool> Function(CostRecipeLine line) onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TawlaPanel(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in result.lines) _lineRow(context, line),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: Text(l10n.costsAddToRecipe)),
          ),
        ],
      ),
    );
  }

  Widget _lineRow(BuildContext context, CostLineResult item) {
    final l10n = context.l10n;
    final line = item.line;
    final amount = line.amount;
    final amounts = [
      if (amount != null) l10n.costsPerServing(formatCostQty(context, amount, line.unit)),
      if (line.low != null || line.high != null)
        '(${_qtyFormat.format(line.low ?? amount ?? 0)} – ${formatCostQty(context, line.high ?? amount ?? 0, line.unit)})',
    ].join(' ');
    final cost = item.complete
        ? Text(costRange(money, item.low ?? 0, item.high ?? 0), style: const TextStyle(fontWeight: FontWeight.w700, color: CafeColors.ink))
        : StatusBadge(l10n.costsIncomplete, tone: BadgeTone.amber);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TawlaTokens.rowLine))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.material?.name ?? '—', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: CafeColors.ink)),
                if (amounts.isNotEmpty) Text(amounts, style: const TextStyle(color: TawlaTokens.muted, fontSize: 13)),
              ],
            ),
          ),
          cost,
          IconButton(tooltip: l10n.commonEdit, onPressed: item.material == null ? null : () => onEdit(line), icon: const Icon(Icons.edit_outlined)),
          IconButton(tooltip: l10n.commonRemove, onPressed: () => onRemove(line), icon: const Icon(Icons.close)),
        ],
      ),
    );
  }
}

class _SummaryPanel extends StatelessWidget {
  const _SummaryPanel({required this.result, required this.money});

  final CostResult result;
  final CafeMoney money;

  String _gapText(BuildContext context, CostLineResult line) {
    final l10n = context.l10n;
    final name = line.material?.name ?? '';
    return switch (line.gap) {
      CostGap.noPrice => l10n.costsGapNoPrice(name),
      CostGap.noAmount => l10n.costsGapNoAmount(name),
      CostGap.unitMismatch => l10n.costsGapUnitMismatch(name),
      CostGap.noMaterial || CostGap.noRecipe || null => l10n.costsGapNoMaterial,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final left = costRange(money, result.leftLow, result.leftHigh);
    final losing = result.leftLow < 0;
    Widget row(String label, String value, {Color color = CafeColors.ink}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(child: Text(label, style: const TextStyle(color: TawlaTokens.muted))),
              Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: color)),
            ],
          ),
        );
    return TawlaPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: result.complete
                ? StatusBadge(l10n.costsComplete, tone: BadgeTone.success)
                : StatusBadge(l10n.costsIncomplete, tone: BadgeTone.amber),
          ),
          const SizedBox(height: 10),
          row(l10n.costsMaterialCost, costRange(money, result.low, result.high)),
          row(l10n.costsSellingPrice, money.format(result.sellingPrice)),
          const Divider(color: TawlaTokens.hairline),
          row(l10n.costsAmountLeft, left, color: losing ? CafeColors.alert : CafeColors.ink),
          if (!result.complete) ...[
            const SizedBox(height: 12),
            Text(result.noRecipe ? l10n.costsGapNoRecipe : l10n.costsIncompleteNote, style: const TextStyle(fontWeight: FontWeight.w700)),
            for (final line in result.incompleteLines)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline, size: 16, color: CafeColors.alert),
                    const SizedBox(width: 6),
                    Expanded(child: Text(_gapText(context, line))),
                  ],
                ),
              ),
          ],
          if (result.estimated) ...[
            const SizedBox(height: 12),
            Text(l10n.costsEstimatedNote, style: const TextStyle(color: TawlaTokens.muted, fontSize: 12)),
          ],
          const SizedBox(height: 12),
          Text(l10n.costsPriceBasis, style: const TextStyle(color: TawlaTokens.muted, fontSize: 12)),
        ],
      ),
    );
  }
}
