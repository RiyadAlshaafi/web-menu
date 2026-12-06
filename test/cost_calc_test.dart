import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';

const _beans = CostMaterial(id: 'beans', name: 'Coffee beans', priceUnit: CostUnit.kg);
const _milk = CostMaterial(id: 'milk', name: 'Milk', priceUnit: CostUnit.l);
const _cups = CostMaterial(id: 'cups', name: 'Cups', priceUnit: CostUnit.piece);
const _sugar = CostMaterial(id: 'sugar', name: 'Sugar', priceUnit: CostUnit.kg);

final _day = DateTime(2026, 3, 1);

CostPurchase _buy(String material, DateTime on, double packs, double size, CostUnit unit, double paid) => CostPurchase(
      id: '$material-${on.toIso8601String()}-$paid',
      materialId: material,
      purchasedOn: on,
      packCount: packs,
      packSize: size,
      packUnit: unit,
      totalPaid: paid,
    );

/// Beans 40/kg, milk 5/L, cups 0.20 each; no sugar bought.
final _prices = CostPriceBook([
  _buy('beans', DateTime(2026, 1, 5), 2, 1, CostUnit.kg, 80),
  _buy('milk', DateTime(2026, 1, 5), 12, 1000, CostUnit.ml, 60),
  _buy('cups', DateTime(2026, 1, 5), 1, 50, CostUnit.piece, 10),
]);

CostPurchase _plain(double packs, double size, CostUnit unit, double paid) => _buy('x', _day, packs, size, unit, paid);

CostRecipeLine _line(String material, CostUnit unit, {double? amount, double? low, double? high}) => CostRecipeLine(
      id: 'line-$material',
      menuItemId: 'latte',
      materialId: material,
      unit: unit,
      amount: amount,
      low: low,
      high: high,
    );

Map<String, CostMaterial> _all(List<CostMaterial> list) => {for (final m in list) m.id: m};

void main() {
  group('CostUnit', () {
    test('converts within a family', () {
      expect(CostUnit.kg.convert(1.5, CostUnit.g), 1500);
      expect(CostUnit.ml.convert(250, CostUnit.l), 0.25);
      expect(CostUnit.piece.convert(3, CostUnit.piece), 3);
    });

    test('never converts weight into volume or pieces', () {
      expect(CostUnit.kg.convert(1, CostUnit.l), isNull);
      expect(CostUnit.ml.convert(1, CostUnit.g), isNull);
      expect(CostUnit.g.convert(1, CostUnit.piece), isNull);
    });

    test('reads stored keys and rejects unknown ones', () {
      expect(CostUnit.fromKey('pc'), CostUnit.piece);
      expect(CostUnit.fromKey('l'), CostUnit.l);
      expect(CostUnit.fromKey('oz'), isNull);
      expect(CostUnit.fromKey(null), isNull);
    });

    test('lists only same-family units', () {
      expect(CostUnit.kg.sameFamily, [CostUnit.g, CostUnit.kg]);
      expect(CostUnit.piece.sameFamily, [CostUnit.piece]);
    });
  });

  group('CostPurchase.unitPrice', () {
    test('2 x 1 kg packs for 80 gives 40 per kg', () {
      final purchase = _plain(2, 1, CostUnit.kg, 80);
      expect(purchase.received, 2);
      expect(purchase.unitPrice(CostUnit.kg), 40);
      expect(purchase.unitPrice(CostUnit.g), closeTo(0.04, 1e-12));
    });

    test('packs in mL priced per litre', () {
      final purchase = _plain(6, 500, CostUnit.ml, 15);
      expect(purchase.unitPrice(CostUnit.l), closeTo(5, 1e-12));
    });

    test('decimal pack sizes', () {
      final purchase = _plain(3, 0.25, CostUnit.kg, 7.5);
      expect(purchase.unitPrice(CostUnit.kg), closeTo(10, 1e-12));
    });

    test('is null across unit families or for invalid input', () {
      final volume = _plain(1, 1, CostUnit.l, 5);
      expect(volume.unitPrice(CostUnit.kg), isNull);
      final noPacks = _plain(0, 1, CostUnit.kg, 5);
      expect(noPacks.unitPrice(CostUnit.kg), isNull);
      final negative = _plain(1, 1, CostUnit.kg, -1);
      expect(negative.unitPrice(CostUnit.kg), isNull);
    });

    test('a free purchase costs zero', () {
      final free = _plain(1, 1, CostUnit.kg, 0);
      expect(free.unitPrice(CostUnit.kg), 0);
    });
  });

  group('CostRecipeLine.amountsInOrder', () {
    test('accepts low <= usual <= high and missing values', () {
      expect(CostRecipeLine.amountsInOrder(amount: 18, low: 17, high: 20), isTrue);
      expect(CostRecipeLine.amountsInOrder(amount: 18), isTrue);
      expect(CostRecipeLine.amountsInOrder(), isTrue);
      expect(CostRecipeLine.amountsInOrder(low: 1, high: 1), isTrue);
    });

    test('rejects out-of-order or non-positive amounts', () {
      expect(CostRecipeLine.amountsInOrder(amount: 18, low: 19), isFalse);
      expect(CostRecipeLine.amountsInOrder(amount: 18, high: 17), isFalse);
      expect(CostRecipeLine.amountsInOrder(low: 5, high: 4), isFalse);
      expect(CostRecipeLine.amountsInOrder(amount: 0), isFalse);
      expect(CostRecipeLine.amountsInOrder(amount: -1), isFalse);
    });
  });

  group('calculateItemCost', () {
    test('prices each line and sums a low/usual/high range', () {
      final result = calculateItemCost(
        sellingPrice: 5,
        recipe: [
          _line('beans', CostUnit.g, amount: 18, low: 17, high: 20),
          _line('milk', CostUnit.ml, amount: 200),
          _line('cups', CostUnit.piece, amount: 1),
        ],
        materials: _all([_beans, _milk, _cups]),
        prices: _prices,
        day: _day,
      );
      expect(result.complete, isTrue);
      expect(result.estimated, isFalse);
      // Beans 40/kg: 17 g = 0.68, 18 g = 0.72, 20 g = 0.80. Milk 5/L: 200 mL = 1.00. Cup 0.20.
      expect(result.lines[0].low, closeTo(0.68, 1e-9));
      expect(result.lines[0].usual, closeTo(0.72, 1e-9));
      expect(result.lines[0].high, closeTo(0.80, 1e-9));
      expect(result.lines[1].usual, closeTo(1.0, 1e-9));
      expect(result.lines[2].usual, closeTo(0.2, 1e-9));
      expect(result.low, closeTo(1.88, 1e-9));
      expect(result.usual, closeTo(1.92, 1e-9));
      expect(result.high, closeTo(2.00, 1e-9));
      expect(result.leftLow, closeTo(3.00, 1e-9));
      expect(result.leftHigh, closeTo(3.12, 1e-9));
      expect(result.leftUsual, closeTo(3.08, 1e-9));
    });

    test('an item with no recipe is incomplete', () {
      final result = calculateItemCost(sellingPrice: 5, recipe: const [], materials: const {}, prices: _prices, day: _day);
      expect(result.noRecipe, isTrue);
      expect(result.complete, isFalse);
      expect(result.usual, 0);
    });

    test('names the missing price, amount, material and unit mismatch', () {
      final result = calculateItemCost(
        sellingPrice: 5,
        recipe: [
          _line('beans', CostUnit.g, amount: 18),
          _line('sugar', CostUnit.g, amount: 5),
          _line('milk', CostUnit.ml),
          _line('gone', CostUnit.g, amount: 1),
          _line('cups', CostUnit.g, amount: 1),
        ],
        materials: _all([_beans, _milk, _cups, _sugar]),
        prices: _prices,
        day: _day,
      );
      expect(result.complete, isFalse);
      expect(result.lines.map((line) => line.gap), [
        null,
        CostGap.noPrice,
        CostGap.noAmount,
        CostGap.noMaterial,
        CostGap.unitMismatch,
      ]);
      expect(result.incompleteLines.map((line) => line.line.materialId), ['sugar', 'milk', 'gone', 'cups']);
      // Totals cover only the priced line.
      expect(result.usual, closeTo(0.72, 1e-9));
    });

    test('a negative amount left shows the item sells below material cost', () {
      final result = calculateItemCost(
        sellingPrice: 0.5,
        recipe: [_line('beans', CostUnit.g, amount: 18)],
        materials: _all([_beans]),
        prices: _prices,
        day: _day,
      );
      expect(result.leftUsual, closeTo(-0.22, 1e-9));
    });

    test('keeps full precision until display', () {
      // 1 kg for 3 → 0.003/g; 7 lines of 1 g sum to 0.021, not 7 × rounded 0.003.
      const thirds = CostMaterial(id: 'x', name: 'X', priceUnit: CostUnit.kg);
      final result = calculateItemCost(
        sellingPrice: 1,
        recipe: [_line('x', CostUnit.g, amount: 1)],
        materials: _all([thirds]),
        prices: CostPriceBook([_plain(3, 1, CostUnit.kg, 10)]),
        day: _day,
      );
      expect(result.usual, closeTo(10 / 3000, 1e-15));
    });
  });

  group('CostPriceBook', () {
    // The owner's year: beans bought each quarter, dearer in April, the same in July, cheaper in
    // October; milk the same in April, dearer in July, cheaper in October.
    final year = CostPriceBook([
      _buy('beans', DateTime(2026, 1, 5), 2, 1, CostUnit.kg, 80),
      _buy('beans', DateTime(2026, 4, 2), 2, 1, CostUnit.kg, 100),
      _buy('beans', DateTime(2026, 7, 1), 4, 500, CostUnit.g, 100),
      _buy('beans', DateTime(2026, 10, 3), 2, 1, CostUnit.kg, 70),
      _buy('milk', DateTime(2026, 1, 5), 12, 1, CostUnit.l, 60),
      _buy('milk', DateTime(2026, 4, 2), 12, 1, CostUnit.l, 60),
      _buy('milk', DateTime(2026, 7, 1), 12, 1, CostUnit.l, 72),
      _buy('milk', DateTime(2026, 10, 3), 12, 1, CostUnit.l, 48),
    ]);

    double price(CostMaterial material, DateTime day) => year.priceOn(material, day)!.unitPrice;

    test('a sale uses the last purchase on or before its day', () {
      expect(price(_beans, DateTime(2026, 2, 10)), closeTo(40, 1e-9));
      expect(price(_beans, DateTime(2026, 5, 1)), closeTo(50, 1e-9));
      expect(price(_beans, DateTime(2026, 8, 1)), closeTo(50, 1e-9));
      expect(price(_beans, DateTime(2026, 10, 2)), closeTo(50, 1e-9));
      expect(price(_beans, DateTime(2026, 10, 3)), closeTo(35, 1e-9));
      expect(price(_beans, DateTime(2026, 12, 31)), closeTo(35, 1e-9));
      expect(price(_milk, DateTime(2026, 5, 1)), closeTo(5, 1e-9));
      expect(price(_milk, DateTime(2026, 8, 1)), closeTo(6, 1e-9));
      expect(price(_milk, DateTime(2026, 11, 1)), closeTo(4, 1e-9));
      expect(year.priceOn(_beans, DateTime(2026, 8, 1))!.since, DateTime(2026, 7, 1));
    });

    test('before the first purchase, the first purchase stands in and says so', () {
      final early = year.priceOn(_beans, DateTime(2025, 12, 20))!;
      expect(early.unitPrice, closeTo(40, 1e-9));
      expect(early.estimated, isTrue);
      expect(year.priceOn(_beans, DateTime(2026, 1, 5))!.estimated, isFalse);
    });

    test('no purchase at all means no price', () {
      expect(year.priceOn(_sugar, DateTime(2026, 6, 1)), isNull);
      expect(CostPriceBook.empty.priceOn(_beans, DateTime(2026, 6, 1)), isNull);
    });

    test('two purchases on one day count as one', () {
      final book = CostPriceBook([
        _buy('beans', DateTime(2026, 3, 1), 1, 1, CostUnit.kg, 40),
        _buy('beans', DateTime(2026, 3, 1), 1, 1, CostUnit.kg, 60),
      ]);
      expect(book.priceOn(_beans, DateTime(2026, 3, 2))!.unitPrice, closeTo(50, 1e-9));
    });

    test('a purchase in another unit family is ignored', () {
      final book = CostPriceBook([
        _buy('beans', DateTime(2026, 3, 1), 1, 1, CostUnit.kg, 40),
        _buy('beans', DateTime(2026, 4, 1), 1, 1, CostUnit.l, 999),
      ]);
      expect(book.priceOn(_beans, DateTime(2026, 5, 1))!.unitPrice, closeTo(40, 1e-9));
    });

    test('lists purchases newest first and every purchase day', () {
      expect(year.purchasesOf('beans').map((p) => p.purchasedOn.month), [10, 7, 4, 1]);
      expect(year.purchaseDays, [DateTime(2026, 1, 5), DateTime(2026, 4, 2), DateTime(2026, 7, 1), DateTime(2026, 10, 3)]);
    });

    test("a latte's cost follows the prices through the year", () {
      final recipe = [_line('beans', CostUnit.g, amount: 18), _line('milk', CostUnit.ml, amount: 200)];
      double latte(DateTime day) =>
          calculateItemCost(sellingPrice: 5, recipe: recipe, materials: _all([_beans, _milk]), prices: year, day: day).usual;
      // 18 g beans + 200 mL milk.
      expect(latte(DateTime(2026, 2, 1)), closeTo(0.72 + 1.0, 1e-9));
      expect(latte(DateTime(2026, 5, 1)), closeTo(0.90 + 1.0, 1e-9));
      expect(latte(DateTime(2026, 8, 1)), closeTo(0.90 + 1.2, 1e-9));
      expect(latte(DateTime(2026, 11, 1)), closeTo(0.63 + 0.8, 1e-9));
    });
  });
}
