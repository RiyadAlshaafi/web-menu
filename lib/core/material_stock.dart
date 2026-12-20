/// Material stock maths (plan 014), the same rules as the server's
/// 20261220120000_material_stock.sql: a sale takes recipe amount × qty × (1 + loss %) of each
/// tracked material, a purchase adds what it received, and amounts are kept to 4 decimals in the
/// material's own unit. Pure Dart, no Flutter.
library;

import 'cost_calc.dart';

/// Most a stock amount may be, either way; the database refuses more.
const maxStockAmount = 1000000000.0;

/// Stock amounts keep 4 decimals (0.1 g of a kg material).
double roundStock(double value) => (value * 10000).roundToDouble() / 10000;

/// [value] rounded and kept within ±[maxStockAmount].
double clampStock(double value) => roundStock(value.clamp(-maxStockAmount, maxStockAmount).toDouble());

/// What one serving of [line] uses: the usual amount, else the middle of low and high, else
/// whichever of them is set. Null when the line has no amount.
double? recipeStockAmount(CostRecipeLine line) {
  final low = line.low;
  final high = line.high;
  return line.amount ?? (low != null && high != null ? (low + high) / 2 : low ?? high);
}

/// How much of [material] selling [qty] of [line]'s dish uses, in the material's unit, loss
/// included. Null when the line has no amount or its unit is weight vs volume vs pieces.
double? materialUse(CostRecipeLine line, CostMaterial material, int qty) {
  final amount = recipeStockAmount(line);
  if (amount == null || qty <= 0) return null;
  final inPriceUnit = line.unit.convert(amount, material.priceUnit);
  if (inPriceUnit == null) return null;
  final used = roundStock(inPriceUnit * qty * (1 + material.lossPercent / 100));
  return used > 0 ? used : null;
}

/// What [purchase] received, in [priceUnit]. Null across unit families.
double? purchaseReceived(CostPurchase purchase, CostUnit priceUnit) {
  final received = purchase.packUnit.convert(purchase.received, priceUnit);
  return received == null ? null : roundStock(received);
}

/// Why a material's stock changed. [key] is stored in the database, so never rename one.
enum CostStockMoveKind {
  /// A dish sold.
  sale('sale'),

  /// Part of a line moved to a split bill (gives back what the copy takes again).
  split('split'),

  /// A purchase received, corrected or deleted.
  purchase('purchase'),

  /// The owner counted what is there.
  count('count');

  const CostStockMoveKind(this.key);

  final String key;

  static CostStockMoveKind? fromKey(Object? key) {
    for (final kind in values) {
      if (kind.key == key) return kind;
    }
    return null;
  }
}

/// One change of a material's stock, newest last.
class CostStockMove {
  const CostStockMove({
    required this.id,
    required this.materialId,
    required this.kind,
    required this.change,
    required this.createdAt,
    this.stockAfter,
    this.orderLineId,
    this.purchaseId,
    this.expected,
    this.counted,
  });

  final String id;
  final String materialId;
  final CostStockMoveKind kind;

  /// Signed, in the material's unit: negative = taken.
  final double change;
  final DateTime createdAt;
  final double? stockAfter;
  final String? orderLineId;
  final String? purchaseId;

  /// For a count: what the app expected (null = tracking started) and what was counted.
  final double? expected;
  final double? counted;

  /// For a count: counted − expected (negative = lost). Null when tracking started.
  double? get difference {
    final was = expected;
    final now = counted;
    return was == null || now == null ? null : roundStock(now - was);
  }
}

/// The result of counting a material.
typedef CostCountResult = ({double? expected, double? difference, String? error});
