/// Cost Calculator maths: material unit prices from dated purchases, and an item's
/// material cost range from its recipe on a day. Pure Dart, no Flutter.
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

/// The date part of [value], as a local date at midnight.
DateTime costDay(DateTime value) => DateTime(value.year, value.month, value.day);

/// One purchase of a material on [purchasedOn]: [packCount] packs of [packSize] [packUnit] for
/// [totalPaid].
class CostPurchase {
  const CostPurchase({
    this.id = '',
    this.materialId = '',
    required this.purchasedOn,
    required this.packCount,
    required this.packSize,
    required this.packUnit,
    required this.totalPaid,
  });

  final String id;
  final String materialId;

  /// The Tripoli day it was bought (a date; the time is ignored).
  final DateTime purchasedOn;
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
    this.stockQty,
    this.lossPercent = 0,
    this.lowAt,
  });

  final String id;
  final String name;
  final CostUnit priceUnit;

  /// How much is in stock, in [priceUnit]; may be below 0. Null = stock not tracked.
  final double? stockQty;

  /// Lost while working (spills, test shots, trimming), as a % of the recipe amount (0–100).
  final double lossPercent;

  /// Show "low" at or below this amount; null = low only at 0 or below.
  final double? lowAt;

  bool get tracksStock => stockQty != null;

  /// Tracked and at or below its low mark (0 when none is set).
  bool get isLow {
    final left = stockQty;
    return left != null && left <= (lowAt ?? 0);
  }

  /// A copy with the owner's edits. The stock amount is never edited here: it changes only with
  /// purchases, sales and counts.
  CostMaterial copyWith({String? name, CostUnit? priceUnit, double? lossPercent, double? Function()? lowAt}) => CostMaterial(
        id: id,
        name: name ?? this.name,
        priceUnit: priceUnit ?? this.priceUnit,
        stockQty: stockQty,
        lossPercent: lossPercent ?? this.lossPercent,
        lowAt: lowAt == null ? this.lowAt : lowAt(),
      );
}

/// A material's price per its price unit on some day.
class CostPrice {
  const CostPrice({required this.unitPrice, required this.since, required this.estimated});

  final double unitPrice;

  /// The day of the purchase the price comes from.
  final DateTime since;

  /// True when nothing was bought on or before the day asked about, so the first later
  /// purchase stands in for it.
  final bool estimated;
}

/// Every purchase of every material, for the price "at that time": a sale on a day uses the
/// last purchase on or before that day. Purchases of one material on the same day count as
/// one (total paid ÷ total received).
class CostPriceBook {
  CostPriceBook(Iterable<CostPurchase> purchases) {
    for (final purchase in purchases) {
      (_byMaterial[purchase.materialId] ??= []).add(purchase);
    }
    for (final list in _byMaterial.values) {
      list.sort((a, b) => costDay(a.purchasedOn).compareTo(costDay(b.purchasedOn)));
    }
  }

  static final empty = CostPriceBook(const []);

  final _byMaterial = <String, List<CostPurchase>>{};

  /// [materialId]'s purchases, newest first.
  List<CostPurchase> purchasesOf(String materialId) => List.unmodifiable((_byMaterial[materialId] ?? const []).reversed);

  /// Every day something was bought, oldest first.
  List<DateTime> get purchaseDays {
    final days = {for (final list in _byMaterial.values) for (final purchase in list) costDay(purchase.purchasedOn)};
    return days.toList()..sort();
  }

  /// [material]'s price on [day]; null when it has no valid purchase in its unit family.
  CostPrice? priceOn(CostMaterial material, DateTime day) {
    final valid = [
      for (final purchase in _byMaterial[material.id] ?? const <CostPurchase>[])
        if (purchase.unitPrice(material.priceUnit) != null) purchase,
    ];
    if (valid.isEmpty) return null;
    final date = costDay(day);
    final before = valid.where((purchase) => !costDay(purchase.purchasedOn).isAfter(date));
    final estimated = before.isEmpty;
    final pick = costDay(estimated ? valid.first.purchasedOn : before.last.purchasedOn);
    var paid = 0.0;
    var received = 0.0;
    for (final purchase in valid) {
      if (costDay(purchase.purchasedOn) != pick) continue;
      paid += purchase.totalPaid;
      received += purchase.packUnit.convert(purchase.received, material.priceUnit) ?? 0;
    }
    if (received <= 0) return null;
    return CostPrice(unitPrice: paid / received, since: pick, estimated: estimated);
  }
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
    this.price,
  });

  final CostRecipeLine line;
  final CostMaterial? material;

  /// The material's price used; null when the line has no price.
  final CostPrice? price;

  /// What is missing; null when the line has a cost.
  final CostGap? gap;
  final double? low;
  final double? usual;
  final double? high;

  bool get complete => gap == null;

  /// Priced from a purchase made after the day asked about.
  bool get estimated => price?.estimated ?? false;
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

  /// Some line is priced from a purchase made after the day asked about.
  bool get estimated => lines.any((line) => line.estimated);

  /// Left from the selling price after the highest and lowest material cost.
  double get leftLow => sellingPrice - high;
  double get leftHigh => sellingPrice - low;
  double get leftUsual => sellingPrice - usual;
}

/// Prices one item's recipe on [day]. Each line costs amount × the material's unit price on that
/// day ([CostPriceBook.priceOn]); the low and high totals use each line's low/high amount, or
/// its usual amount when not set. Nothing is rounded here: round only for display, after summing.
CostResult calculateItemCost({
  required double sellingPrice,
  required List<CostRecipeLine> recipe,
  required Map<String, CostMaterial> materials,
  required CostPriceBook prices,
  required DateTime day,
}) {
  final results = <CostLineResult>[];
  var low = 0.0;
  var usual = 0.0;
  var high = 0.0;
  for (final line in recipe) {
    final result = _priceLine(line, materials[line.materialId], prices, day);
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

CostLineResult _priceLine(CostRecipeLine line, CostMaterial? material, CostPriceBook prices, DateTime day) {
  CostLineResult gap(CostGap reason) => CostLineResult(line: line, material: material, gap: reason);
  if (material == null) return gap(CostGap.noMaterial);
  if (!line.unit.canConvertTo(material.priceUnit)) return gap(CostGap.unitMismatch);
  final price = prices.priceOn(material, day);
  if (price == null) return gap(CostGap.noPrice);
  final amount = line.amount;
  if (amount == null) return gap(CostGap.noAmount);
  double cost(double value) => (line.unit.convert(value, material.priceUnit) ?? 0) * price.unitPrice;
  return CostLineResult(
    line: line,
    material: material,
    price: price,
    low: cost(line.low ?? amount),
    usual: cost(amount),
    high: cost(line.high ?? amount),
  );
}
