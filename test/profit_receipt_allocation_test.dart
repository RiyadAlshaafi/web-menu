import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';
import 'package:menu_web_v1/core/money.dart';
import 'package:menu_web_v1/core/profit_report.dart';
import 'package:menu_web_v1/core/sales_report.dart';
import 'package:menu_web_v1/models/models.dart';

final day = DateTime(2026, 12, 4);
final paidAt = DateTime.utc(2026, 12, 4, 10);

CafeOrder order(String id) => CafeOrder(
  id: id,
  tableId: 'table',
  tableNumber: '1',
  status: OrderStatus.paid,
  createdAt: paidAt,
  lines: [
    OrderLine(menuItemId: 'coffee', name: 'Coffee', qty: 2, unitPrice: 4),
    OrderLine(menuItemId: 'cake', name: 'Cake', qty: 1, unitPrice: 12),
  ],
);

Payment payment(double due, {List<PaymentRefund>? refunds}) => Payment(
  id: 'payment',
  orderId: 'order',
  tableId: 'table',
  totalDue: due,
  cashReceived: due,
  changeDue: 0,
  cashierId: 'cashier',
  shiftId: 'shift',
  paidAt: paidAt,
  refunds: refunds,
);

void main() {
  test('checkout discount is assigned to the dishes on that receipt only', () {
    final adjusted = SalesReport.dishesSoldByPeriod(
      [order('order'), order('other')],
      [payment(15)],
      [(from: day, to: day)],
    ).single.dishes;
    final values = {for (final dish in adjusted) dish.id: dish.total};
    expect(values['coffee'], closeTo(6, 0.001));
    expect(values['cake'], closeTo(9, 0.001));
  });

  test('service charge and refund reconcile to the amount retained', () {
    final adjusted = SalesReport.dishesSoldByPeriod(
      [order('order')],
      [payment(22, refunds: [
        PaymentRefund(lineKey: 'coffee', menuItemId: 'coffee', name: 'Coffee',
            qty: 1, amount: 4.4, reason: 'returned', at: paidAt),
      ])],
      [(from: day, to: day)],
    ).single.dishes;
    expect(adjusted.fold<double>(0, (sum, dish) => sum + dish.total),
        closeTo(17.6, 0.001));
  });

  test('stock bought from drawer stays a cash-out, but profit only counts ingredients used', () {
    final month = DateTime(day.year, day.month);
    const beans = CostMaterial(id: 'beans', name: 'Beans', priceUnit: CostUnit.kg);
    final p = CostPurchase(materialId: beans.id, purchasedOn: month, packCount: 2,
        packSize: 1, packUnit: CostUnit.kg, totalPaid: 80);
    final summary = SalesReport(from: month, to: day, salesCount: 1, salesTotal: 100,
        voidCount: 0, voidTotal: 0, methods: [], expenses: [
      const ReportExpenseGroup(typeKey: 'stock-id', typeId: 'stock-id',
          typeEn: 'Stock purchases', typeAr: '', employeeId: null, employee: '', count: 1, total: 80),
    ]);
    final report = buildProfitReport(months: [month], monthReports: {month: summary},
        periods: [DishSalesPeriod(from: month, to: day, dishes: [
          const ReportDish(id: 'coffee', name: 'Coffee', qty: 25, total: 100),
        ])],
        materials: [beans], lines: [
          const CostRecipeLine(id: 'recipe', menuItemId: 'coffee', materialId: 'beans', unit: CostUnit.g, amount: 20),
        ], prices: CostPriceBook([p]), fixedCosts: [], excludedExpenseKeys: {'stock-id'});
    expect(summary.expensesTotal, 80);
    expect(report.total.materials, closeTo(20, 0.001));
    expect(report.total.tillCosts, 0);
    expect(report.total.left, closeTo(80, 0.001));
  });

  test('materials and costs reject ambiguous comma amounts, not regular decimals', () {
    expect(parseCostInput('1,500'), isNull);
    expect(parseCostInput('1,50'), 1.5);
    expect(parseCostInput('1500'), 1500);
    expect(parseCostInput('1.500'), 1.5);
    expect(parseCostInput('١٫٥٠٠'), 1.5);
    expect(parseCostInput('١٬٥٠٠'), isNull);
    expect(parseCostInput('1e5'), isNull);
    expect(parseCostInput('1 500'), isNull);
  });
}
