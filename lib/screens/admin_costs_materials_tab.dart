import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/cost_calc.dart';
import '../core/money.dart';
import '../features/app_feature.dart';
import '../l10n/l10n_ext.dart';
import '../state/cafe_store.dart';
import '../theme/cafe_theme.dart';
import '../widgets/cafe_dialogs.dart';
import '../widgets/tawla_ui.dart';
import 'admin_costs_dialogs.dart';
import 'admin_costs_screen.dart';
import 'admin_costs_stock_dialogs.dart';

/// Stock & Costs → Materials: what the owner buys, how much is left, today's price of each, and
/// every dated purchase behind it.
class CostsMaterialsTab extends StatelessWidget {
  const CostsMaterialsTab({super.key, required this.view});

  final CostsView view;

  Future<void> _edit(BuildContext context, [CostMaterial? material]) async {
    final saved = await showCostMaterialDialog(context, view: view, material: material);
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
    if (ok) await view.run((repo) => repo.deleteMaterial(material.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = context.watch<CafeStore>().currency;
    final materials = view.materials;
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
                        view: view,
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
  const _MaterialRow({
    super.key,
    required this.view,
    required this.material,
    required this.money,
    required this.onEdit,
    required this.onDelete,
  });

  final CostsView view;
  final CostMaterial material;
  final CafeMoney money;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stockOn = context.watch<CafeStore>().allows(AppFeature.materialStock);
    final price = view.prices.priceOn(material, view.today);
    final purchases = view.prices.purchasesOf(material.id);
    final last = purchases.firstOrNull;
    return InkWell(
      onTap: () => showCostPurchasesDialog(context, view: view, material: material),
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
                  if (stockOn) ...[
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        costStockText(context, material),
                        style: TextStyle(
                          fontWeight: material.tracksStock ? FontWeight.w700 : FontWeight.w400,
                          color: !material.tracksStock ? TawlaTokens.muted : (material.isLow ? CafeColors.alert : CafeColors.ink),
                        ),
                      ),
                      if (material.isLow) StatusBadge(l10n.costsStockLow, tone: BadgeTone.danger),
                      if (material.lossPercent > 0)
                        Text(l10n.costsLossShort(formatCostNumber(material.lossPercent)), style: const TextStyle(color: TawlaTokens.muted, fontSize: 13)),
                    ],
                  ),
                  ],
                  if (last != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${l10n.costsLastBought(formatCostDate(context, last.purchasedOn))}: ${purchaseSummary(context, last, money)}'
                      ' · ${l10n.costsPurchaseCount(purchases.length)}',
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
                l10n.costsPerUnit(money.format(price.unitPrice), costUnitLabel(context, material.priceUnit)),
                style: const TextStyle(fontWeight: FontWeight.w700, color: CafeColors.ink),
              ),
            if (stockOn) ...[
            IconButton(
              tooltip: l10n.costsCountStock,
              onPressed: () => showCostCountDialog(context, view: view, material: material),
              icon: const Icon(Icons.fact_check_outlined),
            ),
            IconButton(
              tooltip: l10n.costsStockHistory,
              onPressed: () => showCostMovesDialog(context, view: view, material: material),
              icon: const Icon(Icons.history),
            ),
            ],
            IconButton(
              tooltip: l10n.costsAddPurchase,
              onPressed: () => showCostPurchaseDialog(context, view: view, material: material),
              icon: const Icon(Icons.add_shopping_cart_outlined),
            ),
            IconButton(tooltip: l10n.commonEdit, onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: l10n.commonDelete, onPressed: onDelete, icon: const Icon(Icons.delete_outline)),
          ],
        ),
      ),
    );
  }
}

/// "2 × 1 kg = 80.000 LYD".
String purchaseSummary(BuildContext context, CostPurchase purchase, CafeMoney money) =>
    '${formatCostNumber(purchase.packCount)} × ${formatCostQty(context, purchase.packSize, purchase.packUnit)}'
    ' = ${money.format(purchase.totalPaid)}';

/// Every purchase of [material], newest first, to add, edit or delete one.
Future<void> showCostPurchasesDialog(BuildContext context, {required CostsView view, required CostMaterial material}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _PurchasesDialog(view: view, material: material),
  );
}

class _PurchasesDialog extends StatefulWidget {
  const _PurchasesDialog({required this.view, required this.material});

  final CostsView view;
  final CostMaterial material;

  @override
  State<_PurchasesDialog> createState() => _PurchasesDialogState();
}

class _PurchasesDialogState extends State<_PurchasesDialog> {
  /// The list after this dialog's own saves (the screen reloads behind it).
  late List<CostPurchase> purchases = widget.view.prices.purchasesOf(widget.material.id);

  Future<void> _add([CostPurchase? purchase]) async {
    final saved = await showCostPurchaseDialog(context, view: widget.view, material: widget.material, purchase: purchase);
    if (saved != null && mounted) {
      setState(() {
        purchases = [...purchases.where((item) => item.id != saved.id), saved]
          ..sort((a, b) => b.purchasedOn.compareTo(a.purchasedOn));
      });
    }
  }

  Future<void> _delete(CostPurchase purchase) async {
    final l10n = context.l10n;
    final ok = await showCafeConfirmDialog(context, title: l10n.costsDeletePurchaseTitle, message: l10n.costsDeletePurchaseConfirm);
    if (!ok || !mounted) return;
    if (await widget.view.run((repo) => repo.deletePurchase(purchase.id)) && mounted) {
      setState(() => purchases = purchases.where((item) => item.id != purchase.id).toList());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = context.watch<CafeStore>().currency;
    final material = widget.material;
    return AlertDialog(
      title: Text(l10n.costsPurchasesOf(material.name)),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (purchases.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(l10n.costsNoPurchases, style: const TextStyle(color: TawlaTokens.muted)),
                ),
              for (final purchase in purchases)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: TawlaTokens.rowLine))),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(formatCostDate(context, purchase.purchasedOn), style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(purchaseSummary(context, purchase, money), style: const TextStyle(color: TawlaTokens.muted, fontSize: 13)),
                          ],
                        ),
                      ),
                      if (purchase.unitPrice(material.priceUnit) case final price?)
                        Text(l10n.costsPerUnit(money.format(price), costUnitLabel(context, material.priceUnit))),
                      IconButton(tooltip: l10n.commonEdit, onPressed: () => _add(purchase), icon: const Icon(Icons.edit_outlined)),
                      IconButton(tooltip: l10n.commonDelete, onPressed: () => _delete(purchase), icon: const Icon(Icons.delete_outline)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose)),
        FilledButton.icon(onPressed: () => _add(), icon: const Icon(Icons.add), label: Text(l10n.costsAddPurchase)),
      ],
    );
  }
}
