import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/cost_calc.dart';
import '../core/material_stock.dart' show maxStockAmount;
import '../core/money.dart';
import '../data/cost_repository.dart';
import '../features/app_feature.dart';
import '../l10n/l10n_ext.dart';
import '../state/cafe_store.dart';
import '../theme/cafe_theme.dart';
import '../widgets/cafe_date_picker.dart';
import '../widgets/tawla_ui.dart' show TawlaTokens;
import 'admin_costs_screen.dart' show CostsView, costUnitLabel, formatCostDate, formatCostQty;

/// A typed decimal: Arabic digits and a comma work. [empty] when blank, [invalid] when it
/// is not a number above zero (zero is allowed only with [allowZero]).
({double? value, bool empty, bool invalid}) _readNumber(String text, {bool allowZero = false}) {
  if (text.trim().isEmpty) return (value: null, empty: true, invalid: false);
  final value = parseCostInput(text);
  final bad = value == null || (!allowZero && value <= 0);
  return (value: bad ? null : value, empty: false, invalid: bad);
}

String _numberText(double? value) {
  if (value == null) return '';
  return value == value.roundToDouble() ? value.toInt().toString() : value.toString();
}

/// The fields of one purchase: the day, packs × size in a unit, and the total paid. Shared by
/// the material and purchase dialogs; the dialog owns it and disposes it.
class _PurchaseFields {
  _PurchaseFields({CostPurchase? purchase, required CostUnit priceUnit, required DateTime today})
      : packs = TextEditingController(text: _numberText(purchase?.packCount)),
        size = TextEditingController(text: _numberText(purchase?.packSize)),
        paid = TextEditingController(text: _numberText(purchase?.totalPaid)),
        unit = purchase?.packUnit ?? priceUnit,
        day = purchase?.purchasedOn ?? today;

  final TextEditingController packs;
  final TextEditingController size;
  final TextEditingController paid;
  CostUnit unit;
  DateTime day;

  void dispose() {
    packs.dispose();
    size.dispose();
    paid.dispose();
  }

  bool get blank => [packs, size, paid].every((field) => field.text.trim().isEmpty);

  /// The purchase typed so far: null and no error when [optional] and all blank, else an error
  /// when partly filled or invalid.
  ({CostPurchase? purchase, String? error}) read(BuildContext context, {required String id, required String materialId, bool optional = false}) {
    final l10n = context.l10n;
    final count = _readNumber(packs.text);
    final each = _readNumber(size.text);
    final total = _readNumber(paid.text, allowZero: true);
    final fields = [count, each, total];
    if (optional && fields.every((field) => field.empty)) return (purchase: null, error: null);
    if (fields.any((field) => field.invalid)) return (purchase: null, error: l10n.costsInvalidNumber);
    if (fields.any((field) => field.empty)) return (purchase: null, error: l10n.costsPurchaseIncomplete);
    return (
      purchase: CostPurchase(
        id: id,
        materialId: materialId,
        purchasedOn: day,
        packCount: count.value!,
        packSize: each.value!,
        packUnit: unit,
        totalPaid: total.value!,
      ),
      error: null,
    );
  }

  /// The fields, with a line showing what was received and the price per [priceUnit].
  List<Widget> build(
    BuildContext context, {
    required CostUnit priceUnit,
    required DateTime today,
    required bool enabled,
    required VoidCallback changed,
  }) {
    final l10n = context.l10n;
    final money = context.watch<CafeStore>().currency;
    InputDecoration field(String label) => InputDecoration(labelText: label, isDense: true);
    const number = TextInputType.numberWithOptions(decimal: true);
    final typed = read(context, id: '', materialId: '');
    final purchase = typed.purchase;
    final price = purchase?.unitPrice(priceUnit);
    return [
      Row(
        children: [
          Text(l10n.costsPurchaseDate),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text(formatCostDate(context, day)),
            onPressed: !enabled
                ? null
                : () async {
                    final picked = await showCafeDatePicker(context: context, value: day);
                    final start = picked?.start;
                    if (start == null) return;
                    day = costDay(start.isAfter(today) ? today : start);
                    changed();
                  },
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: TextField(controller: packs, enabled: enabled, keyboardType: number, decoration: field(l10n.costsPackCount), onChanged: (_) => changed()),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(controller: size, enabled: enabled, keyboardType: number, decoration: field(l10n.costsPackSize), onChanged: (_) => changed()),
          ),
          const SizedBox(width: 6),
          DropdownButton<CostUnit>(
            value: unit.canConvertTo(priceUnit) ? unit : priceUnit,
            items: [for (final item in priceUnit.sameFamily) DropdownMenuItem(value: item, child: Text(costUnitLabel(context, item)))],
            onChanged: !enabled
                ? null
                : (value) {
                    if (value == null) return;
                    unit = value;
                    changed();
                  },
          ),
        ],
      ),
      const SizedBox(height: 10),
      TextField(controller: paid, enabled: enabled, keyboardType: number, decoration: field(l10n.costsTotalPaid), onChanged: (_) => changed()),
      if (purchase != null && price != null) ...[
        const SizedBox(height: 12),
        Text(
          '${l10n.costsReceived(formatCostQty(context, purchase.received, purchase.packUnit))} · '
          '${l10n.costsPerUnit(money.format(price), costUnitLabel(context, priceUnit))}',
          style: const TextStyle(fontWeight: FontWeight.w700, color: CafeColors.ink),
        ),
      ],
    ];
  }
}

/// Adds or edits a material; a new one may come with its first purchase. Ids are made once when
/// the dialog opens, so pressing Save again after a lost reply writes the same rows. Returns
/// true when saved.
Future<bool> showCostMaterialDialog(BuildContext context, {required CostsView view, CostMaterial? material}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _MaterialDialog(view: view, material: material),
  );
  return saved ?? false;
}

class _MaterialDialog extends StatefulWidget {
  const _MaterialDialog({required this.view, required this.material});

  final CostsView view;
  final CostMaterial? material;

  @override
  State<_MaterialDialog> createState() => _MaterialDialogState();
}

class _MaterialDialogState extends State<_MaterialDialog> {
  late final String id = widget.material?.id ?? CostRepository.newId();
  final String purchaseId = CostRepository.newId();
  late final name = TextEditingController(text: widget.material?.name ?? '');
  late final loss = TextEditingController(text: (widget.material?.lossPercent ?? 0) == 0 ? '' : _numberText(widget.material?.lossPercent));
  late final lowAt = TextEditingController(text: _numberText(widget.material?.lowAt));
  late CostUnit priceUnit = widget.material?.priceUnit ?? CostUnit.kg;
  late final first = _PurchaseFields(priceUnit: priceUnit, today: widget.view.today);
  String? error;
  bool saving = false;

  bool get adding => widget.material == null;

  @override
  void dispose() {
    name.dispose();
    loss.dispose();
    lowAt.dispose();
    first.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final trimmed = name.text.trim();
    if (trimmed.isEmpty) {
      setState(() => error = l10n.costsNameRequired);
      return;
    }
    final lossTyped = _readNumber(loss.text, allowZero: true);
    final lowTyped = _readNumber(lowAt.text, allowZero: true);
    final lossValue = lossTyped.value ?? 0;
    if (lossTyped.invalid || lowTyped.invalid || lossValue > 100 || (lowTyped.value ?? 0) > maxStockAmount) {
      setState(() => error = l10n.costsInvalidNumber);
      return;
    }
    final typed = adding ? first.read(context, id: purchaseId, materialId: id, optional: true) : (purchase: null, error: null);
    if (typed.error != null) {
      setState(() => error = typed.error);
      return;
    }
    setState(() {
      error = null;
      saving = true;
    });
    // Editing keeps the stock amount: only purchases, sales and counts change it.
    final material = (widget.material ?? CostMaterial(id: id, name: trimmed, priceUnit: priceUnit))
        .copyWith(name: trimmed, priceUnit: priceUnit, lossPercent: lossValue, lowAt: () => lowTyped.value);
    final purchase = typed.purchase;
    final ok = await widget.view.run((repo) async {
      final failed = await repo.saveMaterial(material);
      if (failed != null || purchase == null) return failed;
      return repo.savePurchase(purchase);
    });
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // An existing material keeps its unit family: its recipe lines and purchases are in it.
    final priceUnits = adding ? CostUnit.values : priceUnit.sameFamily;
    return AlertDialog(
      title: Text(adding ? l10n.costsAddMaterial : l10n.costsEditMaterial),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: name,
                autofocus: adding,
                maxLength: 80,
                decoration: InputDecoration(labelText: l10n.costsMaterialName, isDense: true),
              ),
              Row(
                children: [
                  Text(l10n.costsPriceUnit),
                  const SizedBox(width: 12),
                  DropdownButton<CostUnit>(
                    value: priceUnit,
                    items: [for (final unit in priceUnits) DropdownMenuItem(value: unit, child: Text(costUnitLabel(context, unit)))],
                    onChanged: saving
                        ? null
                        : (unit) => setState(() {
                              if (unit == null) return;
                              priceUnit = unit;
                              if (!first.unit.canConvertTo(unit)) first.unit = unit;
                            }),
                  ),
                ],
              ),
              if (context.watch<CafeStore>().allows(AppFeature.materialStock)) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: loss,
                      enabled: !saving,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: l10n.costsLossPercent, hintText: '0', suffixText: '%', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: lowAt,
                      enabled: !saving,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: l10n.costsLowAt,
                        suffixText: costUnitLabel(context, priceUnit),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(l10n.costsLossHelp, style: const TextStyle(color: TawlaTokens.muted, fontSize: 13)),
              ],
              if (adding) ...[
                const SizedBox(height: 12),
                Text(l10n.costsFirstPurchase, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                ...first.build(context, priceUnit: priceUnit, today: widget.view.today, enabled: !saving, changed: () => setState(() {})),
              ],
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: CafeColors.alert)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: saving ? null : _save, child: Text(l10n.costsSave)),
      ],
    );
  }
}

/// Adds a purchase of [material], or edits [purchase]. Returns what was saved, or null.
Future<CostPurchase?> showCostPurchaseDialog(
  BuildContext context, {
  required CostsView view,
  required CostMaterial material,
  CostPurchase? purchase,
}) {
  return showDialog<CostPurchase>(
    context: context,
    builder: (_) => _PurchaseDialog(view: view, material: material, purchase: purchase),
  );
}

class _PurchaseDialog extends StatefulWidget {
  const _PurchaseDialog({required this.view, required this.material, required this.purchase});

  final CostsView view;
  final CostMaterial material;
  final CostPurchase? purchase;

  @override
  State<_PurchaseDialog> createState() => _PurchaseDialogState();
}

class _PurchaseDialogState extends State<_PurchaseDialog> {
  late final String id = widget.purchase?.id ?? CostRepository.newId();
  late final fields = _PurchaseFields(purchase: widget.purchase, priceUnit: widget.material.priceUnit, today: widget.view.today);
  String? error;
  bool saving = false;

  @override
  void dispose() {
    fields.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final typed = fields.read(context, id: id, materialId: widget.material.id);
    final purchase = typed.purchase;
    if (purchase == null) {
      setState(() => error = typed.error);
      return;
    }
    setState(() {
      error = null;
      saving = true;
    });
    final ok = await widget.view.run((repo) => repo.savePurchase(purchase));
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, purchase);
    } else {
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.purchase == null ? l10n.costsAddPurchaseOf(widget.material.name) : l10n.costsEditPurchase),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...fields.build(
                context,
                priceUnit: widget.material.priceUnit,
                today: widget.view.today,
                enabled: !saving,
                changed: () => setState(() {}),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: CafeColors.alert)),
              ],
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

/// Adds a material to [dishId]'s recipe, or edits a line's amounts. Returns true when saved.
Future<bool> showCostLineDialog(
  BuildContext context, {
  required String dishId,
  required List<CostMaterial> materials,
  CostRecipeLine? line,
  required Future<bool> Function(CostRecipeLine line) onSave,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _LineDialog(dishId: dishId, materials: materials, line: line, onSave: onSave),
  );
  return saved ?? false;
}

class _LineDialog extends StatefulWidget {
  const _LineDialog({required this.dishId, required this.materials, required this.line, required this.onSave});

  final String dishId;
  final List<CostMaterial> materials;
  final CostRecipeLine? line;
  final Future<bool> Function(CostRecipeLine line) onSave;

  @override
  State<_LineDialog> createState() => _LineDialogState();
}

class _LineDialogState extends State<_LineDialog> {
  late final String id = widget.line?.id ?? CostRepository.newId();
  late CostMaterial material = widget.materials.firstWhere(
    (item) => item.id == widget.line?.materialId,
    orElse: () => widget.materials.first,
  );
  late CostUnit unit = widget.line?.unit ?? _defaultUnit(material);
  late final amount = TextEditingController(text: _text(widget.line?.amount));
  late final low = TextEditingController(text: _text(widget.line?.low));
  late final high = TextEditingController(text: _text(widget.line?.high));
  String? error;
  bool saving = false;

  static String _text(double? value) => _numberText(value);

  /// Recipes are usually in the small unit: grams for a kg-priced material, mL for litres.
  static CostUnit _defaultUnit(CostMaterial material) => switch (material.priceUnit) {
        CostUnit.kg => CostUnit.g,
        CostUnit.l => CostUnit.ml,
        final other => other,
      };

  @override
  void dispose() {
    amount.dispose();
    low.dispose();
    high.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final values = [_readNumber(amount.text), _readNumber(low.text), _readNumber(high.text)];
    if (values.any((value) => value.invalid)) {
      setState(() => error = l10n.costsInvalidNumber);
      return;
    }
    final (usual, min, max) = (values[0].value, values[1].value, values[2].value);
    if (!CostRecipeLine.amountsInOrder(amount: usual, low: min, high: max)) {
      setState(() => error = l10n.costsAmountsOrder);
      return;
    }
    setState(() {
      error = null;
      saving = true;
    });
    final ok = await widget.onSave(CostRecipeLine(
      id: id,
      menuItemId: widget.dishId,
      materialId: material.id,
      unit: unit,
      amount: usual,
      low: min,
      high: max,
    ));
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    InputDecoration field(String label) => InputDecoration(labelText: label, isDense: true, suffixText: costUnitLabel(context, unit));
    const number = TextInputType.numberWithOptions(decimal: true);
    return AlertDialog(
      title: Text(widget.line == null ? l10n.costsAddToRecipe : l10n.costsEditLine),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: material.id,
                decoration: InputDecoration(labelText: l10n.costsMaterial, isDense: true),
                items: [
                  for (final item in widget.materials) DropdownMenuItem(value: item.id, child: Text(item.name)),
                ],
                onChanged: widget.line != null || saving
                    ? null
                    : (value) => setState(() {
                          material = widget.materials.firstWhere((item) => item.id == value);
                          unit = _defaultUnit(material);
                        }),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<CostUnit>(
                key: ValueKey(material.id),
                initialValue: unit.canConvertTo(material.priceUnit) ? unit : _defaultUnit(material),
                decoration: InputDecoration(labelText: l10n.costsUnit, isDense: true),
                items: [
                  for (final item in material.priceUnit.sameFamily)
                    DropdownMenuItem(value: item, child: Text(costUnitLabel(context, item))),
                ],
                onChanged: saving ? null : (value) => setState(() => unit = value ?? unit),
              ),
              const SizedBox(height: 10),
              TextField(controller: amount, autofocus: true, keyboardType: number, decoration: field(l10n.costsAmount)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: low, keyboardType: number, decoration: field(l10n.costsLow))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: high, keyboardType: number, decoration: field(l10n.costsHigh))),
                ],
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: CafeColors.alert)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: saving ? null : _save, child: Text(l10n.costsSave)),
      ],
    );
  }
}
