import '../models/models.dart';
import 'ledger.dart';
import 'money.dart';
import 'time_format.dart';

/// The longest range the server reports on at once, in days.
const maxReportDays = 366;

/// The Tripoli days a summary covers for the dates picked on a screen: the picked range (an
/// open start is a year back, an open end today), else this month so far. At most
/// [maxReportDays].
({DateTime from, DateTime to}) reportDaysFor(SummaryWindow window, {DateTime? now}) {
  final local = toTripoli(now ?? DateTime.now());
  final today = DateTime(local.year, local.month, local.day);
  final to = window.to ?? today;
  var from = window.from ?? DateTime(to.year - 1, to.month, to.day);
  if (from.isAfter(to)) from = to;
  if (to.difference(from).inDays > maxReportDays) from = to.subtract(const Duration(days: maxReportDays));
  return (from: from, to: to);
}

/// Sales taken with one payment type in a report's range.
class ReportMethod {
  const ReportMethod({required this.id, required this.nameEn, required this.nameAr, required this.count, required this.total});

  final String? id;
  final String nameEn;
  final String nameAr;
  final int count;
  final double total;

  String label(String locale) => locale == 'ar' && nameAr.isNotEmpty ? nameAr : nameEn;
}

/// Expenses of one type for one employee ([employeeId] null: no employee) in a report's range.
/// [typeId] is the expense type; [typeKey] is the same, or 'cafe' / 'withdrawal' for old rows of
/// a cafe without those types.
class ReportExpenseGroup {
  const ReportExpenseGroup({
    required this.typeKey,
    required this.typeId,
    required this.typeEn,
    required this.typeAr,
    required this.employeeId,
    required this.employee,
    required this.count,
    required this.total,
  });

  final String typeKey;
  final String? typeId;
  final String typeEn;
  final String typeAr;
  final String? employeeId;
  final String employee;
  final int count;
  final double total;
}

/// One dish sold in a report's range: [id] null when the dish was deleted from the menu.
class ReportDish {
  const ReportDish({required this.id, required this.name, required this.qty, required this.total});

  final String? id;

  /// The name saved on the sale; screens show the dish's current name when it is still on the menu.
  final String name;
  final int qty;
  final double total;
}

/// Presto (delivery app) sales in a report's range: how many, what they took after refunds, and
/// what Presto keeps of them, each sale at the rate it was sold at.
class ReportPresto {
  const ReportPresto({required this.count, required this.total, required this.commission});

  final int count;
  final double total;
  final double commission;

  /// What the cafe gets from Presto.
  double get payout => total - commission;

  static const none = ReportPresto(count: 0, total: 0, commission: 0);

  /// Worked out from [payments] (already in range): the kept Presto sales.
  factory ReportPresto.ofPayments(Iterable<Payment> payments) {
    final presto = payments.where((payment) => payment.isPresto && !payment.isVoided).toList();
    return ReportPresto(
      count: presto.length,
      total: presto.fold(0, (sum, payment) => sum + payment.netTotal),
      commission: (presto.fold<double>(0, (sum, payment) => sum + payment.prestoCommission) * 100).roundToDouble() / 100,
    );
  }

  /// An admin_presto_report answer; null when it is not one.
  static ReportPresto? fromJson(Object? json) {
    if (json is! Map || json['ok'] != true) return null;
    return ReportPresto(
      count: (json['count'] as num?)?.toInt() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
      commission: (json['commission'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// How many best and slow sellers the report lists.
const reportTopDishes = 5;

/// A summary line: what it is, how many and how much.
typedef ReportLine = ({String? id, String nameEn, String nameAr, int count, double total});

/// The admin's summary of a range of Tripoli calendar days ([from] and [to] both included):
/// sales, sales by payment type, voids, and expenses by type and by employee. Online it comes
/// from the server (admin_sales_report); on an offline till it is worked out from every sale
/// and expense saved on this PC ([SalesReport.fromRows]). Never from the recent sales the app
/// has loaded. Voided sales count only as voids; voided expenses never count; an edited expense
/// counts once (editing voids the old copy).
class SalesReport {
  const SalesReport({
    required this.from,
    required this.to,
    required this.salesCount,
    required this.salesTotal,
    required this.voidCount,
    required this.voidTotal,
    required this.methods,
    required this.expenses,
    this.dishes,
    this.refundCount = 0,
    this.refundTotal = 0,
    this.presto = ReportPresto.none,
  });

  final DateTime from;
  final DateTime to;
  final int salesCount;
  final double salesTotal;
  final int voidCount;
  final double voidTotal;
  final List<ReportMethod> methods;
  final List<ReportExpenseGroup> expenses;

  /// Kept sales with dishes given back, and how much went back; [salesTotal] is already net of it.
  final int refundCount;
  final double refundTotal;

  /// The Presto sales among [salesTotal]; none when Presto was never used.
  final ReportPresto presto;

  /// Dishes sold, the most sold first; null when the server could not say (older server), so
  /// the report leaves best and slow sellers out instead of calling every dish unsold.
  final List<ReportDish>? dishes;

  /// The same report with [dishes].
  SalesReport withDishes(List<ReportDish>? dishes) => _copy(dishes: dishes, presto: presto);

  /// The same report with [presto].
  SalesReport withPresto(ReportPresto presto) => _copy(dishes: dishes, presto: presto);

  SalesReport _copy({required List<ReportDish>? dishes, required ReportPresto presto}) => SalesReport(
        from: from,
        to: to,
        salesCount: salesCount,
        salesTotal: salesTotal,
        voidCount: voidCount,
        voidTotal: voidTotal,
        methods: methods,
        expenses: expenses,
        dishes: dishes,
        refundCount: refundCount,
        refundTotal: refundTotal,
        presto: presto,
      );

  /// The [count] most sold dishes.
  List<ReportDish> bestSellers({int count = reportTopDishes}) => (dishes ?? const <ReportDish>[]).take(count).toList();

  /// The [count] least sold dishes of [menu] (unsold ones first, as 0), leaving out the best
  /// sellers so a short menu does not list a dish twice. Empty when [dishes] is unknown.
  List<ReportDish> slowSellers(List<MenuItem> menu, String locale, {int count = reportTopDishes}) {
    final sold = dishes;
    if (sold == null) return const [];
    final best = {for (final dish in bestSellers()) dish.id};
    final byId = {for (final dish in sold) dish.id: dish};
    final rows = [
      for (final item in menu)
        if (!best.contains(item.id)) byId[item.id] ?? ReportDish(id: item.id, name: item.displayName(locale), qty: 0, total: 0),
    ]..sort((a, b) => a.qty != b.qty ? a.qty.compareTo(b.qty) : a.total.compareTo(b.total));
    return rows.take(count).toList();
  }

  double get expensesTotal => expenses.fold(0, (sum, group) => sum + group.total);

  /// Sales minus expenses and what Presto kept, for the whole cafe.
  double get net => salesTotal - expensesTotal - presto.commission;

  bool get isEmpty => salesCount == 0 && voidCount == 0 && expenses.isEmpty;

  /// Expenses of the types and employees the filters keep, as the Wages / Expenses cards show.
  double expensesWhere({EmployeeFilter employee = const AllEmployees(), String? typeId}) => expenses
      .where((group) => employee.matchesEmployee(group.employeeId) && (typeId == null || group.typeId == typeId))
      .fold(0, (sum, group) => sum + group.total);

  /// Expenses by type, the largest first.
  List<ReportLine> get expensesByType => _merge(expenses, (group) => (group.typeKey, group.typeId, group.typeEn, group.typeAr));

  /// Expenses by employee, the largest first; the line with a null id is "no employee".
  List<ReportLine> get expensesByEmployee => _merge(expenses, (group) => (group.employeeId ?? '', group.employeeId, group.employee, group.employee));

  static List<ReportLine> _merge(List<ReportExpenseGroup> groups, (String, String?, String, String) Function(ReportExpenseGroup) by) {
    final merged = <String, ReportLine>{};
    for (final group in groups) {
      final (key, id, nameEn, nameAr) = by(group);
      final seen = merged[key];
      merged[key] = (
        id: id,
        nameEn: seen?.nameEn ?? nameEn,
        nameAr: seen?.nameAr ?? nameAr,
        count: (seen?.count ?? 0) + group.count,
        total: (seen?.total ?? 0) + group.total,
      );
    }
    return merged.values.toList()..sort((a, b) => b.total.compareTo(a.total));
  }

  factory SalesReport.fromJson(Map<String, dynamic> json) {
    double money(Object? value) => (value as num?)?.toDouble() ?? 0;
    int count(Object? value) => (value as num?)?.toInt() ?? 0;
    List<Map<String, dynamic>> rows(Object? value) => [
          if (value is List)
            for (final row in value)
              if (row is Map) Map<String, dynamic>.from(row),
        ];
    return SalesReport(
      from: DateTime.parse(json['from'] as String),
      to: DateTime.parse(json['to'] as String),
      salesCount: count(json['sales_count']),
      salesTotal: money(json['sales_total']),
      voidCount: count(json['void_count']),
      voidTotal: money(json['void_total']),
      refundCount: count(json['refund_count']),
      refundTotal: money(json['refund_total']),
      methods: [
        for (final row in rows(json['by_method']))
          ReportMethod(
            id: row['id'] as String?,
            nameEn: row['name_en'] as String? ?? '',
            nameAr: row['name_ar'] as String? ?? '',
            count: count(row['count']),
            total: money(row['total']),
          ),
      ],
      expenses: [
        for (final row in rows(json['expenses']))
          ReportExpenseGroup(
            typeKey: row['type_key'] as String? ?? '',
            typeId: row['type_id'] as String?,
            typeEn: row['type_en'] as String? ?? '',
            typeAr: row['type_ar'] as String? ?? '',
            employeeId: row['employee_id'] as String?,
            employee: row['employee'] as String? ?? '',
            count: count(row['count']),
            total: money(row['total']),
          ),
      ],
    );
  }

  /// The dishes in an admin_dish_sales answer.
  static List<ReportDish> dishesFromJson(Object? value) => [
        if (value is List)
          for (final row in value)
            if (row is Map)
              ReportDish(
                id: row['id'] as String?,
                name: row['name'] as String? ?? '',
                qty: (row['qty'] as num?)?.toInt() ?? 0,
                total: (row['total'] as num?)?.toDouble() ?? 0,
              ),
      ];

  /// The same report worked out on an offline till from every sale and expense saved on it, with
  /// the server's rules (see the class comment and admin_sales_report).
  factory SalesReport.fromRows({
    required DateTime from,
    required DateTime to,
    required Iterable<Payment> payments,
    required Iterable<ShiftExpense> expenses,
    required List<PaymentType> paymentTypes,
    required List<ExpenseCategory> expenseCategories,
    required List<Cashier> staff,
    Iterable<CafeOrder>? orders,
  }) {
    bool inRange(DateTime instant) => inTripoliDateRange(instant, from: from, to: to);
    final sales = payments.where((payment) => inRange(payment.paidAt)).toList();
    final kept = sales.where((payment) => !payment.isVoided).toList();
    final voided = sales.where((payment) => payment.isVoided).toList();

    final methods = <String?, ReportMethod>{};
    for (final payment in kept) {
      final type = paymentTypes.where((item) => item.id == payment.paymentTypeId).firstOrNull;
      final seen = methods[payment.paymentTypeId];
      methods[payment.paymentTypeId] = ReportMethod(
        id: payment.paymentTypeId,
        nameEn: seen?.nameEn ?? type?.nameEn ?? payment.paymentTypeNameEn ?? '',
        nameAr: seen?.nameAr ?? type?.nameAr ?? payment.paymentTypeNameAr ?? '',
        count: (seen?.count ?? 0) + 1,
        total: (seen?.total ?? 0) + payment.netTotal,
      );
    }

    String? legacyType(bool paidToCafe) =>
        expenseCategories.where((item) => item.nameEn == (paidToCafe ? 'Café Expense' : 'Cash Withdrawal')).firstOrNull?.id;
    final groups = <(String, String?), ReportExpenseGroup>{};
    for (final expense in expenses) {
      if (expense.voided || !inRange(expense.createdAt)) continue;
      final typeId = expense.categoryId ?? legacyType(expense.paidToCafe);
      final typeKey = typeId ?? (expense.paidToCafe ? 'cafe' : 'withdrawal');
      final type = expenseCategories.where((item) => item.id == typeId).firstOrNull;
      final employeeId = expenseEmployeeId(expense);
      final person = staff.where((member) => member.id == employeeId).firstOrNull;
      final seen = groups[(typeKey, employeeId)];
      groups[(typeKey, employeeId)] = ReportExpenseGroup(
        typeKey: typeKey,
        typeId: typeId,
        typeEn: seen?.typeEn ?? type?.nameEn ?? expense.categoryNameEn ?? (expense.paidToCafe ? 'Café Expense' : 'Cash Withdrawal'),
        typeAr: seen?.typeAr ?? type?.nameAr ?? expense.categoryNameAr ?? '',
        employeeId: employeeId,
        employee: seen?.employee ?? person?.name ?? expense.employeeName,
        count: (seen?.count ?? 0) + 1,
        total: (seen?.total ?? 0) + expense.amount,
      );
    }

    return SalesReport(
      from: from,
      to: to,
      salesCount: kept.length,
      salesTotal: kept.fold(0, (sum, payment) => sum + payment.netTotal),
      refundCount: kept.where((payment) => payment.refunds.isNotEmpty).length,
      refundTotal: kept.fold(0, (sum, payment) => sum + payment.refundedTotal),
      voidCount: voided.length,
      voidTotal: voided.fold(0, (sum, payment) => sum + payment.totalDue),
      methods: methods.values.toList()..sort((a, b) => b.total.compareTo(a.total)),
      expenses: groups.values.toList()..sort((a, b) => b.total.compareTo(a.total)),
      dishes: orders == null ? null : dishesSold(orders, kept),
      presto: ReportPresto.ofPayments(kept),
    );
  }

  /// Dishes on the orders of the [kept] sales, each order once, less the dishes given back, most
  /// sold first: the same rules as admin_dish_sales.
  static List<ReportDish> dishesSold(Iterable<CafeOrder> orders, Iterable<Payment> kept) {
    final paid = {for (final payment in kept) payment.orderId};
    return _tally(orders.where((order) => paid.contains(order.id)), kept);
  }

  /// Dishes sold in each of [periods] (see [reportPeriods]): an order counts once, on the Tripoli
  /// day of its first kept payment; a dish given back counts against its payment's period. The
  /// same rules as admin_dish_sales_periods.
  static List<DishSalesPeriod> dishesSoldByPeriod(
    Iterable<CafeOrder> orders,
    Iterable<Payment> payments,
    List<({DateTime from, DateTime to})> periods,
  ) {
    int? periodOf(DateTime instant) {
      final day = tripoliDay(instant);
      for (var i = 0; i < periods.length; i++) {
        if (!day.isBefore(periods[i].from) && !day.isAfter(periods[i].to)) return i;
      }
      return null;
    }

    final kept = payments.where((payment) => !payment.isVoided).toList();
    final firstPaid = <String, DateTime>{};
    for (final payment in kept) {
      final seen = firstPaid[payment.orderId];
      if (seen == null || payment.paidAt.isBefore(seen)) firstPaid[payment.orderId] = payment.paidAt;
    }
    // Profit uses money actually charged, including receipt-level adjustments.
    // Keep list-price/best-seller reporting separate from this allocation.
    final charged = <String, double>{};
    for (final payment in kept) {
      charged.update(payment.orderId, (v) => v + payment.totalDue, ifAbsent: () => payment.totalDue);
    }
    final ordersIn = [for (final _ in periods) <CafeOrder>[]];
    for (final order in orders) {
      final paidAt = firstPaid[order.id];
      final index = paidAt == null ? null : periodOf(paidAt);
      if (index != null) ordersIn[index].add(order);
    }
    final paymentsIn = [for (final _ in periods) <Payment>[]];
    for (final payment in kept) {
      final index = periodOf(payment.paidAt);
      if (index != null) paymentsIn[index].add(payment);
    }
    return [
      for (var i = 0; i < periods.length; i++)
        DishSalesPeriod(from: periods[i].from, to: periods[i].to, dishes: _tally(ordersIn[i], paymentsIn[i], chargedByOrder: charged)),
    ];
  }

  /// The periods in an admin_dish_sales_periods answer; null when it is not one.
  static List<DishSalesPeriod>? periodsFromJson(Object? value) {
    if (value is! List) return null;
    final periods = <DishSalesPeriod>[];
    for (final row in value) {
      if (row is! Map) return null;
      final from = DateTime.tryParse(row['from'] as String? ?? '');
      final to = DateTime.tryParse(row['to'] as String? ?? '');
      if (from == null || to == null) return null;
      periods.add(DishSalesPeriod(from: from, to: to, dishes: dishesFromJson(row['dishes'])));
    }
    return periods;
  }

  /// Dishes on [sold] orders less the dishes given back on [payments], most sold first.
  static List<ReportDish> _tally(
    Iterable<CafeOrder> sold,
    Iterable<Payment> payments, {
    Map<String, double>? chargedByOrder,
  }) {
    final dishes = <String, ReportDish>{};
    void add(String? menuItemId, String name, int qty, double total) {
      final id = menuItemId == null || menuItemId.isEmpty ? null : menuItemId;
      final key = id ?? '#$name';
      final seen = dishes[key];
      dishes[key] = ReportDish(id: id, name: seen?.name ?? name, qty: (seen?.qty ?? 0) + qty, total: (seen?.total ?? 0) + total);
    }

    for (final order in sold) {
      final charged = chargedByOrder?[order.id];
      final subtotal = order.lines.fold<double>(0, (sum, line) => sum + line.total);
      final qty = order.itemCount;
      for (final line in order.lines) {
        final allocated = charged == null
            ? line.total
            : subtotal > 0
                ? charged * line.total / subtotal
                : qty > 0
                    ? charged * line.qty / qty
                    : 0.0;
        add(line.menuItemId, line.name, line.qty, allocated);
      }
    }
    for (final payment in payments) {
      for (final refund in payment.refunds) {
        add(refund.menuItemId, refund.name, -refund.qty, -refund.amount);
      }
    }
    dishes.removeWhere((_, dish) => dish.qty <= 0);
    return dishes.values.toList()..sort((a, b) => a.qty != b.qty ? b.qty.compareTo(a.qty) : b.total.compareTo(a.total));
  }
}

/// Dishes sold from [from] to [to] (Tripoli days, both included).
class DishSalesPeriod {
  const DishSalesPeriod({required this.from, required this.to, required this.dishes});

  final DateTime from;
  final DateTime to;
  final List<ReportDish> dishes;
}

/// The Tripoli calendar day [instant] falls on, as a local date at midnight.
DateTime tripoliDay(DateTime instant) {
  final local = toTripoli(instant);
  return DateTime(local.year, local.month, local.day);
}

/// [from] to [to] cut at each of [breaks] that falls inside it: periods with no gaps, oldest
/// first. The same cuts as admin_dish_sales_periods.
List<({DateTime from, DateTime to})> reportPeriods(DateTime from, DateTime to, Iterable<DateTime> breaks) {
  DateTime day(DateTime value) => DateTime(value.year, value.month, value.day);
  final start = day(from);
  final end = day(to);
  final starts = {start, for (final cut in breaks.map(day)) if (cut.isAfter(start) && !cut.isAfter(end)) cut}.toList()..sort();
  return [
    for (var i = 0; i < starts.length; i++)
      (from: starts[i], to: i + 1 < starts.length ? DateTime(starts[i + 1].year, starts[i + 1].month, starts[i + 1].day - 1) : end),
  ];
}
