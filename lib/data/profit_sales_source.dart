import '../core/cost_calc.dart';
import '../core/profit_report.dart';
import '../core/sales_report.dart';
import 'app_database.dart';
import 'error_codes.dart';

/// The sales the profit report needs: online from the café's server, offline from every sale
/// saved on this PC (both through [AppDatabase]). Tests pass a fake.
abstract interface class ProfitSalesSource {
  factory ProfitSalesSource(AppDatabase db) => _DbProfitSales(db);

  /// Sales and expenses of the Tripoli days [from] to [to].
  Future<({SalesReport? report, String? error})> monthReport(DateTime from, DateTime to);

  /// Dishes sold from [from] to [to], cut at [breaks] ([AppDatabase.dishSalesByPeriod]).
  Future<({List<DishSalesPeriod>? periods, String? error})> dishPeriods(DateTime from, DateTime to, List<DateTime> breaks);
}

class _DbProfitSales implements ProfitSalesSource {
  _DbProfitSales(this._db);

  final AppDatabase _db;

  @override
  Future<({SalesReport? report, String? error})> monthReport(DateTime from, DateTime to) => _db.salesReport(from, to, withDishes: false);

  @override
  Future<({List<DishSalesPeriod>? periods, String? error})> dishPeriods(DateTime from, DateTime to, List<DateTime> breaks) =>
      _db.dishSalesByPeriod(from, to, breaks);
}

/// Loads the sales of every month from [from]'s to [to]'s (up to [today]) and builds the profit
/// report: a period starts on each month start and each purchase day, so each sale is costed at
/// the price of its time.
Future<({ProfitReport? report, String? error})> loadProfitReport({
  required ProfitSalesSource sales,
  required DateTime from,
  required DateTime to,
  required DateTime today,
  required List<CostMaterial> materials,
  required List<CostRecipeLine> lines,
  required CostPriceBook prices,
  required List<CostFixedCost> fixedCosts,
  required Set<String> excludedExpenseKeys,
  CostWageChoice? wages,
  String Function(ReportDish dish)? nameOf,
}) async {
  final day = costDay(today);
  final months = [
    for (final month in monthsBetween(from, to))
      if (!month.isAfter(day)) month,
  ];
  if (months.isEmpty) return (report: null, error: ErrorCodes.failed);
  DateTime monthEnd(DateTime month) {
    final end = DateTime(month.year, month.month + 1, 0);
    return end.isAfter(day) ? day : end;
  }

  final first = months.first;
  final last = monthEnd(months.last);
  final breaks = [
    ...months,
    for (final purchased in prices.purchaseDays)
      if (purchased.isAfter(first) && !purchased.isAfter(last)) purchased,
  ];
  final results = await Future.wait([
    sales.dishPeriods(first, last, breaks),
    for (final month in months) sales.monthReport(month, monthEnd(month)),
  ]);
  final periods = results.first as ({List<DishSalesPeriod>? periods, String? error});
  final dishPeriods = periods.periods;
  if (dishPeriods == null) return (report: null, error: periods.error ?? ErrorCodes.failed);
  final reports = <DateTime, SalesReport>{};
  for (var i = 0; i < months.length; i++) {
    final result = results[i + 1] as ({SalesReport? report, String? error});
    final report = result.report;
    if (report == null) return (report: null, error: result.error ?? ErrorCodes.failed);
    reports[months[i]] = report;
  }
  return (
    report: buildProfitReport(
      months: months,
      monthReports: reports,
      periods: dishPeriods,
      materials: materials,
      lines: lines,
      prices: prices,
      fixedCosts: fixedCosts,
      excludedExpenseKeys: excludedExpenseKeys,
      wages: wages,
      nameOf: nameOf,
    ),
    error: null,
  );
}
