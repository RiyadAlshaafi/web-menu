import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';
import 'package:menu_web_v1/core/material_stock.dart';

const _beans = CostMaterial(id: 'beans', name: 'Beans', priceUnit: CostUnit.kg, stockQty: 1, lossPercent: 10);
const _milk = CostMaterial(id: 'milk', name: 'Milk', priceUnit: CostUnit.l, stockQty: 2);

void main() {
  group('materialUse', () {
    test('converts grams to the material kilos and adds the loss %', () {
      const line = CostRecipeLine(id: 'a', menuItemId: 'latte', materialId: 'beans', unit: CostUnit.g, amount: 18);
      // 2 × 18 g × 1.1 = 39.6 g = 0.0396 kg.
      expect(materialUse(line, _beans, 2), 0.0396);
    });

    test('converts millilitres to litres with no loss', () {
      const line = CostRecipeLine(id: 'b', menuItemId: 'latte', materialId: 'milk', unit: CostUnit.ml, amount: 200);
      expect(materialUse(line, _milk, 3), 0.6);
    });

    test('uses the middle of low and high when the usual amount is empty', () {
      const line = CostRecipeLine(id: 'c', menuItemId: 'latte', materialId: 'milk', unit: CostUnit.ml, low: 100, high: 300);
      expect(recipeStockAmount(line), 200);
      expect(materialUse(line, _milk, 1), 0.2);
    });

    test('takes nothing for a line with no amount, units that do not convert or no dishes', () {
      const empty = CostRecipeLine(id: 'd', menuItemId: 'latte', materialId: 'milk', unit: CostUnit.ml);
      const grams = CostRecipeLine(id: 'e', menuItemId: 'latte', materialId: 'milk', unit: CostUnit.g, amount: 5);
      const ml = CostRecipeLine(id: 'f', menuItemId: 'latte', materialId: 'milk', unit: CostUnit.ml, amount: 5);
      expect(materialUse(empty, _milk, 1), isNull);
      expect(materialUse(grams, _milk, 1), isNull);
      expect(materialUse(ml, _milk, 0), isNull);
    });
  });

  test('a purchase received is counted in the material unit', () {
    final purchase = CostPurchase(
      id: 'p',
      materialId: 'beans',
      purchasedOn: DateTime(2026, 12, 20),
      packCount: 2,
      packSize: 500,
      packUnit: CostUnit.g,
      totalPaid: 40,
    );
    expect(purchaseReceived(purchase, CostUnit.kg), 1);
    expect(purchaseReceived(purchase, CostUnit.l), isNull);
  });

  test('a material is low at or below its mark, or at 0 without one', () {
    expect(const CostMaterial(id: 'x', name: 'X', priceUnit: CostUnit.kg).isLow, isFalse);
    expect(const CostMaterial(id: 'x', name: 'X', priceUnit: CostUnit.kg, stockQty: 0).isLow, isTrue);
    expect(const CostMaterial(id: 'x', name: 'X', priceUnit: CostUnit.kg, stockQty: 0.5, lowAt: 1).isLow, isTrue);
    expect(const CostMaterial(id: 'x', name: 'X', priceUnit: CostUnit.kg, stockQty: 2, lowAt: 1).isLow, isFalse);
  });

  test('copyWith keeps the stock and loss % unless changed', () {
    final renamed = _beans.copyWith(name: 'Coffee');
    expect(renamed.stockQty, 1);
    expect(renamed.lossPercent, 10);
    expect(renamed.copyWith(lowAt: () => 0.2).lowAt, 0.2);
  });

  test('a count move knows its difference', () {
    final move = CostStockMove(
      id: 'm',
      materialId: 'beans',
      kind: CostStockMoveKind.count,
      change: -0.1,
      createdAt: DateTime.utc(2026, 12, 20),
      expected: 1,
      counted: 0.9,
    );
    expect(move.difference, -0.1);
  });
}
