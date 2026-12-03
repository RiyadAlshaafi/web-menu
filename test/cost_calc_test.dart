import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';

const _beans = CostMaterial(
  id: 'beans',
  name: 'Coffee beans',
  priceUnit: CostUnit.kg,
  purchase: CostPurchase(packCount: 2, packSize: 1, packUnit: CostUnit.kg, totalPaid: 80),
);

const _milk = CostMaterial(
  id: 'milk',
  name: 'Milk',
  priceUnit: CostUnit.l,
  purchase: CostPurchase(packCount: 12, packSize: 1000, packUnit: CostUnit.ml, totalPaid: 60),
);

const _cups = CostMaterial(
  id: 'cups',
  name: 'Cups',
  priceUnit: CostUnit.piece,
  purchase: CostPurchase(packCount: 1, packSize: 50, packUnit: CostUnit.piece, totalPaid: 10),
);

const _sugar = CostMaterial(id: 'sugar', name: 'Sugar', priceUnit: CostUnit.kg);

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
      const purchase = CostPurchase(packCount: 2, packSize: 1, packUnit: CostUnit.kg, totalPaid: 80);
      expect(purchase.received, 2);
      expect(purchase.unitPrice(CostUnit.kg), 40);
      expect(purchase.unitPrice(CostUnit.g), closeTo(0.04, 1e-12));
    });

    test('packs in mL priced per litre', () {
      const purchase = CostPurchase(packCount: 6, packSize: 500, packUnit: CostUnit.ml, totalPaid: 15);
      expect(purchase.unitPrice(CostUnit.l), closeTo(5, 1e-12));
    });

    test('decimal pack sizes', () {
      const purchase = CostPurchase(packCount: 3, packSize: 0.25, packUnit: CostUnit.kg, totalPaid: 7.5);
      expect(purchase.unitPrice(CostUnit.kg), closeTo(10, 1e-12));
    });

    test('is null across unit families or for invalid input', () {
      const volume = CostPurchase(packCount: 1, packSize: 1, packUnit: CostUnit.l, totalPaid: 5);
      expect(volume.unitPrice(CostUnit.kg), isNull);
      const noPacks = CostPurchase(packCount: 0, packSize: 1, packUnit: CostUnit.kg, totalPaid: 5);
      expect(noPacks.unitPrice(CostUnit.kg), isNull);
      const negative = CostPurchase(packCount: 1, packSize: 1, packUnit: CostUnit.kg, totalPaid: -1);
      expect(negative.unitPrice(CostUnit.kg), isNull);
    });

    test('a free purchase costs zero', () {
      const free = CostPurchase(packCount: 1, packSize: 1, packUnit: CostUnit.kg, totalPaid: 0);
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
      );
      expect(result.complete, isTrue);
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
      final result = calculateItemCost(sellingPrice: 5, recipe: const [], materials: const {});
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
      );
      expect(result.leftUsual, closeTo(-0.22, 1e-9));
    });

    test('keeps full precision until display', () {
      // 1 kg for 3 → 0.003/g; 7 lines of 1 g sum to 0.021, not 7 × rounded 0.003.
      const thirds = CostMaterial(
        id: 'x',
        name: 'X',
        priceUnit: CostUnit.kg,
        purchase: CostPurchase(packCount: 3, packSize: 1, packUnit: CostUnit.kg, totalPaid: 10),
      );
      final result = calculateItemCost(
        sellingPrice: 1,
        recipe: [_line('x', CostUnit.g, amount: 1)],
        materials: _all([thirds]),
      );
      expect(result.usual, closeTo(10 / 3000, 1e-15));
    });
  });
}
