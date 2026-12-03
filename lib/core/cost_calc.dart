/// Cost Calculator maths: material unit prices from a purchase, and an item's
/// material cost range from its recipe. Pure Dart, no Flutter.
///
/// Weight, volume and pieces never convert into each other.
library;

enum CostUnitFamily { mass, volume, count }

/// A unit the owner can use for a material or a recipe amount. [key] is stored in the
/// database, so never rename one.
enum CostUnit {
  g('g', CostUnitFamily.mass, 1),
  kg('kg', CostUnitFamily.mass, 1000),
  ml('ml', CostUnitFamily.volume, 1),
  l('l', CostUnitFamily.volume, 1000),
  piece('pc', CostUnitFamily.count, 1);

  const CostUnit(this.key, this.family, this._baseFactor);

  final String key;
  final CostUnitFamily family;

  /// How many base units (g, mL, piece) one of this unit holds.
  final double _baseFactor;

  static CostUnit? fromKey(String? key) {
    for (final unit in values) {
      if (unit.key == key) return unit;
    }
    return null;
  }

  /// Units an amount of a material priced in this unit may be typed in.
  List<CostUnit> get sameFamily => values.where((unit) => unit.family == family).toList();

  bool canConvertTo(CostUnit other) => family == other.family;

  /// [amount] of this unit expressed in [to]. Null across families (weight ↔ volume).
  double? convert(double amount, CostUnit to) {
    if (!canConvertTo(to)) return null;
    return amount * _baseFactor / to._baseFactor;
  }
}

/// The last purchase of a material: [packCount] packs of [packSize] [packUnit] for [totalPaid].
class CostPurchase {
  const CostPurchase({
    required this.packCount,
    required this.packSize,
    required this.packUnit,
    required this.totalPaid,
  });

  final double packCount;
  final double packSize;
  final CostUnit packUnit;
  final double totalPaid;

  bool get isValid => packCount > 0 && packSize > 0 && totalPaid >= 0 && totalPaid.isFinite;

  /// How much was received, in [packUnit].
  double get received => packCount * packSize;

  /// Price per one [priceUnit], or null when the purchase is invalid or in another unit family.
  /// 2 packs × 1 kg for 80 → 40 per kg, 0.04 per g.
  double? unitPrice(CostUnit priceUnit) {
    if (!isValid) return null;
    final inPriceUnit = packUnit.convert(received, priceUnit);
    if (inPriceUnit == null || inPriceUnit <= 0) return null;
    return totalPaid / inPriceUnit;
  }
}

class CostMaterial {
  const CostMaterial({
    required this.id,
    required this.name,
    required this.priceUnit,
    this.purchase,
  });

  final String id;
  final String name;
  final CostUnit priceUnit;
  final CostPurchase? purchase;

  /// Null when no valid purchase is saved.
  double? get unitPrice => purchase?.unitPrice(priceUnit);
}

/// One material in an item's recipe, per serving.
class CostRecipeLine {
  const CostRecipeLine({
    required this.id,
    required this.menuItemId,
    required this.materialId,
    required this.unit,
    this.amount,
    this.low,
    this.high,
  });

  final String id;
  final String menuItemId;
  final String materialId;
  final CostUnit unit;

  /// The usual amount. Null means the owner has not entered it yet.
  final double? amount;
  final double? low;
  final double? high;

  /// Whether the amounts are in order: low ≤ usual ≤ high, all above zero.
  static bool amountsInOrder({double? amount, double? low, double? high}) {
    for (final value in [amount, low, high]) {
      if (value != null && (value <= 0 || !value.isFinite)) return false;
    }
    if (low != null && amount != null && low > amount) return false;
    if (amount != null && high != null && amount > high) return false;
    if (low != null && high != null && low > high) return false;
    return true;
  }
}

/// Why a line or an item's result is not complete.
enum CostGap {
  /// The item has no recipe lines.
  noRecipe,

  /// A recipe line points at a material that no longer exists.
  noMaterial,

  /// The material has no purchase price.
  noPrice,

  /// The recipe line has no amount.
  noAmount,

  /// The recipe unit and the material's price unit are weight vs volume vs pieces.
  unitMismatch,
}

class CostLineResult {
  const CostLineResult({
    required this.line,
    required this.material,
    this.gap,
    this.low,
    this.usual,
    this.high,
  });

  final CostRecipeLine line;
  final CostMaterial? material;

  /// What is missing; null when the line has a cost.
  final CostGap? gap;
  final double? low;
  final double? usual;
  final double? high;

  bool get complete => gap == null;
}

class CostResult {
  const CostResult({
    required this.lines,
    required this.sellingPrice,
    required this.low,
    required this.usual,
    required this.high,
    required this.noRecipe,
  });

  final List<CostLineResult> lines;
  final double sellingPrice;

  /// Totals over the complete lines only. With gaps, they are a floor, not the full cost.
  final double low;
  final double usual;
  final double high;
  final bool noRecipe;

  List<CostLineResult> get incompleteLines => lines.where((line) => !line.complete).toList();

  bool get complete => !noRecipe && incompleteLines.isEmpty;

  /// Left from the selling price after the highest and lowest material cost.
  double get leftLow => sellingPrice - high;
  double get leftHigh => sellingPrice - low;
  double get leftUsual => sellingPrice - usual;
}

/// Prices one item's recipe. Each line costs amount × the material's latest unit price; the
/// low and high totals use each line's low/high amount, or its usual amount when not set.
/// Nothing is rounded here: round only for display, after summing.
CostResult calculateItemCost({
  required double sellingPrice,
  required List<CostRecipeLine> recipe,
  required Map<String, CostMaterial> materials,
}) {
  final results = <CostLineResult>[];
  var low = 0.0;
  var usual = 0.0;
  var high = 0.0;
  for (final line in recipe) {
    final result = _priceLine(line, materials[line.materialId]);
    results.add(result);
    if (!result.complete) continue;
    low += result.low ?? 0;
    usual += result.usual ?? 0;
    high += result.high ?? 0;
  }
  return CostResult(
    lines: List.unmodifiable(results),
    sellingPrice: sellingPrice,
    low: low,
    usual: usual,
    high: high,
    noRecipe: recipe.isEmpty,
  );
}

CostLineResult _priceLine(CostRecipeLine line, CostMaterial? material) {
  CostLineResult gap(CostGap reason) => CostLineResult(line: line, material: material, gap: reason);
  if (material == null) return gap(CostGap.noMaterial);
  if (!line.unit.canConvertTo(material.priceUnit)) return gap(CostGap.unitMismatch);
  final price = material.unitPrice;
  if (price == null) return gap(CostGap.noPrice);
  final amount = line.amount;
  if (amount == null) return gap(CostGap.noAmount);
  double cost(double value) => (line.unit.convert(value, material.priceUnit) ?? 0) * price;
  return CostLineResult(
    line: line,
    material: material,
    low: cost(line.low ?? amount),
    usual: cost(amount),
    high: cost(line.high ?? amount),
  );
}
