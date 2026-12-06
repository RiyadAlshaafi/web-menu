import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';
import 'package:menu_web_v1/core/profit_report.dart';
import 'package:menu_web_v1/core/sales_report.dart';

final _march = DateTime(2026, 3);

ProfitReport _report(List<ReportDish> dishes, {double rent = 1000}) {
  final sales = dishes.fold(0.0, (sum, dish) => sum + dish.total);
  return buildProfitReport(
    months: [_march],
    monthReports: {
      _march: SalesReport(
        from: _march,
        to: _march,
        salesCount: 1,
        salesTotal: sales,
        voidCount: 0,
        voidTotal: 0,
        methods: const [],
        expenses: const [],
      ),
    },
    periods: [DishSalesPeriod(from: _march, to: _march, dishes: dishes)],
    materials: const [],
    lines: const [],
    prices: CostPriceBook.empty,
    fixedCosts: [
      CostFixedCost(
        id: 'rent',
        name: 'Rent',
        kind: CostFixedKind.rent,
        monthlyAmount: rent,
        startsOn: DateTime(2026, 1),
      ),
    ],
    excludedExpenseKeys: const {},
  );
}

ProfitItem _item(ProfitReport report, String id) =>
    report.items.firstWhere((item) => item.id == id);

void main() {
  test('costs are shared by sales money: a 5 tea carries far less rent than a 150 meal', () {
    // Arrange: 100 teas at 5 (500) and 100 meals at 150 (15,000); rent 1,000.
    const dishes = [
      ReportDish(id: 'tea', name: 'Tea', qty: 100, total: 500),
      ReportDish(id: 'meal', name: 'Meal', qty: 100, total: 15000),
    ];

    // Act
    final report = _report(dishes);

    // Assert: tea is 500 / 15,500 of sales, the meal 15,000 / 15,500.
    expect(
      _item(report, 'tea').overheadShare,
      closeTo(1000 * 500 / 15500, 1e-9),
    );
    expect(
      _item(report, 'meal').overheadShare,
      closeTo(1000 * 15000 / 15500, 1e-9),
    );
    expect(
      _item(report, 'tea').left,
      greaterThan(0),
      reason: 'a cheap item no longer looks like a loser',
    );
  });

  test(
    'every cost is shared out: the dish shares add up to the month costs',
    () {
      const dishes = [
        ReportDish(id: 'a', name: 'A', qty: 3, total: 45),
        ReportDish(id: 'b', name: 'B', qty: 7, total: 210),
        ReportDish(id: null, name: 'Old dish', qty: 2, total: 20),
      ];

      final report = _report(dishes, rent: 333);

      expect(
        report.items.fold(0.0, (sum, item) => sum + item.overheadShare),
        closeTo(333, 1e-9),
      );
      expect(report.unsharedOverhead, 0);
    },
  );

  test(
    'a month whose dishes were all free falls back to sharing by items sold',
    () {
      const dishes = [
        ReportDish(id: 'a', name: 'A', qty: 1, total: 0),
        ReportDish(id: 'b', name: 'B', qty: 3, total: 0),
      ];

      final report = _report(dishes, rent: 100);

      expect(_item(report, 'a').overheadShare, closeTo(25, 1e-9));
      expect(_item(report, 'b').overheadShare, closeTo(75, 1e-9));
    },
  );
}
