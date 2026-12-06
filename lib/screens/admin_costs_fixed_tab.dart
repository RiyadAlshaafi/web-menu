import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/money.dart';
import '../core/profit_report.dart';
import '../data/cost_repository.dart';
import '../l10n/l10n_ext.dart';
import '../models/models.dart';
import '../state/cafe_store.dart';
import '../theme/cafe_theme.dart';
import '../widgets/cafe_date_picker.dart';
import '../widgets/cafe_dialogs.dart';
import '../widgets/tawla_ui.dart';
import 'admin_costs_screen.dart';
import 'admin_costs_wages_panel.dart';

/// Materials & Costs → Monthly costs: what the owner pays every month outside the till (rent,
/// electricity, wages, the Tawla subscription, other), and which till expense types the Profit
/// report counts.
class CostsFixedTab extends StatelessWidget {
  const CostsFixedTab({super.key, required this.view});

  final CostsView view;

  Future<void> _delete(BuildContext context, CostFixedCost cost) async {
    final l10n = context.l10n;
    final ok = await showCafeConfirmDialog(context, title: l10n.costsDeleteFixedTitle, message: l10n.costsDeleteFixedConfirm(cost.name));
    if (ok) await view.run((repo) => repo.deleteFixedCost(cost.id));
  }

  /// The legacy key an old expense row of [category]'s kind carries ('cafe' / 'withdrawal').
  static String? _legacyKey(ExpenseCategory category) => switch (category.nameEn) {
    CostSettings.withdrawalName => CostSettings.withdrawalKey,
    'Café Expense' => 'cafe',
    _ => null,
  };

  Future<void> _toggle(List<ExpenseCategory> categories, ExpenseCategory category, bool counted) {
    final excluded = {...view.data.settings.excludedFor(categories)};
    final keys = {category.id, ?_legacyKey(category)};
    if (counted) {
      excluded.removeAll(keys);
    } else {
      excluded.addAll(keys);
    }
    // Keep the wage choice: only the types left out change here.
    return view.run((repo) => repo.saveSettings(view.data.settings.copyWith(excludedExpenseKeys: () => excluded)));
  }

  Future<void> _setupStockPurchases(BuildContext context, CafeStore store) async {
    final l10n = context.l10n;
    ExpenseCategory? find() =>
        store.expenseCategories.where((category) => category.nameEn.trim().toLowerCase() == 'stock purchases').firstOrNull;

    if (find() == null) {
      final error = await store.addExpenseCategory('Stock purchases', 'مشتريات المواد');
      if (!context.mounted) return;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.errorText(error))));
        return;
      }
    }
    if (!context.mounted) return;
    final category = find();
    if (category == null) return;
    // Keep the expense category in the till. Exclude its stable id only from profit.
    await _toggle(store.expenseCategories, category, false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = context.watch<CafeStore>();
    final money = store.currency;
    final costs = view.data.fixedCosts;
    final categories = [...store.expenseCategories]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final excluded = view.data.settings.excludedFor(categories);
    final wages = view.data.settings.wages;
    return ListView(
      children: [
        Text(l10n.costsFixedHelp, style: const TextStyle(color: TawlaTokens.muted, fontSize: 14)),
        const SizedBox(height: 14),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            onPressed: () => showFixedCostDialog(context, view: view),
            icon: const Icon(Icons.add),
            label: Text(l10n.costsAddFixed),
          ),
        ),
        const SizedBox(height: 16),
        TawlaPanel(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
          child: costs.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(l10n.costsNoFixed, style: const TextStyle(color: TawlaTokens.muted)),
                )
              : Column(
                  children: [
                    for (final cost in costs)
                      _FixedRow(
                        key: ValueKey(cost.id),
                        cost: cost,
                        money: money,
                        onChange: cost.endsOn == null ? () => showFixedAmountChangeDialog(context, view: view, cost: cost) : null,
                        onEdit: () => showFixedCostDialog(context, view: view, cost: cost),
                        onDelete: () => _delete(context, cost),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 28),
        CostsWagesPanel(view: view, categories: categories),
        const SizedBox(height: 28),
        Text(
          l10n.costsTillExpensesTitle,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: CafeColors.ink),
        ),
        const SizedBox(height: 6),
        Text(l10n.costsTillExpensesHelp, style: const TextStyle(color: TawlaTokens.muted, fontSize: 14)),
        if (!categories.any((category) => category.nameEn.trim().toLowerCase() == 'stock purchases' && excluded.contains(category.id)))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => _setupStockPurchases(context, store),
              icon: const Icon(Icons.inventory_2_outlined),
              label: Text(l10n.costsSetupStockPurchases),
            ),
          ),
        const SizedBox(height: 10),
        TawlaPanel(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: categories.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(l10n.costsNoExpenseTypes, style: const TextStyle(color: TawlaTokens.muted)),
                )
              : Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      for (final category in categories)
                        if (wages != null && wages.categoryId == category.id)
                          // The wage choice above decides about the cashier's wage type.
                          CheckboxListTile(
                            key: ValueKey('expense-${category.id}'),
                            value: wages.source == CostWageSource.automatic,
                            title: Text(category.label(store.locale)),
                            subtitle: Text(l10n.costsWagesSetByChoice(wageSourceLabel(context, wages.source))),
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: null,
                          )
                        else
                          CheckboxListTile(
                            key: ValueKey('expense-${category.id}'),
                            value: !excluded.contains(category.id),
                            title: Text(category.label(store.locale)),
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: (counted) => _toggle(categories, category, counted ?? false),
                          ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

String fixedKindLabel(BuildContext context, CostFixedKind kind) {
  final l10n = context.l10n;
  return switch (kind) {
    CostFixedKind.rent => l10n.costsKindRent,
    CostFixedKind.electricity => l10n.costsKindElectricity,
    CostFixedKind.wages => l10n.costsKindWages,
    CostFixedKind.tawla => l10n.costsKindTawla,
    CostFixedKind.other => l10n.costsKindOther,
  };
}

class _FixedRow extends StatelessWidget {
  const _FixedRow({
    super.key,
    required this.cost,
    required this.money,
    required this.onChange,
    required this.onEdit,
    required this.onDelete,
  });

  final CostFixedCost cost;
  final CafeMoney money;
  final VoidCallback? onChange;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ends = cost.endsOn;
    final months = ends == null
        ? l10n.costsFixedSince(formatCostMonth(context, cost.startsOn))
        : l10n.costsFixedBetween(formatCostMonth(context, cost.startsOn), formatCostMonth(context, ends));
    return InkWell(
      onTap: onEdit,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: TawlaTokens.rowLine)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cost.name,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: CafeColors.ink),
                  ),
                  const SizedBox(height: 2),
                  Text('${fixedKindLabel(context, cost.kind)} · $months', style: const TextStyle(color: TawlaTokens.muted, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              l10n.costsPerMonth(money.format(cost.monthlyAmount)),
              style: const TextStyle(fontWeight: FontWeight.w700, color: CafeColors.ink),
            ),
            if (onChange != null) IconButton(tooltip: l10n.costsChangeAmount, onPressed: onChange, icon: const Icon(Icons.trending_up)),
            IconButton(tooltip: l10n.commonEdit, onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: l10n.commonDelete, onPressed: onDelete, icon: const Icon(Icons.delete_outline)),
          ],
        ),
      ),
    );
  }
}

/// A month button that opens the month picker.
class _MonthButton extends StatelessWidget {
  const _MonthButton({required this.month, required this.today, required this.onPicked, this.enabled = true});

  final DateTime month;
  final DateTime today;
  final ValueChanged<DateTime> onPicked;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      icon: const Icon(Icons.calendar_month_outlined, size: 18),
      label: Text(formatCostMonth(context, month)),
      onPressed: !enabled
          ? null
          : () async {
              final picked = await showCafeMonthPicker(
                context: context,
                value: month,
                firstMonth: DateTime(2020),
                lastMonth: DateTime(today.year + 1, today.month),
              );
              if (picked != null) onPicked(monthOf(picked));
            },
    );
  }
}

double? _readAmount(String text) {
  final value = parseCostInput(text);
  return value == null || !value.isFinite ? null : value;
}

/// Adds a monthly cost, or edits [cost]. The id is made once when the dialog opens.
Future<void> showFixedCostDialog(BuildContext context, {required CostsView view, CostFixedCost? cost}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _FixedDialog(view: view, cost: cost),
  );
}

class _FixedDialog extends StatefulWidget {
  const _FixedDialog({required this.view, required this.cost});

  final CostsView view;
  final CostFixedCost? cost;

  @override
  State<_FixedDialog> createState() => _FixedDialogState();
}

class _FixedDialogState extends State<_FixedDialog> {
  late final String id = widget.cost?.id ?? CostRepository.newId();
  late CostFixedKind kind = widget.cost?.kind ?? CostFixedKind.rent;
  late final name = TextEditingController(text: widget.cost?.name ?? '');
  late final amount = TextEditingController(
    text: switch (widget.cost) {
      final cost? => _amountText(cost.monthlyAmount),
      null => '',
    },
  );
  late DateTime startsOn = monthOf(widget.cost?.startsOn ?? widget.view.today);
  late DateTime? endsOn = widget.cost?.endsOn;
  String? error;
  bool saving = false;

  static String _amountText(double value) => value == value.roundToDouble() ? value.toInt().toString() : value.toString();

  @override
  void dispose() {
    name.dispose();
    amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final typedName = name.text.trim().isEmpty ? fixedKindLabel(context, kind) : name.text.trim();
    final value = _readAmount(amount.text);
    if (value == null) {
      setState(() => error = l10n.costsInvalidAmount);
      return;
    }
    final ends = endsOn;
    if (ends != null && ends.isBefore(startsOn)) {
      setState(() => error = l10n.costsEndsBeforeStart);
      return;
    }
    setState(() {
      error = null;
      saving = true;
    });
    final cost = CostFixedCost(id: id, name: typedName, kind: kind, monthlyAmount: value, startsOn: startsOn, endsOn: ends);
    final ok = await widget.view.run((repo) => repo.saveFixedCosts([cost]));
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const number = TextInputType.numberWithOptions(decimal: true);
    final today = widget.view.today;
    final ends = endsOn;
    return AlertDialog(
      title: Text(widget.cost == null ? l10n.costsAddFixed : l10n.costsEditFixed),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<CostFixedKind>(
                initialValue: kind,
                decoration: InputDecoration(labelText: l10n.costsFixedKind, isDense: true),
                items: [for (final item in CostFixedKind.values) DropdownMenuItem(value: item, child: Text(fixedKindLabel(context, item)))],
                onChanged: saving ? null : (value) => setState(() => kind = value ?? kind),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: name,
                maxLength: 80,
                enabled: !saving,
                decoration: InputDecoration(labelText: l10n.costsFixedName, hintText: fixedKindLabel(context, kind), isDense: true),
              ),
              TextField(
                controller: amount,
                autofocus: widget.cost == null,
                enabled: !saving,
                keyboardType: number,
                decoration: InputDecoration(labelText: l10n.costsMonthlyAmount, isDense: true),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: Text(l10n.costsFromMonth)),
                  _MonthButton(month: startsOn, today: today, enabled: !saving, onPicked: (month) => setState(() => startsOn = month)),
                ],
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: ends == null,
                title: Text(l10n.costsStillPaid),
                onChanged: saving
                    ? null
                    : (still) =>
                          setState(() => endsOn = (still ?? true) ? null : (startsOn.isAfter(monthOf(today)) ? startsOn : monthOf(today))),
              ),
              if (ends != null)
                Row(
                  children: [
                    Expanded(child: Text(l10n.costsUntilMonth)),
                    _MonthButton(month: ends, today: today, enabled: !saving, onPicked: (month) => setState(() => endsOn = month)),
                  ],
                ),
              if (error != null) ...[const SizedBox(height: 12), Text(error!, style: const TextStyle(color: CafeColors.alert))],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: saving ? null : _save, child: Text(l10n.costsSave)),
      ],
    );
  }
}

/// A new amount for [cost] from a month on: months before keep the old amount.
Future<void> showFixedAmountChangeDialog(BuildContext context, {required CostsView view, required CostFixedCost cost}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _AmountChangeDialog(view: view, cost: cost),
  );
}

class _AmountChangeDialog extends StatefulWidget {
  const _AmountChangeDialog({required this.view, required this.cost});

  final CostsView view;
  final CostFixedCost cost;

  @override
  State<_AmountChangeDialog> createState() => _AmountChangeDialogState();
}

class _AmountChangeDialogState extends State<_AmountChangeDialog> {
  final String newId = CostRepository.newId();
  final amount = TextEditingController();
  late DateTime from = () {
    final month = monthOf(widget.view.today);
    final start = monthOf(widget.cost.startsOn);
    return month.isBefore(start) ? start : month;
  }();
  String? error;
  bool saving = false;

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _readAmount(amount.text);
    if (value == null) {
      setState(() => error = context.l10n.costsInvalidAmount);
      return;
    }
    setState(() {
      error = null;
      saving = true;
    });
    final rows = CostFixedCost.changeAmount(widget.cost, value, from, newId);
    final ok = await widget.view.run((repo) => repo.saveFixedCosts(rows));
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = context.watch<CafeStore>().currency;
    return AlertDialog(
      title: Text(l10n.costsChangeAmountOf(widget.cost.name)),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.costsNowPaying(money.format(widget.cost.monthlyAmount)), style: const TextStyle(color: TawlaTokens.muted)),
            const SizedBox(height: 10),
            TextField(
              controller: amount,
              autofocus: true,
              enabled: !saving,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l10n.costsNewMonthlyAmount, isDense: true),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: Text(l10n.costsFromMonth)),
                _MonthButton(
                  month: from,
                  today: widget.view.today,
                  enabled: !saving,
                  onPicked: (month) =>
                      setState(() => from = month.isBefore(monthOf(widget.cost.startsOn)) ? monthOf(widget.cost.startsOn) : month),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l10n.costsChangeAmountNote, style: const TextStyle(color: TawlaTokens.muted, fontSize: 12)),
            if (error != null) ...[const SizedBox(height: 12), Text(error!, style: const TextStyle(color: CafeColors.alert))],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: saving ? null : _save, child: Text(l10n.costsSave)),
      ],
    );
  }
}
