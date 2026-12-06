/// Profit report maths: monthly sales against material costs at the price of the time, till
/// expenses the owner counts, and monthly costs paid outside the till; each dish's share of
/// them. Pure Dart, no Flutter.
library;

import '../models/models.dart';
import 'cost_calc.dart';
import 'sales_report.dart';

/// What a monthly cost is for. [key] is stored in the database, so never rename one.
enum CostFixedKind {
  rent('rent'),
  electricity('electricity'),
  wages('wages'),
  tawla('tawla'),
  other('other');

  const CostFixedKind(this.key);

  final String key;

  static CostFixedKind fromKey(String? key) =>
      values.firstWhere((kind) => kind.key == key, orElse: () => other);
}

/// The first day of [value]'s month.
DateTime monthOf(DateTime value) => DateTime(value.year, value.month);

/// A cost paid every month outside the till, from [startsOn] to [endsOn] (first days of months,
/// both included; [endsOn] null means still paid).
class CostFixedCost {
  const CostFixedCost({
    required this.id,
    required this.name,
    required this.kind,
    required this.monthlyAmount,
    required this.startsOn,
    this.endsOn,
  });

  final String id;
  final String name;
  final CostFixedKind kind;
  final double monthlyAmount;
  final DateTime startsOn;
  final DateTime? endsOn;

  bool activeIn(DateTime month) {
    final start = monthOf(month);
    final end = endsOn;
    return !start.isBefore(monthOf(startsOn)) &&
        (end == null || !start.isAfter(monthOf(end)));
  }

  CostFixedCost copyWith({
    double? monthlyAmount,
    DateTime? startsOn,
    DateTime? Function()? endsOn,
    String? id,
  }) => CostFixedCost(
    id: id ?? this.id,
    name: name,
    kind: kind,
    monthlyAmount: monthlyAmount ?? this.monthlyAmount,
    startsOn: startsOn ?? this.startsOn,
    endsOn: endsOn == null ? this.endsOn : endsOn(),
  );

  /// The rows that change [cost]'s amount to [amount] from [month] on: the old row ends the month
  /// before and a new row [newId] starts; from its first month on, the row is simply changed.
  static List<CostFixedCost> changeAmount(
    CostFixedCost cost,
    double amount,
    DateTime month,
    String newId,
  ) {
    final from = monthOf(month);
    if (!from.isAfter(monthOf(cost.startsOn))) {
      return [cost.copyWith(monthlyAmount: amount)];
    }
    return [
      cost.copyWith(endsOn: () => DateTime(from.year, from.month - 1)),
      cost.copyWith(id: newId, monthlyAmount: amount, startsOn: from),
    ];
  }
}

/// Where the profit report takes wages from. [key] is stored in the database, so never rename one.
enum CostWageSource {
  /// Wages recorded at the cashier, in the owner's wage expense type; wage monthly costs are left
  /// out.
  automatic('automatic'),

  /// The owner's wage monthly costs; the cashier's wage expense type is left out.
  manual('manual');

  const CostWageSource(this.key);

  final String key;

  static CostWageSource? fromKey(Object? key) =>
      values.where((source) => source.key == key).firstOrNull;
}

/// The owner's wage choice for the profit report: a source and the expense type (by its stable
/// id, never its name) the cashier records wages under.
class CostWageChoice {
  const CostWageChoice({required this.source, required this.categoryId});

  final CostWageSource source;
  final String categoryId;

  /// Whether [group] holds the cashier's wages.
  bool isCashierWages(ReportExpenseGroup group) => group.typeId == categoryId;

  @override
  bool operator ==(Object other) =>
      other is CostWageChoice &&
      other.source == source &&
      other.categoryId == categoryId;

  @override
  int get hashCode => Object.hash(source, categoryId);
}

/// Which till expense types the profit report leaves out, and where it takes wages from.
class CostSettings {
  const CostSettings({this.excludedExpenseKeys, this.wages});

  /// Expense type keys ([ReportExpenseGroup.typeKey]); null when never saved.
  final Set<String>? excludedExpenseKeys;

  /// Null until the owner chooses: the report then works as it always has, counting the wage
  /// expense type (unless left out) and wage monthly costs alike.
  final CostWageChoice? wages;

  /// The type an owner uses to take money out of the till: not a business cost.
  static const withdrawalKey = 'withdrawal';
  static const withdrawalName = 'Cash Withdrawal';

  /// The keys left out: the saved ones, or else cash withdrawals only.
  Set<String> excludedFor(List<ExpenseCategory> categories) =>
      excludedExpenseKeys ??
      {
        withdrawalKey,
        for (final category in categories)
          if (category.nameEn == withdrawalName) category.id,
      };

  CostSettings copyWith({
    Set<String>? Function()? excludedExpenseKeys,
    CostWageChoice? Function()? wages,
  }) => CostSettings(
    excludedExpenseKeys: excludedExpenseKeys == null
        ? this.excludedExpenseKeys
        : excludedExpenseKeys(),
    wages: wages == null ? this.wages : wages(),
  );
}

/// Whether the report counts the till expenses in [group]. Keys in [excluded] are left out, except
/// that a chosen [wages] source decides about its own wage expense type: Automatic counts it,
/// Manual leaves it out.
bool profitCountsExpense(
  ReportExpenseGroup group,
  Set<String> excluded,
  CostWageChoice? wages,
) {
  if (wages != null && wages.isCashierWages(group)) {
    return wages.source == CostWageSource.automatic;
  }
  return !excluded.contains(group.typeKey);
}

/// Whether the report counts monthly cost [cost]: Automatic leaves out wage monthly costs, since
/// the cashier's records hold the wages.
bool profitCountsFixedCost(CostFixedCost cost, CostWageChoice? wages) =>
    !(wages?.source == CostWageSource.automatic &&
        cost.kind == CostFixedKind.wages);

/// Totals for one month or the whole report.
class ProfitTotals {
  const ProfitTotals({
    required this.from,
    required this.to,
    required this.sales,
    required this.materials,
    required this.tillCosts,
    required this.fixedCosts,
    required this.itemsSold,
  });

  /// First days of the first and last month covered.
  final DateTime from;
  final DateTime to;

  /// Net sales from the till.
  final double sales;

  /// Material cost of the dishes sold, at the price of the time (known lines only).
  final double materials;

  /// Till expenses of the types the owner counts.
  final double tillCosts;

  /// Monthly costs paid outside the till.
  final double fixedCosts;
  final int itemsSold;

  double get overhead => tillCosts + fixedCosts;
  double get left => sales - materials - overhead;

  /// What one item leaves on average after its materials; null with nothing sold.
  double? get marginPerItem =>
      itemsSold == 0 ? null : (sales - materials) / itemsSold;

  /// Items to sell to cover till and monthly costs at this average; null when an item leaves
  /// nothing after materials.
  int? get breakEvenItems {
    final margin = marginPerItem;
    if (margin == null || margin <= 0) return null;
    return (overhead / margin - 1e-9).ceil();
  }

  static ProfitTotals sum(List<ProfitTotals> parts) => ProfitTotals(
    from: parts.first.from,
    to: parts.last.to,
    sales: parts.fold(0, (total, part) => total + part.sales),
    materials: parts.fold(0, (total, part) => total + part.materials),
    tillCosts: parts.fold(0, (total, part) => total + part.tillCosts),
    fixedCosts: parts.fold(0, (total, part) => total + part.fixedCosts),
    itemsSold: parts.fold(0, (total, part) => total + part.itemsSold),
  );
}

/// One dish over the whole report.
class ProfitItem {
  const ProfitItem({
    required this.id,
    required this.name,
    required this.sold,
    required this.sales,
    required this.materials,
    required this.lowEach,
    required this.highEach,
    required this.overheadShare,
    required this.complete,
    required this.noRecipe,
    required this.estimated,
  });

  /// Null when the dish was deleted from the menu.
  final String? id;
  final String name;
  final int sold;
  final double sales;

  /// Material cost of all of them, at the price of the time.
  final double materials;

  /// Cheapest and dearest material cost of one, across the price periods.
  final double lowEach;
  final double highEach;

  /// Its share of till and monthly costs: each month's costs × this dish's share of that month's
  /// dish sales money (by items sold instead in a month whose dishes all sold for nothing).
  final double overheadShare;

  /// The recipe was complete in every period.
  final bool complete;
  final bool noRecipe;

  /// Some price came from a purchase made after the sale.
  final bool estimated;

  double get priceEach => sales / sold;
  double get materialEach => materials / sold;
  double get overheadEach => overheadShare / sold;
  double get fullCostEach => materialEach + overheadEach;
  double get left => sales - materials - overheadShare;
  double get leftEach => left / sold;
}

class ProfitReport {
  const ProfitReport({
    required this.months,
    required this.items,
    required this.coverage,
    required this.estimatedMaterials,
    required this.unsharedOverhead,
  });

  final List<ProfitTotals> months;

  /// Most sold first.
  final List<ProfitItem> items;

  /// The share (0–1) of dish sales whose recipe is complete; 1 when nothing was sold.
  final double coverage;

  /// Names of materials priced from a purchase made after the sale.
  final List<String> estimatedMaterials;

  /// Till and monthly costs of months with nothing sold: in the totals, in no dish's share.
  final double unsharedOverhead;

  ProfitTotals get total => ProfitTotals.sum(months);
}

/// Every month from [from]'s to [to]'s, as first days.
List<DateTime> monthsBetween(DateTime from, DateTime to) {
  final last = monthOf(to);
  return [
    for (
      var month = monthOf(from);
      !month.isAfter(last);
      month = DateTime(month.year, month.month + 1)
    )
      month,
  ];
}

/// Builds the report. [months] are first days in order; [monthReports] holds each month's sales
/// report; [periods] the dishes sold per price period (cut at each month start and purchase day,
/// so every period sits in one month and has one price per material). Each dish's material cost
/// uses the usual recipe amounts at the price on the period's first day. [nameOf] gives the
/// dish's current name. [wages] is the owner's wage choice; null keeps the report as it was before
/// the choice existed. Nothing is rounded here.
ProfitReport buildProfitReport({
  required List<DateTime> months,
  required Map<DateTime, SalesReport> monthReports,
  required List<DishSalesPeriod> periods,
  required List<CostMaterial> materials,
  required List<CostRecipeLine> lines,
  required CostPriceBook prices,
  required List<CostFixedCost> fixedCosts,
  required Set<String> excludedExpenseKeys,
  CostWageChoice? wages,
  String Function(ReportDish dish)? nameOf,
}) {
  final byId = {for (final material in materials) material.id: material};
  final recipes = <String, List<CostRecipeLine>>{};
  for (final line in lines) {
    (recipes[line.menuItemId] ??= []).add(line);
  }

  final itemsByMonth = <DateTime, int>{};
  final materialsByMonth = <DateTime, double>{};
  final soldByDishMonth = <String, Map<DateTime, int>>{};
  final dishSalesByMonth = <DateTime, double>{};
  final salesByDishMonth = <String, Map<DateTime, double>>{};
  final dishes = <String, _DishTally>{};
  final estimated = <String>{};
  var coveredSales = 0.0;
  var allSales = 0.0;

  for (final period in periods) {
    final month = monthOf(period.from);
    for (final dish in period.dishes) {
      final key = dish.id ?? '#${dish.name}';
      final cost = calculateItemCost(
        sellingPrice: 0,
        recipe: dish.id == null ? const [] : recipes[dish.id] ?? const [],
        materials: byId,
        prices: prices,
        day: period.from,
      );
      final tally = dishes[key] ??= _DishTally(
        dish.id,
        nameOf?.call(dish) ?? dish.name,
      );
      tally.add(dish.qty, dish.total, cost);
      for (final line in cost.lines) {
        if (line.estimated) estimated.add(line.material?.name ?? '');
      }
      itemsByMonth[month] = (itemsByMonth[month] ?? 0) + dish.qty;
      materialsByMonth[month] =
          (materialsByMonth[month] ?? 0) + dish.qty * cost.usual;
      final perMonth = soldByDishMonth[key] ??= {};
      perMonth[month] = (perMonth[month] ?? 0) + dish.qty;
      final moneyPerMonth = salesByDishMonth[key] ??= {};
      moneyPerMonth[month] = (moneyPerMonth[month] ?? 0) + dish.total;
      dishSalesByMonth[month] = (dishSalesByMonth[month] ?? 0) + dish.total;
      allSales += dish.total;
      if (cost.complete) coveredSales += dish.total;
    }
  }

  final totals = [
    for (final month in months)
      ProfitTotals(
        from: month,
        to: month,
        sales: monthReports[month]?.salesTotal ?? 0,
        materials: materialsByMonth[month] ?? 0,
        tillCosts:
            (monthReports[month]?.expenses ?? const <ReportExpenseGroup>[])
                .where(
                  (group) =>
                      profitCountsExpense(group, excludedExpenseKeys, wages),
                )
                .fold(0, (sum, group) => sum + group.total),
        fixedCosts: fixedCosts
            .where(
              (cost) =>
                  cost.activeIn(month) && profitCountsFixedCost(cost, wages),
            )
            .fold(0, (sum, cost) => sum + cost.monthlyAmount),
        itemsSold: itemsByMonth[month] ?? 0,
      ),
  ];
  final overheadByMonth = {for (final month in totals) month.from: month};

  /// [key]'s share of [month]'s costs: by sales money, or by items sold when the month's dishes
  /// all sold for nothing.
  double shareIn(String key, DateTime month) {
    final totalsOf = overheadByMonth[month];
    if (totalsOf == null || totalsOf.itemsSold == 0) return 0;
    final money = dishSalesByMonth[month] ?? 0;
    if (money > 0) {
      return totalsOf.overhead * (salesByDishMonth[key]?[month] ?? 0) / money;
    }
    return totalsOf.overhead *
        (soldByDishMonth[key]?[month] ?? 0) /
        totalsOf.itemsSold;
  }

  final items =
      [
        for (final MapEntry(key: key, value: tally) in dishes.entries)
          if (tally.sold > 0)
            tally.build(
              (soldByDishMonth[key] ?? const {}).keys.fold(
                0.0,
                (sum, month) => sum + shareIn(key, month),
              ),
            ),
      ]..sort(
        (a, b) => a.sold != b.sold
            ? b.sold.compareTo(a.sold)
            : b.sales.compareTo(a.sales),
      );

  return ProfitReport(
    months: List.unmodifiable(totals),
    items: List.unmodifiable(items),
    coverage: allSales <= 0 ? 1 : coveredSales / allSales,
    estimatedMaterials: List.unmodifiable(
      estimated.where((name) => name.isNotEmpty).toList()..sort(),
    ),
    unsharedOverhead: totals
        .where((month) => month.itemsSold == 0)
        .fold(0, (sum, month) => sum + month.overhead),
  );
}

class _DishTally {
  _DishTally(this.id, this.name);

  final String? id;
  final String name;
  var sold = 0;
  var sales = 0.0;
  var materials = 0.0;
  double? lowEach;
  double? highEach;
  var complete = true;
  var noRecipe = false;
  var estimated = false;

  void add(int qty, double total, CostResult cost) {
    sold += qty;
    sales += total;
    materials += qty * cost.usual;
    final low = lowEach;
    final high = highEach;
    lowEach = low == null || cost.usual < low ? cost.usual : low;
    highEach = high == null || cost.usual > high ? cost.usual : high;
    complete = complete && cost.complete;
    noRecipe = noRecipe || cost.noRecipe;
    estimated = estimated || cost.estimated;
  }

  ProfitItem build(double overheadShare) => ProfitItem(
    id: id,
    name: name,
    sold: sold,
    sales: sales,
    materials: materials,
    lowEach: lowEach ?? 0,
    highEach: highEach ?? 0,
    overheadShare: overheadShare,
    complete: complete,
    noRecipe: noRecipe,
    estimated: estimated,
  );
}
