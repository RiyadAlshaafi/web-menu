import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/cost_calc.dart';
import '../core/money.dart';
import '../data/cost_repository.dart';
import '../l10n/l10n_ext.dart';
import '../state/cafe_store.dart';
import '../theme/cafe_theme.dart';
import 'admin_costs_screen.dart' show costUnitLabel, formatCostQty;

/// A typed decimal: Arabic digits and a comma work. [empty] when blank, [invalid] when it
/// is not a number above zero (zero is allowed only with [allowZero]).
({double? value, bool empty, bool invalid}) _readNumber(String text, {bool allowZero = false}) {
  if (text.trim().isEmpty) return (value: null, empty: true, invalid: false);
  final value = parseMoneyInput(text);
  final bad = value == null || (!allowZero && value <= 0);
  return (value: bad ? null : value, empty: false, invalid: bad);
}

/// Adds or edits a material. The id is made once when the dialog opens, so pressing Save again
/// after a lost reply writes the same row. Returns true when saved.
Future<bool> showCostMaterialDialog(
  BuildContext context, {
  CostMaterial? material,
  required Future<bool> Function(CostMaterial material) onSave,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _MaterialDialog(material: material, onSave: onSave),
  );
  return saved ?? false;
}

class _MaterialDialog extends StatefulWidget {
  const _MaterialDialog({required this.material, required this.onSave});

  final CostMaterial? material;
  final Future<bool> Function(CostMaterial material) onSave;

  @override
  State<_MaterialDialog> createState() => _MaterialDialogState();
}

class _MaterialDialogState extends State<_MaterialDialog> {
  late final String id = widget.material?.id ?? CostRepository.newId();
  late final name = TextEditingController(text: widget.material?.name ?? '');
  late final packs = TextEditingController(text: _text(widget.material?.purchase?.packCount));
  late final size = TextEditingController(text: _text(widget.material?.purchase?.packSize));
  late final paid = TextEditingController(text: _text(widget.material?.purchase?.totalPaid));
  late CostUnit priceUnit = widget.material?.priceUnit ?? CostUnit.kg;
  late CostUnit packUnit = widget.material?.purchase?.packUnit ?? priceUnit;
  String? error;
  bool saving = false;

  static String _text(double? value) {
    if (value == null) return '';
    return value == value.roundToDouble() ? value.toInt().toString() : value.toString();
  }

  @override
  void dispose() {
    name.dispose();
    packs.dispose();
    size.dispose();
    paid.dispose();
    super.dispose();
  }

  /// The purchase typed so far: null when all blank, or an error when partly filled or invalid.
  ({CostPurchase? purchase, String? error}) _purchase() {
    final l10n = context.l10n;
    final count = _readNumber(packs.text);
    final each = _readNumber(size.text);
    final total = _readNumber(paid.text, allowZero: true);
    final fields = [count, each, total];
    if (fields.every((field) => field.empty)) return (purchase: null, error: null);
    if (fields.any((field) => field.invalid)) return (purchase: null, error: l10n.costsInvalidNumber);
    if (fields.any((field) => field.empty)) return (purchase: null, error: l10n.costsPurchaseIncomplete);
    return (
      purchase: CostPurchase(packCount: count.value!, packSize: each.value!, packUnit: packUnit, totalPaid: total.value!),
      error: null,
    );
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final trimmed = name.text.trim();
    if (trimmed.isEmpty) {
      setState(() => error = l10n.costsNameRequired);
      return;
    }
    final typed = _purchase();
    if (typed.error != null) {
      setState(() => error = typed.error);
      return;
    }
    setState(() {
      error = null;
      saving = true;
    });
    final ok = await widget.onSave(CostMaterial(id: id, name: trimmed, priceUnit: priceUnit, purchase: typed.purchase));
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => saving = false);
    }
  }

  Widget _unitBox(CostUnit value, List<CostUnit> units, ValueChanged<CostUnit> onChanged) {
    return DropdownButton<CostUnit>(
      value: value,
      items: [for (final unit in units) DropdownMenuItem(value: unit, child: Text(costUnitLabel(context, unit)))],
      onChanged: saving ? null : (unit) => unit == null ? null : onChanged(unit),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = context.watch<CafeStore>().currency;
    final typed = _purchase();
    final purchase = typed.purchase;
    final price = purchase?.unitPrice(priceUnit);
    // An existing material keeps its unit family: its recipe lines are in that family.
    final priceUnits = widget.material == null ? CostUnit.values : priceUnit.sameFamily;
    InputDecoration field(String label) => InputDecoration(labelText: label, isDense: true);
    const number = TextInputType.numberWithOptions(decimal: true);
    return AlertDialog(
      title: Text(widget.material == null ? l10n.costsAddMaterial : l10n.costsEditMaterial),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(controller: name, autofocus: widget.material == null, maxLength: 80, decoration: field(l10n.costsMaterialName)),
              Row(
                children: [
                  Text(l10n.costsPriceUnit),
                  const SizedBox(width: 12),
                  _unitBox(priceUnit, priceUnits, (unit) => setState(() {
                        priceUnit = unit;
                        if (!packUnit.canConvertTo(unit)) packUnit = unit;
                      })),
                ],
              ),
              const SizedBox(height: 12),
              Text(l10n.costsLastPurchase, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(controller: packs, keyboardType: number, decoration: field(l10n.costsPackCount), onChanged: (_) => setState(() {})),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(controller: size, keyboardType: number, decoration: field(l10n.costsPackSize), onChanged: (_) => setState(() {})),
                  ),
                  const SizedBox(width: 6),
                  _unitBox(packUnit, priceUnit.sameFamily, (unit) => setState(() => packUnit = unit)),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: paid,
                keyboardType: number,
                decoration: field(l10n.costsTotalPaid),
                onChanged: (_) => setState(() {}),
              ),
              if (purchase != null && price != null) ...[
                const SizedBox(height: 12),
                Text(
                  '${l10n.costsReceived(formatCostQty(context, purchase.received, packUnit))} · '
                  '${l10n.costsPerUnit(money.format(price), costUnitLabel(context, priceUnit))}',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: CafeColors.ink),
                ),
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

  static String _text(double? value) => _MaterialDialogState._text(value);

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
