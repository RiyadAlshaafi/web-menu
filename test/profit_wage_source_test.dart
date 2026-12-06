import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';
import 'package:menu_web_v1/core/profit_report.dart';
import 'package:menu_web_v1/core/sales_report.dart';
import 'package:menu_web_v1/data/cost_repository.dart';

final _march = DateTime(2026, 3);
final _april = DateTime(2026, 4);

/// Till expenses of one type in a month's report. [id] is the category id (null for old rows).
ReportExpenseGroup _expense(String key, double total, {String? id, String name = '', String? employeeId}) => ReportExpenseGroup(
  typeKey: key,
  typeId: id,
  typeEn: name,
  typeAr: '',
  employeeId: employeeId,
  employee: employeeId ?? '',
  count: 1,
  total: total,
);

/// The cashier records wages under the café's "Salaries" type, whose id is 'wage-cat'.
final _cashierWages = _expense('wage-cat', 30, id: 'wage-cat', name: 'Salaries', employeeId: 'sara');

CostFixedCost _fixed(String id, CostFixedKind kind, double amount) =>
    CostFixedCost(id: id, name: id, kind: kind, monthlyAmount: amount, startsOn: DateTime(2026, 1));

final _manualWages = _fixed('wages', CostFixedKind.wages, 40);

const _automatic = CostWageChoice(source: CostWageSource.automatic, categoryId: 'wage-cat');
const _manual = CostWageChoice(source: CostWageSource.manual, categoryId: 'wage-cat');

/// Sales of [sales] a month with no materials, so [ProfitTotals.left] is what remains after wages
/// and other costs.
ProfitReport _report({
  required List<ReportExpenseGroup> expenses,
  required List<CostFixedCost> fixed,
  CostWageChoice? wages,
  Set<String> excluded = const {'withdrawal'},
  List<DateTime>? months,
  double sales = 100,
  int itemsSold = 10,
}) {
  final shown = months ?? [_march];
  return buildProfitReport(
    months: shown,
    monthReports: {
      for (final month in shown)
        month: SalesReport(
          from: month,
          to: month,
          salesCount: 1,
          salesTotal: sales,
          voidCount: 0,
          voidTotal: 0,
          methods: const [],
          expenses: expenses,
        ),
    },
    periods: [
      for (final month in shown)
        DishSalesPeriod(
          from: month,
          to: month,
          dishes: [ReportDish(id: 'tea', name: 'Tea', qty: itemsSold, total: sales)],
        ),
    ],
    materials: const [],
    lines: const [],
    prices: CostPriceBook.empty,
    fixedCosts: fixed,
    excludedExpenseKeys: excluded,
    wages: wages,
  );
}

void main() {
  group('100 before wages, 30 of cashier wages, 40 of manual wages', () {
    test('Automatic uses the cashier wages and leaves out manual wages: 70', () {
      final total = _report(expenses: [_cashierWages], fixed: [_manualWages], wages: _automatic).total;
      expect(total.tillCosts, 30);
      expect(total.fixedCosts, 0);
      expect(total.left, 70);
    });

    test('Manual uses the manual wages and leaves out the cashier wage type: 60', () {
      final total = _report(expenses: [_cashierWages], fixed: [_manualWages], wages: _manual).total;
      expect(total.tillCosts, 0);
      expect(total.fixedCosts, 40);
      expect(total.left, 60);
    });

    test('neither choice counts wages twice (never 30)', () {
      for (final choice in [_automatic, _manual]) {
        expect(
          _report(expenses: [_cashierWages], fixed: [_manualWages], wages: choice).total.left,
          isNot(30),
          reason: '$choice',
        );
      }
    });

    test('until the owner chooses, results stay as they were: both count, 30', () {
      final total = _report(expenses: [_cashierWages], fixed: [_manualWages]).total;
      expect(total.tillCosts, 30);
      expect(total.fixedCosts, 40);
      expect(total.left, 30);
    });
  });

  test('rent, other monthly costs and other counted till expenses never change with the choice', () {
    final fixed = [
      _manualWages,
      _fixed('rent', CostFixedKind.rent, 20),
      _fixed('power', CostFixedKind.electricity, 7),
      _fixed('tawla', CostFixedKind.tawla, 3),
    ];
    final expenses = [_cashierWages, _expense('cafe-cat', 5, id: 'cafe-cat', name: 'Café Expense')];
    final legacy = _report(expenses: expenses, fixed: fixed).total;
    final automatic = _report(expenses: expenses, fixed: fixed, wages: _automatic).total;
    final manual = _report(expenses: expenses, fixed: fixed, wages: _manual).total;

    expect(legacy.left, 100 - 30 - 5 - 40 - 20 - 7 - 3);
    expect(automatic.tillCosts, 35);
    expect(automatic.fixedCosts, 30, reason: 'rent, electricity and Tawla stay; manual wages go');
    expect(automatic.left, 100 - 30 - 5 - 30);
    expect(manual.tillCosts, 5, reason: 'the café expense stays; the cashier wages go');
    expect(manual.fixedCosts, 70);
    expect(manual.left, 100 - 5 - 70);
  });

  test('types the owner left out stay out in both modes; the wage type follows the choice', () {
    final expenses = [
      _cashierWages,
      _expense('stock-cat', 80, id: 'stock-cat', name: 'Stock purchases'),
      _expense('withdrawal', 50, name: 'Cash Withdrawal'),
    ];
    // The owner had unticked the wage type and ticked nothing else out but stock and withdrawals.
    const excluded = {'withdrawal', 'stock-cat', 'wage-cat'};
    final automatic = _report(expenses: expenses, fixed: [_manualWages], wages: _automatic, excluded: excluded).total;
    expect(automatic.tillCosts, 30, reason: 'Automatic counts the cashier wages even when unticked; stock and withdrawals stay out');
    expect(automatic.left, 70);

    final manual = _report(expenses: expenses, fixed: [_manualWages], wages: _manual, excluded: const {'withdrawal', 'stock-cat'}).total;
    expect(manual.tillCosts, 0, reason: 'Manual leaves the cashier wages out even when ticked');
    expect(manual.left, 60);

    final legacy = _report(expenses: expenses, fixed: [_manualWages], excluded: excluded).total;
    expect(legacy.tillCosts, 0, reason: 'before a choice, the old exclusions alone decide');
    expect(legacy.left, 60);
  });

  test('wages are found by the chosen category id, not by a name or an employee tag', () {
    final expenses = [
      // Renamed since: still the chosen category.
      _expense('wage-cat', 30, id: 'wage-cat', name: 'Staff pay', employeeId: 'sara'),
      // Named like wages and tagged with an employee, but another category: an ordinary expense.
      _expense('bonus-cat', 12, id: 'bonus-cat', name: 'Wages', employeeId: 'sara'),
      _expense('taxi-cat', 4, id: 'taxi-cat', name: 'Taxi', employeeId: 'omar'),
    ];
    final manual = _report(expenses: expenses, fixed: [_manualWages], wages: _manual).total;
    expect(manual.tillCosts, 16, reason: 'only the chosen category is left out');
    final automatic = _report(expenses: expenses, fixed: [_manualWages], wages: _automatic).total;
    expect(automatic.tillCosts, 46);
    expect(automatic.fixedCosts, 0);
    expect(_automatic.isCashierWages(expenses[1]), isFalse);
    expect(_automatic.isCashierWages(_expense('withdrawal', 1)), isFalse, reason: 'old rows with no category never match');
  });

  test('the choice applies to every month in the report range, and to each item share', () {
    final report = _report(expenses: [_cashierWages], fixed: [_manualWages], wages: _automatic, months: [_march, _april]);
    expect([for (final month in report.months) month.left], [70, 70]);
    expect(report.total.left, 140);
    final tea = report.items.single;
    expect(tea.overheadShare, 60, reason: '30 of cashier wages a month, shared over that month');
    expect(tea.left, 140);

    final manual = _report(expenses: [_cashierWages], fixed: [_manualWages], wages: _manual, months: [_march, _april]);
    expect([for (final month in manual.months) month.left], [60, 60]);
    expect(manual.items.single.overheadShare, 80);
  });

  group('the saved row (online and offline use the same columns)', () {
    test('a chosen source and category are written and read back', () {
      const settings = CostSettings(excludedExpenseKeys: {'withdrawal', 'stock-cat'}, wages: _manual);
      final row = CostRows.settings(settings, 'cafe-1');
      expect(row['restaurant_id'], 'cafe-1');
      expect(row['wage_source'], 'manual');
      expect(row['wage_category_id'], 'wage-cat');
      final back = CostRows.toSettings(row);
      expect(back.wages, _manual);
      expect(back.excludedExpenseKeys, {'withdrawal', 'stock-cat'});
    });

    test('rows from before the choice read as not chosen, keeping the old results', () {
      expect(CostRows.toSettings(null).wages, isNull);
      expect(
        CostRows.toSettings({
          'excluded_expense_keys': ['withdrawal'],
        }).wages,
        isNull,
      );
      expect(
        CostRows.toSettings({
          'excluded_expense_keys': ['withdrawal'],
          'wage_source': null,
          'wage_category_id': null,
        }).wages,
        isNull,
      );
      final unchosen = CostRows.settings(const CostSettings(excludedExpenseKeys: {'withdrawal'}), null);
      expect(unchosen['wage_source'], isNull);
      expect(unchosen['wage_category_id'], isNull);
    });

    test('half a choice or an unknown source is ignored', () {
      expect(CostRows.toSettings({'wage_source': 'automatic'}).wages, isNull);
      expect(CostRows.toSettings({'wage_category_id': 'wage-cat'}).wages, isNull);
      expect(CostRows.toSettings({'wage_source': 'both', 'wage_category_id': 'wage-cat'}).wages, isNull);
      expect(CostRows.toSettings({'wage_source': 'automatic', 'wage_category_id': ''}).wages, isNull);
    });

    test('changing the types left out keeps the wage choice', () {
      const settings = CostSettings(excludedExpenseKeys: {'withdrawal'}, wages: _automatic);
      final changed = settings.copyWith(excludedExpenseKeys: () => {'withdrawal', 'stock-cat'});
      expect(changed.wages, _automatic);
      expect(changed.excludedExpenseKeys, {'withdrawal', 'stock-cat'});
    });
  });
}
