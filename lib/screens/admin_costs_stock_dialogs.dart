import 'package:flutter/material.dart';

import '../core/cost_calc.dart';
import '../core/material_stock.dart';
import '../core/money.dart' show parseCostInput;
import '../data/error_codes.dart';
import '../l10n/l10n_ext.dart';
import '../theme/cafe_theme.dart';
import '../widgets/tawla_ui.dart';
import 'admin_costs_screen.dart' show CostsView, costUnitLabel, formatCostDate, formatCostNumber, formatCostQty;

/// "1.2 kg left", "Not counted" or "-0.3 kg left" for a material's stock line.
String costStockText(BuildContext context, CostMaterial material) {
  final stock = material.stockQty;
  if (stock == null) return context.l10n.costsStockNotCounted;
  return context.l10n.costsStockLeft(formatCostQty(context, stock, material.priceUnit));
}

/// The owner types how much of [material] is there now. Shows what the app expected and the gap.
Future<void> showCostCountDialog(BuildContext context, {required CostsView view, required CostMaterial material}) {
  return showDialog<void>(context: context, builder: (_) => _CountDialog(view: view, material: material));
}

class _CountDialog extends StatefulWidget {
  const _CountDialog({required this.view, required this.material});

  final CostsView view;
  final CostMaterial material;

  @override
  State<_CountDialog> createState() => _CountDialogState();
}

class _CountDialogState extends State<_CountDialog> {
  final amount = TextEditingController();
  String? error;
  bool saving = false;

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> _save({bool stop = false}) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    double? counted;
    if (!stop) {
      counted = parseCostInput(amount.text);
      if (counted == null || counted < 0 || counted > maxStockAmount) {
        setState(() => error = l10n.costsInvalidNumber);
        return;
      }
    }
    setState(() {
      error = null;
      saving = true;
    });
    CostCountResult? result;
    final ok = await widget.view.run((repo) async {
      final done = await repo.countStock(widget.material.id, counted);
      result = done;
      return done.error;
    });
    if (!mounted) return;
    if (!ok) {
      setState(() => saving = false);
      return;
    }
    Navigator.pop(context);
    final unit = widget.material.priceUnit;
    final difference = result?.difference;
    final expected = result?.expected;
    final text = stop
        ? l10n.costsStockStopped
        : difference == null || expected == null
            ? l10n.costsSaved
            : difference == 0
                ? l10n.costsCountMatches
                : l10n.costsCountDifference(
                    formatCostQty(context, expected, unit),
                    formatCostQty(context, counted ?? 0, unit),
                    formatCostQty(context, difference.abs(), unit),
                    difference < 0 ? 'less' : 'more',
                  );
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final material = widget.material;
    final unit = costUnitLabel(context, material.priceUnit);
    return AlertDialog(
      title: Text(l10n.costsCountTitle(material.name)),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.costsCountHelp, style: const TextStyle(color: TawlaTokens.muted, fontSize: 13)),
            const SizedBox(height: 10),
            if (material.tracksStock) ...[
              Text(
                l10n.costsCountExpected(costStockText(context, material)),
                style: const TextStyle(fontWeight: FontWeight.w700, color: CafeColors.ink),
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: amount,
              autofocus: true,
              enabled: !saving,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(labelText: l10n.costsCountAmount, suffixText: unit, isDense: true),
            ),
            if (error != null) ...[
              const SizedBox(height: 10),
              Text(error!, style: const TextStyle(color: CafeColors.alert)),
            ],
          ],
        ),
      ),
      actions: [
        if (material.tracksStock)
          TextButton(onPressed: saving ? null : () => _save(stop: true), child: Text(l10n.costsStockStop)),
        TextButton(onPressed: saving ? null : () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: saving ? null : _save, child: Text(l10n.costsSave)),
      ],
    );
  }
}

/// A material's latest stock changes: purchases, sales and counts, newest first, and the loss %
/// its counts suggest.
Future<void> showCostMovesDialog(BuildContext context, {required CostsView view, required CostMaterial material}) {
  return showDialog<void>(context: context, builder: (_) => _MovesDialog(view: view, material: material));
}

class _MovesDialog extends StatefulWidget {
  const _MovesDialog({required this.view, required this.material});

  final CostsView view;
  final CostMaterial material;

  @override
  State<_MovesDialog> createState() => _MovesDialogState();
}

class _MovesDialogState extends State<_MovesDialog> {
  List<CostStockMove>? moves;
  String? error;
  late double loss = widget.material.lossPercent;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await widget.view.loadMoves(widget.material.id);
    if (!mounted) return;
    setState(() {
      moves = result.moves;
      error = result.error;
    });
  }

  Future<void> _useLoss(double percent) async {
    final ok = await widget.view.run((repo) => repo.saveMaterial(widget.material.copyWith(lossPercent: percent)));
    if (ok && mounted) setState(() => loss = percent);
  }

  String _kind(BuildContext context, CostStockMove move) {
    final l10n = context.l10n;
    return switch (move.kind) {
      CostStockMoveKind.sale => l10n.costsMoveSale,
      CostStockMoveKind.split => l10n.costsMoveSplit,
      CostStockMoveKind.purchase => l10n.costsMovePurchase,
      CostStockMoveKind.count => l10n.costsMoveCount,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final material = widget.material;
    final loaded = moves;
    final suggestion = loaded == null ? null : suggestLossPercent(loaded, loss);
    final Widget body;
    if (error != null) {
      body = Text(l10n.errorText(error ?? ErrorCodes.failed), style: const TextStyle(color: CafeColors.alert));
    } else if (loaded == null) {
      body = const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
    } else if (loaded.isEmpty) {
      body = Text(l10n.costsNoMoves, style: const TextStyle(color: TawlaTokens.muted));
    } else {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (suggestion != null && (suggestion - loss).abs() >= 0.5)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: CafeColors.cream, borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  Expanded(child: Text(l10n.costsLossSuggestion(formatCostNumber(suggestion), formatCostNumber(loss)))),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: () => _useLoss(suggestion), child: Text(l10n.costsLossUse)),
                ],
              ),
            ),
          for (final move in loaded)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TawlaTokens.rowLine))),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_kind(context, move), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                          formatCostDate(context, move.createdAt.toLocal()),
                          style: const TextStyle(color: TawlaTokens.muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${move.change > 0 ? '+' : ''}${formatCostQty(context, move.change, material.priceUnit)}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: move.change < 0 ? CafeColors.alert : CafeColors.ink),
                  ),
                ],
              ),
            ),
        ],
      );
    }
    return AlertDialog(
      title: Text(l10n.costsMovesTitle(material.name)),
      content: SizedBox(width: 460, child: SingleChildScrollView(child: body)),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose))],
    );
  }
}
