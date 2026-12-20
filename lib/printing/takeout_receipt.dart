import '../data/error_codes.dart';
import '../models/models.dart';

/// Records one paid takeout sale. Takeout is a label on the order and receipt, not a
/// table. Does not reuse an open order. Service is not added. [prestoRate] marks a Presto sale.
String? applyQuickTakeout({
  required List<CafeOrder> orders,
  required List<Payment> payments,
  required List<OrderLine> lines,
  required String? paymentTypeId,
  required String cashierId,
  required String shiftId,
  required String orderId,
  required String paymentId,
  DateTime? paidAt,
  double? prestoRate,
}) {
  final ticket = [
    for (final line in lines)
      if (line.menuItemId.isNotEmpty && line.qty > 0)
        OrderLine(
          menuItemId: line.menuItemId,
          name: line.name,
          qty: line.qty,
          unitPrice: line.unitPrice,
          listUnitPrice: line.listUnitPrice,
          choices: line.choices,
        ),
  ];
  if (ticket.isEmpty) return ErrorCodes.cartEmpty;
  final due = ticket.fold<double>(0, (sum, line) => sum + line.total);
  final when = paidAt ?? DateTime.now().toUtc();
  orders.add(
    CafeOrder(
      id: orderId,
      tableId: '',
      tableNumber: '',
      status: OrderStatus.paid,
      createdAt: when,
      lines: ticket,
      cashierId: cashierId,
      paymentTypeId: paymentTypeId,
      serviceType: 'takeout',
    ),
  );
  payments.add(
    Payment(
      id: paymentId,
      orderId: orderId,
      tableId: '',
      tableNumber: '',
      isTakeout: true,
      totalDue: due,
      cashReceived: due,
      changeDue: 0,
      cashierId: cashierId,
      shiftId: shiftId,
      paidAt: when,
      paymentTypeId: paymentTypeId,
      prestoRate: prestoRate,
    ),
  );
  return null;
}

/// A table named "takeout" from before takeout stopped needing one; kept out of table lists.
bool isServiceCounter(CafeTable table) => table.number.trim().toLowerCase() == 'takeout';
