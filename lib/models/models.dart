import 'dish_choices.dart';

export 'dish_choices.dart';

enum OrderStatus {
  received,
  preparing,
  ready,
  served,
  paid;

  /// The next kitchen step. Paid and served do not skip ahead.
  OrderStatus? get next => switch (this) {
    OrderStatus.received => OrderStatus.preparing,
    OrderStatus.preparing => OrderStatus.ready,
    OrderStatus.ready => OrderStatus.served,
    OrderStatus.served || OrderStatus.paid => null,
  };
}

enum TableStatus { free, dining, billRequested }

class AdminAccount {
  AdminAccount({
    required this.email,
    this.displayName = 'Admin',
  });

  final String email;
  String displayName;

  factory AdminAccount.fromJson(Map<String, dynamic> json) => AdminAccount(
    email: json['email'] as String,
    displayName: json['displayName'] as String? ?? 'Admin',
  );

  Map<String, dynamic> toJson() => {
    'email': email,
    'displayName': displayName,
  };
}

/// The jobs a staff member can have. Matches the `role` check on the cashiers table.
abstract final class StaffJob {
  static const cashier = 'cashier';
  static const chef = 'chef';
  static const server = 'server';
  static const cleaner = 'cleaner';
  static const all = [cashier, chef, server, cleaner];

  static String parse(String? value) => all.contains(value) ? value! : cashier;
}

class Cashier {
  Cashier({
    required this.id,
    required this.name,
    required this.initials,
    this.active = true,
    this.role = StaffJob.cashier,
    this.usesDevice = false,
  });

  final String id;
  String name;
  String initials;
  bool active;

  /// One of [StaffJob.all].
  final String role;

  /// A server with a waiter tablet or phone; such a server has a PIN.
  final bool usesDevice;

  /// Cashiers sign in at the till; servers with [usesDevice] sign in on a waiter device.
  bool get canSignIn => role == StaffJob.cashier || (role == StaffJob.server && usesDevice);

  /// Signs in as a waiter device rather than a till.
  bool get isWaiter => role == StaffJob.server && usesDevice;

  factory Cashier.fromJson(Map<String, dynamic> json) => Cashier(
    id: json['id'] as String,
    name: json['name'] as String,
    initials: json['initials'] as String,
    active: json['active'] as bool? ?? true,
    role: StaffJob.parse(json['role'] as String?),
    usesDevice: json['usesDevice'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'initials': initials,
    'active': active,
    'role': role,
    'usesDevice': usesDevice,
  };
}

class MenuCategory {
  MenuCategory({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    this.sortOrder = 0,
    this.spotlight = false,
    this.visible = true,
    this.imageUrl = '',
    this.kitchenId,
  });

  final String id;
  String nameEn;
  String nameAr;
  int sortOrder;
  bool spotlight;
  bool visible;

  /// The category's picture: a stored URL, or a data: URL until it is saved.
  String imageUrl;

  /// The kitchen that makes this category's dishes; null means the cafe's first kitchen.
  String? kitchenId;

  String label(String locale) => locale == 'ar' ? nameAr : nameEn;

  factory MenuCategory.fromJson(Map<String, dynamic> json) => MenuCategory(
    id: json['id'] as String,
    nameEn: json['nameEn'] as String? ?? json['name'] as String? ?? '',
    nameAr: json['nameAr'] as String? ?? json['nameEn'] as String? ?? '',
    sortOrder: json['sortOrder'] as int? ?? 0,
    spotlight: json['spotlight'] as bool? ?? false,
    visible: json['visible'] as bool? ?? true,
    imageUrl: json['imageUrl'] as String? ?? '',
    kitchenId: json['kitchenId'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nameEn': nameEn,
    'nameAr': nameAr,
    'sortOrder': sortOrder,
    'spotlight': spotlight,
    'visible': visible,
    'imageUrl': imageUrl,
    'kitchenId': kitchenId,
  };
}

/// A place in the cafe that cooks (pizza oven, grill, bar). Each till picks its printer.
class Kitchen {
  const Kitchen({required this.id, required this.name, this.sortOrder = 0});

  final String id;
  final String name;
  final int sortOrder;

  Kitchen copyWith({String? name, int? sortOrder}) =>
      Kitchen(id: id, name: name ?? this.name, sortOrder: sortOrder ?? this.sortOrder);

  factory Kitchen.fromJson(Map<String, dynamic> json) => Kitchen(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    sortOrder: json['sortOrder'] as int? ?? 0,
  );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'sortOrder': sortOrder};
}

class MenuItem {
  MenuItem({
    required this.id,
    required this.nameIt,
    required this.nameEn,
    required this.price,
    required this.categoryId,
    this.description = '',
    this.imageUrl = '',
    this.available = true,
    this.soldOut = false,
    this.featured = false,
    this.sortOrder = 0,
    this.discountPercent = 0,
    this.discountApplied = false,
    this.options = const [],
    this.stockQty,
    this.prestoPrice,
  });

  final String id;
  String nameIt;
  String nameEn;
  String description;
  double price;
  String categoryId;
  String imageUrl;
  bool available;
  bool soldOut;
  bool featured;
  int sortOrder;
  double discountPercent;
  bool discountApplied;

  /// Ingredients and extra toppings, in the order the admin set them.
  List<DishOption> options;

  /// How many are left to sell; null means no limit. At 0 the dish is sold out.
  int? stockQty;

  /// The price on Presto (the delivery app); null means the normal [price].
  double? prestoPrice;

  /// What a Presto sale charges: the Presto price, or the normal price. No dish discount.
  double get prestoSalePrice => prestoPrice ?? price;

  bool get hasStockLimit => stockQty != null;

  /// Whether one more can go on a ticket that already holds [inTicket] of this dish.
  bool canSellMore(int inTicket) {
    final left = stockQty;
    return left == null || inTicket < left;
  }

  bool get hasDiscount => discountApplied && discountPercent > 0;
  double get salePrice =>
      hasDiscount ? (price * (100 - discountPercent) / 100) : price;

  /// Change detection without embedding the photo bytes.
  String get syncKey =>
      '$id|$nameIt|$nameEn|${description.hashCode}|$price|$categoryId|$available|$soldOut|$featured|$sortOrder|$discountPercent|$discountApplied|${imageUrl.length}:${imageUrl.hashCode}|${options.map((option) => option.syncKey).join(';')}|$stockQty|$prestoPrice';

  Set<String> get defaultOnIds => {for (final option in options) if (option.defaultOn) option.id};

  /// A line of this dish with [onIds] turned on (the defaults when null). Extras
  /// are added at full price on top of the discounted dish price, or on top of the Presto price
  /// when [presto].
  OrderLine lineWith({required String locale, Set<String>? onIds, int qty = 1, bool presto = false}) {
    final choices = onIds == null ? const <LineChoice>[] : choicesFor(options, onIds);
    final extra = choicesExtra(choices);
    return OrderLine(
      menuItemId: id,
      name: displayName(locale),
      qty: qty,
      unitPrice: (presto ? prestoSalePrice : salePrice) + extra,
      listUnitPrice: (presto ? prestoSalePrice : price) + extra,
      choices: choices,
    );
  }

  String displayName(String locale) => locale == 'en' || nameIt.isEmpty
      ? (nameEn.isEmpty ? nameIt : nameEn)
      : nameIt;

  factory MenuItem.fromJson(Map<String, dynamic> json) => MenuItem(
    id: json['id'] as String,
    nameIt: json['nameIt'] as String? ?? '',
    nameEn: json['nameEn'] as String? ?? json['name'] as String? ?? '',
    description: json['description'] as String? ?? '',
    price: (json['price'] as num).toDouble(),
    categoryId: json['categoryId'] as String,
    imageUrl: json['imageUrl'] as String? ?? '',
    available: json['available'] as bool? ?? true,
    soldOut: json['soldOut'] as bool? ?? false,
    featured: json['featured'] as bool? ?? false,
    sortOrder: json['sortOrder'] as int? ?? 0,
    discountPercent: (json['discountPercent'] as num?)?.toDouble() ?? 0,
    discountApplied: json['discountApplied'] as bool? ?? false,
    options: parseJsonList(json['options'], DishOption.fromJson),
    stockQty: (json['stockQty'] as num?)?.toInt(),
    prestoPrice: (json['prestoPrice'] as num?)?.toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nameIt': nameIt,
    'nameEn': nameEn,
    'description': description,
    'price': price,
    'categoryId': categoryId,
    'imageUrl': imageUrl,
    'available': available,
    'soldOut': soldOut,
    'featured': featured,
    'sortOrder': sortOrder,
    'discountPercent': discountPercent,
    'discountApplied': discountApplied,
    'options': options.map((option) => option.toJson()).toList(),
    if (stockQty != null) 'stockQty': stockQty,
    if (prestoPrice != null) 'prestoPrice': prestoPrice,
  };
}

class CafeTable {
  CafeTable({
    required this.id,
    required this.number,
    required this.qrSlug,
    this.zone = 'Main Floor',
    this.seats = 4,
    this.status = TableStatus.free,
    this.guests = 0,
    this.archived = false,
  });

  final String id;
  String number;
  String qrSlug;
  String zone;
  int seats;
  TableStatus status;
  int guests;

  /// A deleted table is only archived: it disappears from the floor, QR codes
  /// and guest menu, but its receipts keep pointing at it.
  bool archived;

  factory CafeTable.fromJson(Map<String, dynamic> json) => CafeTable(
    id: json['id'] as String,
    number: json['number'] as String,
    qrSlug: json['qrSlug'] as String,
    zone: json['zone'] as String? ?? 'Main Floor',
    seats: json['seats'] as int? ?? 4,
    status: TableStatus.values.firstWhere(
      (value) => value.name == json['status'],
      orElse: () => TableStatus.free,
    ),
    guests: json['guests'] as int? ?? 0,
    archived: json['archived'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'qrSlug': qrSlug,
    'zone': zone,
    'seats': seats,
    'status': status.name,
    'guests': guests,
  };
}

class OrderLine {
  OrderLine({
    required this.menuItemId,
    required this.name,
    required this.qty,
    required this.unitPrice,
    this.listUnitPrice,
    this.round = 1,
    this.id,
    this.choices = const [],
  });

  /// Database row id of a sent line; null for cart lines and local-only lines.
  final String? id;
  final String menuItemId;
  final String name;
  int qty;
  final double unitPrice;
  final double? listUnitPrice;
  final int round;

  /// Ingredients removed and extras added, compared with the dish defaults.
  final List<LineChoice> choices;

  double get total => qty * unitPrice;

  /// Lines of one dish merge only when their choices match.
  String get mergeKey => '$menuItemId#${choiceKey(choices)}';

  /// A copy with another quantity, keeping prices and choices.
  OrderLine withQty(int value) => OrderLine(
    menuItemId: menuItemId,
    name: name,
    qty: value,
    unitPrice: unitPrice,
    listUnitPrice: listUnitPrice,
    round: round,
    id: id,
    choices: choices,
  );

  /// Cash taken off this line. Uses the menu price frozen when the line was saved
  /// and the charged unit price from the same stamp as checkout.
  double get discountAmount {
    final list = listUnitPrice;
    if (list == null) return 0;
    final off = (list - unitPrice) * qty;
    if (off <= 0) return 0;
    return (off * 100).round() / 100;
  }

  factory OrderLine.fromJson(Map<String, dynamic> json) => OrderLine(
    menuItemId: json['menuItemId'] as String,
    name: json['name'] as String,
    qty: json['qty'] as int,
    unitPrice: (json['unitPrice'] as num).toDouble(),
    listUnitPrice: (json['listUnitPrice'] as num?)?.toDouble(),
    round: json['round'] as int? ?? 1,
    id: json['id'] as String?,
    choices: parseJsonList(json['choices'], LineChoice.fromJson),
  );

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    'menuItemId': menuItemId,
    'name': name,
    'qty': qty,
    'unitPrice': unitPrice,
    if (listUnitPrice != null) 'listUnitPrice': listUnitPrice,
    'round': round,
    if (choices.isNotEmpty) 'choices': choices.map((choice) => choice.toJson()).toList(),
  };
}

class CafeOrder {
  CafeOrder({
    required this.id,
    required this.tableId,
    required this.tableNumber,
    required this.status,
    required this.createdAt,
    required this.lines,
    this.notes = '',
    this.cashierId,
    this.awaitingCustomerConfirmation = false,
    this.refusalNotice = '',
    this.paymentTypeId,
    this.serviceType = 'dine_in',
    this.yearMonth,
    this.shiftOrderNumber,
  });

  final String id;
  final String tableId;
  final String tableNumber;
  OrderStatus status;
  final DateTime createdAt;
  final List<OrderLine> lines;
  final String notes;
  String? cashierId;
  bool awaitingCustomerConfirmation;
  String refusalNotice;
  String? paymentTypeId;
  String serviceType;
  String? yearMonth;
  int? shiftOrderNumber;

  int get itemCount => lines.fold(0, (sum, line) => sum + line.qty);
  double get subtotal => lines.fold(0, (sum, line) => sum + line.total);
  int get latestRound => lines.fold(
    1,
    (latest, line) => line.round > latest ? line.round : latest,
  );
  List<OrderLine> linesInRound(int round) =>
      lines.where((line) => line.round == round).toList();

  factory CafeOrder.fromJson(Map<String, dynamic> json) => CafeOrder(
    id: json['id'] as String,
    tableId: json['tableId'] as String,
    tableNumber: json['tableNumber'] as String? ?? json['tableId'] as String,
    status: OrderStatus.values.firstWhere(
      (value) => value.name == json['status'],
      orElse: () => OrderStatus.received,
    ),
    createdAt: DateTime.parse(json['createdAt'] as String),
    notes: json['notes'] as String? ?? '',
    cashierId: json['cashierId'] as String?,
    awaitingCustomerConfirmation:
        json['awaitingCustomerConfirmation'] as bool? ?? false,
    refusalNotice: json['refusalNotice'] as String? ?? '',
    paymentTypeId: json['paymentTypeId'] as String?,
    serviceType: json['serviceType'] as String? ?? 'dine_in',
    yearMonth: json['yearMonth'] as String?,
    shiftOrderNumber: (json['shiftOrderNumber'] as num?)?.toInt(),
    lines: (json['lines'] as List<dynamic>)
        .map((line) => OrderLine.fromJson(line as Map<String, dynamic>))
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'tableId': tableId,
    'tableNumber': tableNumber,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'notes': notes,
    'cashierId': cashierId,
    'awaitingCustomerConfirmation': awaitingCustomerConfirmation,
    'refusalNotice': refusalNotice,
    'paymentTypeId': paymentTypeId,
    'serviceType': serviceType,
    'yearMonth': yearMonth,
    'shiftOrderNumber': shiftOrderNumber,
    'lines': lines.map((line) => line.toJson()).toList(),
  };
}

/// Puts [updated] (the same dish with other choices) in place of [old]. When a
/// line with the same choices is already there, the two merge.
void replaceLineChoices(List<OrderLine> lines, OrderLine old, OrderLine updated) {
  final index = lines.indexOf(old);
  if (index < 0) return;
  final twin = lines.where((line) => !identical(line, old) && line.mergeKey == updated.mergeKey);
  if (twin.isEmpty) {
    lines[index] = updated;
    return;
  }
  twin.first.qty += updated.qty;
  lines.removeAt(index);
}

class CartState {
  CartState({required this.tableId, List<OrderLine>? lines})
    : lines = lines ?? [];

  final String tableId;
  final List<OrderLine> lines;

  int get itemCount => lines.fold(0, (sum, line) => sum + line.qty);
  double get total => lines.fold(0, (sum, line) => sum + line.total);

  factory CartState.fromJson(Map<String, dynamic> json) => CartState(
    tableId: json['tableId'] as String,
    lines: (json['lines'] as List<dynamic>? ?? [])
        .map((line) => OrderLine.fromJson(line as Map<String, dynamic>))
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'tableId': tableId,
    'lines': lines.map((line) => line.toJson()).toList(),
  };
}

class PaymentType {
  PaymentType({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.enabled,
    required this.sortOrder,
    this.archived = false,
  });

  final String id;
  String nameEn;
  String nameAr;
  bool enabled;
  int sortOrder;
  bool archived;

  String label(String locale) =>
      locale == 'ar' && nameAr.isNotEmpty ? nameAr : nameEn;
}

class ExpenseCategory {
  ExpenseCategory({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.enabled,
    required this.sortOrder,
  });

  final String id;
  String nameEn;
  String nameAr;
  bool enabled;
  int sortOrder;

  String label(String locale) =>
      locale == 'ar' && nameAr.isNotEmpty ? nameAr : nameEn;
}

class PaymentMethodChange {
  PaymentMethodChange({
    required this.id,
    required this.paymentId,
    required this.actorName,
    required this.actorRole,
    required this.createdAt,
    this.oldTypeId,
    this.newTypeId,
  });

  final String id;
  final String paymentId;
  final String? oldTypeId;
  final String? newTypeId;
  final String actorName;
  final String actorRole;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'oldTypeId': oldTypeId,
    'newTypeId': newTypeId,
    'actorName': actorName,
    'createdAt': createdAt.toIso8601String(),
  };
}

/// Part of a paid sale given back: [qty] of one dish, worth [amount]. [lineKey] is the order line
/// (its database id, or `#index` on an offline till).
class PaymentRefund {
  const PaymentRefund({
    required this.lineKey,
    required this.menuItemId,
    required this.name,
    required this.qty,
    required this.amount,
    required this.reason,
    required this.at,
  });

  final String lineKey;
  final String? menuItemId;
  final String name;
  final int qty;
  final double amount;
  final String reason;
  final DateTime at;

  /// Read from the server's payments.refunds and from the offline till's copy (same keys).
  factory PaymentRefund.fromJson(Map<String, dynamic> json) => PaymentRefund(
        lineKey: json['line_id'] as String? ?? '',
        menuItemId: json['menu_item_id'] as String?,
        name: json['name'] as String? ?? '',
        qty: (json['qty'] as num?)?.toInt() ?? 0,
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        reason: json['reason'] as String? ?? '',
        at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );

  Map<String, dynamic> toJson() => {
        'line_id': lineKey,
        'menu_item_id': menuItemId,
        'name': name,
        'qty': qty,
        'amount': amount,
        'reason': reason,
        'at': at.toIso8601String(),
      };

  static List<PaymentRefund> listFrom(Object? value) => [
        if (value is List)
          for (final row in value)
            if (row is Map) PaymentRefund.fromJson(Map<String, dynamic>.from(row)),
      ];
}

/// The key a refund or a split names an order line by: its database id, or `#index` on an
/// offline till.
String orderLineKey(OrderLine line, int index) => line.id ?? '#$index';

/// The picked part of [lines]: each line with the quantity [picks] gives its key (see
/// [orderLineKey]), lines picked 0 left out.
List<OrderLine> splitLines(List<OrderLine> lines, Map<String, int> picks) => [
      for (final (index, line) in lines.indexed)
        if ((picks[orderLineKey(line, index)] ?? 0) > 0) line.withQty(picks[orderLineKey(line, index)]!.clamp(0, line.qty)),
    ];

/// What giving back [qty] of [line] (one of the sale's [lines]) returns, as refund_payment_line
/// works it out: the dish's share of what was paid, so a service charge is shared fairly, and
/// the last dish refunded gets whatever is left, so the refunds never pass the total.
double refundAmount(Payment payment, List<OrderLine> lines, OrderLine line, int qty) {
  double cents(double value) => (value * 100).roundToDouble() / 100;
  final linesQty = lines.fold<int>(0, (sum, item) => sum + item.qty);
  final linesTotal = lines.fold<double>(0, (sum, item) => sum + item.total);
  final doneAll = payment.refunds.fold<int>(0, (sum, refund) => sum + refund.qty);
  final left = cents(payment.netTotal);
  if (doneAll + qty >= linesQty) return left;
  if (linesTotal == 0) return 0;
  final share = cents(line.unitPrice * qty * payment.totalDue / linesTotal);
  return share < left ? share : left;
}

class Payment {
  Payment({
    required this.id,
    required this.orderId,
    required this.tableId,
    required this.totalDue,
    required this.cashReceived,
    required this.changeDue,
    required this.cashierId,
    required this.shiftId,
    required this.paidAt,
    this.paymentTypeId,
    this.yearMonth,
    this.shiftOrderNumber,
    this.monthlyOrderNumber,
    this.shiftDisplayNumber,
    this.monthlyDisplayNumber,
    this.tableNumber = '',
    this.isTakeout = false,
    this.cashierName = '',
    this.paymentTypeNameEn,
    this.paymentTypeNameAr,
    this.voidedAt,
    this.voidReason,
    this.splitGroup,
    this.reissueOf,
    this.prestoRate,
    List<PaymentMethodChange>? changes,
    List<PaymentRefund>? refunds,
  })  : changes = changes ?? [],
        refunds = refunds ?? [];

  final String id;
  final String orderId;
  final String tableId;
  /// Copies saved with the receipt, so it reads the same after a table, cashier or method is removed.
  final String tableNumber;
  final bool isTakeout;
  final String cashierName;
  final String? paymentTypeNameEn;
  final String? paymentTypeNameAr;
  final double totalDue;
  final double cashReceived;
  final double changeDue;
  final String cashierId;
  final String shiftId;
  final DateTime paidAt;
  String? paymentTypeId;
  final String? yearMonth;
  final int? shiftOrderNumber;
  final int? monthlyOrderNumber;
  final String? shiftDisplayNumber;
  final String? monthlyDisplayNumber;
  /// Set when the sale was voided; a voided sale stays listed but counts toward no total.
  DateTime? voidedAt;
  String? voidReason;

  /// The parent order id shared by every part of a split bill; null for a whole-bill sale.
  final String? splitGroup;

  /// The voided sale this one re-rang, keeping its order number.
  final String? reissueOf;

  /// Set on a Presto (delivery app) sale: the cut Presto took when it was sold, 0.15 for 15%.
  final double? prestoRate;

  bool get isPresto => prestoRate != null;

  /// What Presto keeps of this sale: what was paid, less refunds, times its rate. 0 otherwise.
  double get prestoCommission {
    final rate = prestoRate;
    if (rate == null || isVoided) return 0;
    return (netTotal * rate * 100).roundToDouble() / 100;
  }

  final List<PaymentMethodChange> changes;

  /// Dishes given back after the sale, oldest first.
  final List<PaymentRefund> refunds;

  bool get isVoided => voidedAt != null;

  double get refundedTotal => refunds.fold(0, (sum, refund) => sum + refund.amount);

  /// What the sale is worth after its refunds.
  double get netTotal => totalDue - refundedTotal;

  /// How many of the order line [lineKey] were already given back.
  int refundedQty(String lineKey) => refunds.where((refund) => refund.lineKey == lineKey).fold(0, (sum, refund) => sum + refund.qty);

  factory Payment.fromJson(Map<String, dynamic> json) => Payment(
    id: json['id'] as String,
    orderId: json['orderId'] as String,
    tableId: json['tableId'] as String,
    totalDue: (json['totalDue'] as num).toDouble(),
    cashReceived: (json['cashReceived'] as num).toDouble(),
    changeDue: (json['changeDue'] as num).toDouble(),
    cashierId: json['cashierId'] as String,
    shiftId: json['shiftId'] as String,
    paidAt: DateTime.parse(json['paidAt'] as String),
    paymentTypeId: json['paymentTypeId'] as String?,
    yearMonth: json['yearMonth'] as String?,
    shiftOrderNumber: (json['shiftOrderNumber'] as num?)?.toInt(),
    monthlyOrderNumber: (json['monthlyOrderNumber'] as num?)?.toInt(),
    shiftDisplayNumber: json['shiftDisplayNumber'] as String?,
    monthlyDisplayNumber: json['monthlyDisplayNumber'] as String?,
    tableNumber: json['tableNumber'] as String? ?? '',
    isTakeout: json['isTakeout'] as bool? ?? false,
    cashierName: json['cashierName'] as String? ?? '',
    paymentTypeNameEn: json['paymentTypeNameEn'] as String?,
    paymentTypeNameAr: json['paymentTypeNameAr'] as String?,
    voidedAt: DateTime.tryParse(json['voidedAt'] as String? ?? ''),
    voidReason: json['voidReason'] as String?,
    splitGroup: json['splitGroup'] as String?,
    reissueOf: json['reissueOf'] as String?,
    prestoRate: (json['prestoRate'] as num?)?.toDouble(),
    refunds: PaymentRefund.listFrom(json['refunds']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'orderId': orderId,
    'tableId': tableId,
    'tableNumber': tableNumber,
    'isTakeout': isTakeout,
    'cashierName': cashierName,
    'paymentTypeNameEn': paymentTypeNameEn,
    'paymentTypeNameAr': paymentTypeNameAr,
    'totalDue': totalDue,
    'cashReceived': cashReceived,
    'changeDue': changeDue,
    'cashierId': cashierId,
    'shiftId': shiftId,
    'paidAt': paidAt.toIso8601String(),
    'paymentTypeId': paymentTypeId,
    'yearMonth': yearMonth,
    'shiftOrderNumber': shiftOrderNumber,
    'monthlyOrderNumber': monthlyOrderNumber,
    'shiftDisplayNumber': shiftDisplayNumber,
    'monthlyDisplayNumber': monthlyDisplayNumber,
    'voidedAt': voidedAt?.toIso8601String(),
    'voidReason': voidReason,
    'splitGroup': splitGroup,
    'reissueOf': reissueOf,
    if (prestoRate != null) 'prestoRate': prestoRate,
    'changes': changes.map((change) => change.toJson()).toList(),
    'refunds': refunds.map((refund) => refund.toJson()).toList(),
  };
}

/// How many bills [payments] hold that still count as sales: not voided, not refunded down to
/// nothing, and every part of a split bill counted once.
int countBills(Iterable<Payment> payments) => {
  for (final payment in payments)
    if (!payment.isVoided && payment.netTotal > 0) payment.splitGroup ?? payment.id,
}.length;

class CashShift {
  CashShift({
    required this.id,
    required this.cashierId,
    required this.openedAt,
    required this.openingCash,
    this.closedAt,
    this.cashSales = 0,
    this.cashRefunds = 0,
    this.cashAdjustments = 0,
    this.actualCash,
    this.transactionCount = 0,
  });

  final String id;
  final String cashierId;
  final DateTime openedAt;
  DateTime? closedAt;
  double openingCash;
  double cashSales;
  double cashRefunds;
  double cashAdjustments;
  double? actualCash;
  int transactionCount;

  bool get isOpen => closedAt == null;
  double drawerCash({required double cashTaken, required double cashPaidOut}) =>
      openingCash + cashTaken - cashPaidOut - cashRefunds + cashAdjustments;
  double get expectedCash =>
      openingCash + cashSales - cashRefunds + cashAdjustments;
  double? get difference =>
      actualCash == null ? null : actualCash! - expectedCash;

  factory CashShift.fromJson(Map<String, dynamic> json) => CashShift(
    id: json['id'] as String,
    cashierId: json['cashierId'] as String,
    openedAt: DateTime.parse(json['openedAt'] as String),
    closedAt: json['closedAt'] == null
        ? null
        : DateTime.parse(json['closedAt'] as String),
    openingCash: (json['openingCash'] as num?)?.toDouble() ?? 0,
    cashSales: (json['cashSales'] as num?)?.toDouble() ?? 0,
    cashRefunds: (json['cashRefunds'] as num?)?.toDouble() ?? 0,
    cashAdjustments: (json['cashAdjustments'] as num?)?.toDouble() ?? 0,
    actualCash: (json['actualCash'] as num?)?.toDouble(),
    transactionCount: json['transactionCount'] as int? ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'cashierId': cashierId,
    'openedAt': openedAt.toIso8601String(),
    'closedAt': closedAt?.toIso8601String(),
    'openingCash': openingCash,
    'cashSales': cashSales,
    'cashRefunds': cashRefunds,
    'cashAdjustments': cashAdjustments,
    'actualCash': actualCash,
    'transactionCount': transactionCount,
  };
}

class ShiftExpense {
  ShiftExpense({
    required this.id,
    required this.shiftId,
    required this.cashierId,
    required this.paidToCafe,
    required this.amount,
    required this.description,
    required this.createdAt,
    this.paidToCashierId,
    this.kind = 'cash_out',
    this.voided = false,
    this.editedFrom,
    this.displayNumber,
    this.categoryId,
    this.categoryNameEn,
    this.categoryNameAr,
    this.cashierName = '',
    this.paidToCashierName = '',
    this.staffId,
    this.staffName = '',
  });

  final String id;
  final String shiftId;
  final String cashierId;
  /// Names saved with the expense, so it reads the same after a cashier is deleted.
  final String cashierName;
  final String paidToCashierName;
  final bool paidToCafe;
  final String? paidToCashierId;

  /// The employee this expense is for (a tag; the cash totals do not change), with the name saved with it.
  final String? staffId;
  final String staffName;
  final double amount;
  final String description;
  final DateTime createdAt;
  final String kind;
  final bool voided;
  final String? editedFrom;
  final String? displayNumber;
  final String? categoryId;
  final String? categoryNameEn;
  final String? categoryNameAr;

  String get shortId =>
      (displayNumber == null || displayNumber!.isEmpty) ? id : displayNumber!;

  /// Who the money went to or who it is for: the withdrawal's payee, else the tagged employee.
  String get employeeName => paidToCashierName.isNotEmpty ? paidToCashierName : staffName;

}

class StaffCall {
  StaffCall({
    required this.id,
    required this.tableId,
    required this.tableNumber,
    required this.createdAt,
    this.kind = 'assistance',
    this.resolved = false,
  });

  final String id;
  final String tableId;
  final String tableNumber;
  final DateTime createdAt;
  final String kind;
  bool resolved;

  factory StaffCall.fromJson(Map<String, dynamic> json) => StaffCall(
    id: json['id'] as String,
    tableId: json['tableId'] as String,
    tableNumber: json['tableNumber'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    kind: json['kind'] as String? ?? 'assistance',
    resolved: json['resolved'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'tableId': tableId,
    'tableNumber': tableNumber,
    'createdAt': createdAt.toIso8601String(),
    'kind': kind,
    'resolved': resolved,
  };
}
