import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/cost_calc.dart';
import '../core/money.dart';
import '../data/cost_repository.dart';
import '../l10n/l10n_ext.dart';
import '../models/models.dart';
import '../state/cafe_store.dart';
import '../theme/cafe_theme.dart';
import '../widgets/cafe_dialogs.dart';
import '../widgets/tawla_ui.dart';
import 'admin_costs_dialogs.dart';

/// Admin → Materials & Costs: the owner's materials with their purchase price, and the
/// Cost Calculator that prices one dish's recipe. Owner-only; the server refuses these rows
/// to cashier and waiter sessions.
class AdminCostsScreen extends StatefulWidget {
  const AdminCostsScreen({super.key, this.repository});

  /// Where materials and recipes are read and saved; the café's server when null. Tests pass a fake.
  final CostRepository? repository;

  @override
  State<AdminCostsScreen> createState() => _AdminCostsScreenState();
}

class _AdminCostsScreenState extends State<AdminCostsScreen> {
  late final CostRepository repo = widget.repository ?? CostRepository(context.read<CafeStore>().db);
  List<CostMaterial> materials = const [];
  List<CostRecipeLine> lines = const [];
  bool loading = true;
  String? loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await repo.load();
    if (!mounted) return;
    setState(() {
      loading = false;
      loadError = result.error;
      if (result.error == null) {
        materials = result.materials;
        lines = result.lines;
      }
    });
  }

  /// Runs a write, reloads on success, and shows the outcome. True when it worked.
  Future<bool> _run(Future<String?> Function() write) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final error = await write();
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
    if (loading) return const Center(child: CircularProgressIndicator());
    final error = loadError;
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.errorText(error), textAlign: TextAlign.center),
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
    return DefaultTabController(
      length: 2,
      initialIndex: 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [Tab(text: l10n.costsTabMaterials), Tab(text: l10n.costsTabCalculator)],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: TabBarView(
                children: [
                  _MaterialsTab(
                    materials: materials,
                    onSave: (material) => _run(() => repo.saveMaterial(material)),
                    onDelete: (material) => _run(() => repo.deleteMaterial(material.id)),
                  ),
                  _CalculatorTab(
                    materials: materials,
                    lines: lines,
                    onSaveLine: (line) => _run(() => repo.saveLine(line)),
                    onDeleteLine: (line) => _run(() => repo.deleteLine(line.id)),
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

final _qtyFormat = NumberFormat('#,##0.###', 'en');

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

/// "1.880 LYD" or "1.880 – 2.000 LYD" when the range is wide.
String _range(CafeMoney money, double low, double high) {
  if ((high - low).abs() < 0.0005) return money.format(low);
  return '${money.amount(low)} – ${money.format(high)}';
}

class _MaterialsTab extends StatelessWidget {
  const _MaterialsTab({required this.materials, required this.onSave, required this.onDelete});

  final List<CostMaterial> materials;
  final Future<bool> Function(CostMaterial material) onSave;
  final Future<bool> Function(CostMaterial material) onDelete;

  Future<void> _edit(BuildContext context, [CostMaterial? material]) async {
    final saved = await showCostMaterialDialog(context, material: material, onSave: onSave);
    if (saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.costsSaved)));
    }
  }

  Future<void> _delete(BuildContext context, CostMaterial material) async {
    final l10n = context.l10n;
    final ok = await showCafeConfirmDialog(
      context,
      title: l10n.costsDeleteMaterialTitle,
      message: l10n.costsDeleteMaterialConfirm(material.name),
    );
    if (ok) await onDelete(material);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = context.watch<CafeStore>().currency;
    return ListView(
      children: [
        Text(l10n.costsMaterialsHelp, style: const TextStyle(color: TawlaTokens.muted, fontSize: 14)),
        const SizedBox(height: 14),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            onPressed: () => _edit(context),
            icon: const Icon(Icons.add),
            label: Text(l10n.costsAddMaterial),
          ),
        ),
        const SizedBox(height: 16),
        TawlaPanel(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
          child: materials.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(l10n.costsNoMaterials, style: const TextStyle(color: TawlaTokens.muted)),
                )
              : Column(
                  children: [
                    for (final material in materials)
                      _MaterialRow(
                        key: ValueKey(material.id),
                        material: material,
                        money: money,
                        onEdit: () => _edit(context, material),
                        onDelete: () => _delete(context, material),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _MaterialRow extends StatelessWidget {
  const _MaterialRow({super.key, required this.material, required this.money, required this.onEdit, required this.onDelete});

  final CostMaterial material;
  final CafeMoney money;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final price = material.unitPrice;
    final purchase = material.purchase;
    return InkWell(
      onTap: onEdit,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TawlaTokens.rowLine))),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(material.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: CafeColors.ink)),
                  if (purchase != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${_qtyFormat.format(purchase.packCount)} × ${formatCostQty(context, purchase.packSize, purchase.packUnit)}'
                      ' = ${money.format(purchase.totalPaid)}',
                      style: const TextStyle(color: TawlaTokens.muted, fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (price == null)
              StatusBadge(l10n.costsNoPrice, tone: BadgeTone.amber)
            else
              Text(
                l10n.costsPerUnit(money.format(price), costUnitLabel(context, material.priceUnit)),
                style: const TextStyle(fontWeight: FontWeight.w700, color: CafeColors.ink),
              ),
            IconButton(tooltip: l10n.commonEdit, onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: l10n.commonDelete, onPressed: onDelete, icon: const Icon(Icons.delete_outline)),
          ],
        ),
      ),
    );
  }
}

class _CalculatorTab extends StatefulWidget {
  const _CalculatorTab({required this.materials, required this.lines, required this.onSaveLine, required this.onDeleteLine});

  final List<CostMaterial> materials;
  final List<CostRecipeLine> lines;
  final Future<bool> Function(CostRecipeLine line) onSaveLine;
  final Future<bool> Function(CostRecipeLine line) onDeleteLine;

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
    final used = recipe.map((item) => item.materialId).toSet();
    final choices = line != null ? widget.materials : widget.materials.where((m) => !used.contains(m.id)).toList();
    if (widget.materials.isEmpty || choices.isEmpty) {
      messenger.showSnackBar(SnackBar(
        content: Text(widget.materials.isEmpty ? l10n.costsNeedMaterialsFirst : l10n.costsAllMaterialsUsed),
      ));
      return;
    }
    await showCostLineDialog(context, dishId: dish.id, materials: choices, line: line, onSave: widget.onSaveLine);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = context.watch<CafeStore>();
    final dishes = _dishes(store);
    if (dishes.isEmpty) return Center(child: Text(l10n.costsNoDishes));
    final dish = dishes.firstWhere((item) => item.id == dishId, orElse: () => dishes.first);
    final recipe = widget.lines.where((line) => line.menuItemId == dish.id).toList();
    final byId = {for (final material in widget.materials) material.id: material};
    final result = calculateItemCost(sellingPrice: dish.price, recipe: recipe, materials: byId);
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
      onRemove: widget.onDeleteLine,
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
        ? Text(_range(money, item.low ?? 0, item.high ?? 0), style: const TextStyle(fontWeight: FontWeight.w700, color: CafeColors.ink))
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
    final left = _range(money, result.leftLow, result.leftHigh);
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
          row(l10n.costsMaterialCost, _range(money, result.low, result.high)),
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
          const SizedBox(height: 12),
          Text(l10n.costsPriceBasis, style: const TextStyle(color: TawlaTokens.muted, fontSize: 12)),
        ],
      ),
    );
  }
}
