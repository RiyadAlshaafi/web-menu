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

/// Smallest amount of sales between counts that a loss % is suggested from: a few sales and one
/// spilled bag would suggest a silly number.
const _minSoldForSuggestion = 0.0001;

/// The loss % that would have matched the owner's counts, or null until there are two counts
/// with sales between them. [moves] are one material's moves (any order); sales already include
/// [currentLoss], so they are taken back to the recipe amount first. A count above what was
/// expected lowers the suggestion; it never goes below 0 or above 100.
double? suggestLossPercent(List<CostStockMove> moves, double currentLoss) {
  final sorted = [...moves]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  final firstCount = sorted.indexWhere((move) => move.kind == CostStockMoveKind.count && move.counted != null);
  if (firstCount < 0) return null;
  var sold = 0.0;
  var lost = 0.0;
  var soldSinceCount = 0.0;
  var counts = 0;
  for (final move in sorted.skip(firstCount + 1)) {
    switch (move.kind) {
      case CostStockMoveKind.sale:
      case CostStockMoveKind.split:
        soldSinceCount -= move.change;
      case CostStockMoveKind.count:
        final difference = move.difference;
        if (difference == null) {
          // Tracking started again: what came before no longer adds up.
          sold = 0;
          lost = 0;
          counts = 0;
        } else {
          sold += soldSinceCount;
          lost -= difference;
          counts++;
        }
        soldSinceCount = 0;
      case CostStockMoveKind.purchase:
        break;
    }
  }
  if (counts == 0 || sold < _minSoldForSuggestion) return null;
  final recipe = sold / (1 + currentLoss / 100);
  final percent = ((sold + lost) / recipe - 1) * 100;
  return (percent.clamp(0, 100) * 10).roundToDouble() / 10;
}
