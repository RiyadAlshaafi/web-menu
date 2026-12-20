part of 'app_database.dart';

/// Offline mode: the same data the server keeps online, saved in a SQLite file on this PC
/// ([LocalStateStore]). Each method here stands in for one server call, with the same rules
/// (numbering, shift totals, PIN lockout), so the screens work unchanged without any internet.
extension AppDatabaseLocal on AppDatabase {
  LocalStateStore get _store => _localStore!;

  // ------------------------------------------------------------------ report

  /// The summary report from every sale and expense in the SQLite file (not only the ones
  /// loaded for the screens), with removed staff too, so their expenses keep their names.
  SalesReport _localSalesReport(DateTime from, DateTime to, {bool withDishes = true}) => SalesReport.fromRows(
        from: from,
        to: to,
        payments: [for (final row in _store.readRecords('payments')) _paymentFromLocal(row)],
        expenses: [for (final row in _store.readRecords('expenses')) _expenseFromLocal(row)],
        paymentTypes: _paymentTypes,
        expenseCategories: _expenseCategories,
        staff: [for (final row in _docRows('cashiers')) Cashier.fromJson(row)],
        orders: withDishes ? [for (final row in _store.readRecords('orders')) CafeOrder.fromJson(row)] : null,
      );

  /// Dishes sold in each period, from every sale saved on this PC (admin_dish_sales_periods offline).
  List<DishSalesPeriod> _localDishSalesByPeriod(List<({DateTime from, DateTime to})> periods) => SalesReport.dishesSoldByPeriod(
        [for (final row in _store.readRecords('orders')) CafeOrder.fromJson(row)],
        [for (final row in _store.readRecords('payments')) _paymentFromLocal(row)],
        periods,
      );

  // ------------------------------------------------------------------ load

  void _loadLocal() {
    restaurantId = _localCafeId;
    final cafe = _store.readDoc('cafe');
    if (cafe is Map) _cafe = {..._cafe, ...Map<String, dynamic>.from(cafe)};
    _locale = _store.readDoc('locale') as String? ?? defaultLocale;
    final admin = _localAdminDoc();
    anyAdmin = admin != null;
    // "Remember me" lasts until rememberUntil (half a day), not forever; older saves without
    // it ask for the password once.
    final rememberUntil = DateTime.tryParse(admin?['rememberUntil'] as String? ?? '');
    _rememberAdmin = (admin?['remember'] as bool? ?? false) &&
        rememberUntil != null &&
        rememberUntil.isAfter(DateTime.now().toUtc());
    _admin = admin != null && _rememberAdmin ? _localAdminAccount(admin) : null;
    _cashiers = [
      for (final row in _docRows('cashiers'))
        if (row['active'] as bool? ?? true) Cashier.fromJson(row),
    ];
    _tables = [for (final row in _docRows('tables')) CafeTable.fromJson(row)];
    _categories = [for (final row in _docRows('categories')) MenuCategory.fromJson(row)];
    _kitchens = [for (final row in _docRows('kitchens')) Kitchen.fromJson(row)];
    _menuItems = [for (final row in _docRows('menuItems')) MenuItem.fromJson(row)];
    _paymentTypes = [for (final row in _docRows('paymentTypes')) _paymentTypeFromLocal(row)];
    _expenseCategories = [for (final row in _docRows('expenseCategories')) _expenseCategoryFromLocal(row)];
    if (_paymentTypes.isEmpty && _expenseCategories.isEmpty) _seedLocal();
    _orders = [for (final row in _store.readRecords('orders')) CafeOrder.fromJson(row)];
    _payments = [for (final row in _store.readRecords('payments')) _paymentFromLocal(row)]
      ..sort((a, b) => b.paidAt.compareTo(a.paidAt));
    _shifts = [for (final row in _store.readRecords('shifts')) CashShift.fromJson(row)]
      ..sort((a, b) => b.openedAt.compareTo(a.openedAt));
    _expenses = [for (final row in _store.readRecords('expenses')) _expenseFromLocal(row)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _carts = {
      for (final row in _docRows('carts')) row['tableId'] as String: CartState.fromJson(row),
    };
    _calls = [];
    salesHasMore = false;
    loadedOnce = true;
  }

  /// First start: the same payment methods and expense types a new online cafe gets.
  void _seedLocal() {
    _paymentTypes = [
      PaymentType(id: Secrets.id(), nameEn: 'Cash', nameAr: 'نقداً', enabled: true, sortOrder: 0),
      PaymentType(id: Secrets.id(), nameEn: 'Card', nameAr: 'بطاقة', enabled: true, sortOrder: 1),
      PaymentType(id: Secrets.id(), nameEn: 'Bank Transfer', nameAr: 'تحويل مصرفي', enabled: true, sortOrder: 2),
      PaymentType(id: Secrets.id(), nameEn: 'Mobile Wallet', nameAr: 'محفظة', enabled: true, sortOrder: 3),
    ];
    _expenseCategories = [
      ExpenseCategory(id: Secrets.id(), nameEn: 'Café Expense', nameAr: 'مصروف المقهى', enabled: true, sortOrder: 0),
      ExpenseCategory(id: Secrets.id(), nameEn: 'Cash Withdrawal', nameAr: 'سحب نقدي', enabled: true, sortOrder: 1),
    ];
    _saveLocalCatalog();
  }

  List<Map<String, dynamic>> _docRows(String key) => [
    for (final row in (_store.readDoc(key) as List? ?? const [])) Map<String, dynamic>.from(row as Map),
  ];

  /// Closes this PC's local database and leaves offline mode (Windows keeps open files locked).
  void closeLocal() {
    _localStore?.close();
    _localStore = null;
    localCashierId = null;
  }

  // ------------------------------------------------------------------ save

  /// Saves the small collections (menu, settings, cashiers, payment and expense types) whole.
  void _saveLocalCatalog() {
    _store.transaction(() {
      _store.writeDoc('cafe', _cafe);
      _store.writeDoc('locale', _locale);
      _store.writeDoc('tables', [for (final t in _tables) {...t.toJson(), 'archived': t.archived}]);
      _store.writeDoc('categories', [for (final c in _categories) c.toJson()]);
      _store.writeDoc('kitchens', [for (final k in _kitchens) k.toJson()]);
      _store.writeDoc('menuItems', [for (final m in _menuItems) m.toJson()]);
      _store.writeDoc('paymentTypes', [for (final p in _paymentTypes) _paymentTypeToLocal(p)]);
      _store.writeDoc('expenseCategories', [for (final e in _expenseCategories) _expenseCategoryToLocal(e)]);
      _saveLocalCashierRows();
    });
  }

  /// Cashier rows keep removed cashiers (inactive) so old receipts still name them.
  void _saveLocalCashierRows() {
    final saved = {for (final row in _docRows('cashiers')) row['id'] as String: row};
    for (final cashier in _cashiers) {
      saved[cashier.id] = {...?saved[cashier.id], ...cashier.toJson()};
    }
    _store.writeDoc('cashiers', saved.values.toList());
  }

  // ------------------------------------------------------------------ admin

  Map<String, dynamic>? _localAdminDoc() {
    final doc = _store.readDoc('admin');
    return doc is Map ? Map<String, dynamic>.from(doc) : null;
  }

  AdminAccount _localAdminAccount(Map<String, dynamic> doc) =>
      AdminAccount(email: doc['email'] as String, displayName: doc['displayName'] as String? ?? 'Admin');

  /// Creates the one admin of this PC. Returns an error code, or null.
  String? createLocalAdmin({required String email, required String password}) {
    if (_localAdminDoc() != null) return 'admin_exists';
    final salt = Secrets.publicId(16);
    _store.writeDoc('admin', {
      'email': email,
      'displayName': 'Admin',
      'salt': salt,
      'hash': _localHash(password, salt),
      'remember': false,
    });
    anyAdmin = true;
    _admin = AdminAccount(email: email);
    return null;
  }

  /// Whether [email] and [password] match this PC's admin; signs them in when they do.
  /// Wrong tries lock the admin for longer and longer (see [_adminLockFor]); while locked even the
  /// right password is refused, so the till cannot be guessed at. [localAdminLockedFor] says how long.
  bool signInLocalAdmin({required String email, required String password, required bool remember}) {
    final doc = _localAdminDoc();
    if (doc == null || localAdminLockedFor != null) return false;
    final rightEmail = (doc['email'] as String).toLowerCase() == email.trim().toLowerCase();
    if (!rightEmail || !_sameHash(_localHash(password, doc['salt'] as String), doc['hash'] as String)) {
      final failed = (doc['failed'] as int? ?? 0) + 1;
      final lock = _adminLockFor(failed);
      _store.writeDoc('admin', {
        ...doc,
        'failed': failed,
        'lockedUntil': lock == null ? null : DateTime.now().toUtc().add(lock).toIso8601String(),
      });
      return false;
    }
    final now = DateTime.now().toUtc();
    _store.writeDoc('admin', {
      ...doc,
      'failed': 0,
      'lockedUntil': null,
      'remember': remember,
      'rememberUntil': remember ? now.add(_adminRemember).toIso8601String() : null,
    });
    _rememberAdmin = remember;
    _admin = _localAdminAccount(doc);
    return true;
  }

  /// How long the admin sign-in is still locked after too many wrong passwords; null when it is not.
  Duration? get localAdminLockedFor {
    final until = DateTime.tryParse(_localAdminDoc()?['lockedUntil'] as String? ?? '');
    final now = DateTime.now().toUtc();
    if (until == null || !until.isAfter(now)) return null;
    return until.difference(now);
  }

  /// Changes the admin password after checking [current]. Returns false when [current] is wrong.
  bool changeLocalAdminPassword({required String current, required String next}) {
    final doc = _localAdminDoc();
    if (doc == null || !_sameHash(_localHash(current, doc['salt'] as String), doc['hash'] as String)) return false;
    final salt = Secrets.publicId(16);
    _store.writeDoc('admin', {...doc, 'salt': salt, 'hash': _localHash(next, salt)});
    return true;
  }

  /// The admin's email, shown when a forgotten password is reset; null when there is no admin.
  String? get localAdminEmail => _localAdminDoc()?['email'] as String?;

  /// Ids of setup reset tickets already used on this PC, so a copied ticket cannot be used twice.
  Set<String> get usedLocalAdminResets => {
    for (final nonce in (_store.readDoc('adminResets') as List? ?? const [])) nonce as String,
  };

  /// Forgotten password: sets [next] from a setup reset ticket ([nonce]) without the old one.
  /// Only the admin's password changes; sales, menu and settings stay. Returns false when there
  /// is no admin or the ticket was already used.
  bool resetLocalAdminPassword({required String nonce, required String next}) {
    final doc = _localAdminDoc();
    final used = usedLocalAdminResets;
    if (doc == null || used.contains(nonce)) return false;
    final salt = Secrets.publicId(16);
    _store.transaction(() {
      _store.writeDoc('admin', {
        ...doc,
        'salt': salt,
        'hash': _localHash(next, salt),
        'remember': false,
        'failed': 0,
        'lockedUntil': null,
        'resetAt': DateTime.now().toUtc().toIso8601String(),
      });
      _store.writeDoc('adminResets', [...used, nonce]);
    });
    _rememberAdmin = false;
    return true;
  }

  void signOutLocalAdmin() {
    final doc = _localAdminDoc();
    if (doc != null) _store.writeDoc('admin', {...doc, 'remember': false});
    _rememberAdmin = false;
    _admin = null;
  }

  // ------------------------------------------------------------------ cashiers

  String _localCreateCashier(String name, String pin, String initials, String role, {bool usesDevice = false}) {
    final cashier = Cashier(
      id: Secrets.id(),
      name: name,
      initials: initials,
      role: role,
      usesDevice: role == StaffJob.server && usesDevice,
    );
    final salt = Secrets.publicId(16);
    _cashiers = [..._cashiers, cashier];
    _store.transaction(() {
      _saveLocalCashierRows();
      if (!cashier.canSignIn) return;
      final pins = _localPins();
      pins[cashier.id] = {'salt': salt, 'hash': _localHash(pin, salt), 'failed': 0};
      _store.writeDoc('cashierPins', pins);
    });
    return cashier.id;
  }

  Map<String, dynamic> _localPins() {
    final doc = _store.readDoc('cashierPins');
    return doc is Map ? Map<String, dynamic>.from(doc) : <String, dynamic>{};
  }

  /// Same answer shape and lockout as the server's cashier_login: 5 wrong PINs lock 15 minutes.
  Map<String, dynamic> _localLoginCashier(String cashierId, String pin) {
    final pins = _localPins();
    final saved = pins[cashierId];
    if (saved is! Map || !_cashiers.any((c) => c.id == cashierId)) return {'ok': false};
    final entry = Map<String, dynamic>.from(saved);
    final lockedUntil = DateTime.tryParse(entry['lockedUntil'] as String? ?? '');
    final now = DateTime.now().toUtc();
    if (lockedUntil != null && lockedUntil.isAfter(now)) {
      return {'ok': false, 'code': 'locked', 'retry_after_seconds': lockedUntil.difference(now).inSeconds};
    }
    if (!_sameHash(_localHash(pin, entry['salt'] as String), entry['hash'] as String)) {
      final failed = (entry['failed'] as int? ?? 0) + 1;
      pins[cashierId] = {
        ...entry,
        'failed': failed >= _maxPinTries ? 0 : failed,
        'lockedUntil': failed >= _maxPinTries ? now.add(_pinLock).toIso8601String() : null,
      };
      _store.writeDoc('cashierPins', pins);
      return {'ok': false};
    }
    pins[cashierId] = {...entry, 'failed': 0, 'lockedUntil': null};
    _store.writeDoc('cashierPins', pins);
    localCashierId = cashierId;
    restaurantId = _localCafeId;
    final waiter = _cashiers.any((c) => c.id == cashierId && c.isWaiter);
    return {'ok': true, 'restaurant_id': _localCafeId, 'kind': waiter ? 'waiter' : 'till'};
  }

  String? _localDeactivateCashier(String id) {
    final rows = _docRows('cashiers');
    _cashiers = _cashiers.where((item) => item.id != id).toList();
    _store.writeDoc('cashiers', [
      for (final row in rows) row['id'] == id ? {...row, 'active': false} : row,
    ]);
    return null;
  }

  // ------------------------------------------------------------------ payment & expense types

  String? _localAddPaymentType(String nameEn, String nameAr) {
    final sort = _paymentTypes.fold<int>(0, (max, t) => t.sortOrder > max ? t.sortOrder : max) + 1;
    _paymentTypes = [
      ..._paymentTypes,
      PaymentType(id: Secrets.id(), nameEn: nameEn, nameAr: nameAr, enabled: true, sortOrder: sort),
    ];
    _saveLocalCatalog();
    return null;
  }

  /// The cafe's Presto payment type, made on the first Presto sale like the server does: off, so
  /// no cashier picks it for a normal sale.
  String _localPrestoPaymentType() {
    final saved = _cafe['prestoPaymentTypeId'] as String?;
    if (saved != null && _paymentTypes.any((type) => type.id == saved)) return saved;
    // A type the owner already named Presto is taken over and switched off, as on the server.
    final named = _paymentTypes.where((type) => !type.archived && type.nameEn.trim().toLowerCase() == 'presto').firstOrNull;
    final type = named == null
        ? PaymentType(id: Secrets.id(), nameEn: 'Presto', nameAr: 'بريستو', enabled: false, sortOrder: 900)
        : PaymentType(id: named.id, nameEn: named.nameEn, nameAr: named.nameAr, enabled: false, sortOrder: named.sortOrder);
    _paymentTypes = [for (final other in _paymentTypes) if (other.id != type.id) other, type];
    _cafe = {..._cafe, 'prestoPaymentTypeId': type.id};
    _saveLocalCatalog();
    return type.id;
  }

  String? _localSavePaymentType(PaymentType type) {
    _paymentTypes = [for (final t in _paymentTypes) t.id == type.id ? type : t];
    _saveLocalCatalog();
    return null;
  }

  /// A method already used on a receipt is archived instead, like the server's history rule.
  String? _localDeletePaymentType(String id) {
    final used = _payments.any((p) => p.paymentTypeId == id);
    _paymentTypes = used
        ? [
            for (final t in _paymentTypes)
              if (t.id == id) (t..archived = true) else t,
          ]
        : _paymentTypes.where((t) => t.id != id).toList();
    _saveLocalCatalog();
    return null;
  }

  String? _localAddExpenseCategory(String nameEn, String nameAr) {
    final sort = _expenseCategories.fold<int>(0, (max, t) => t.sortOrder > max ? t.sortOrder : max) + 1;
    _expenseCategories = [
      ..._expenseCategories,
      ExpenseCategory(id: Secrets.id(), nameEn: nameEn, nameAr: nameAr, enabled: true, sortOrder: sort),
    ];
    _saveLocalCatalog();
    return null;
  }

  String? _localSaveExpenseCategory(ExpenseCategory category) {
    _expenseCategories = [for (final c in _expenseCategories) c.id == category.id ? category : c];
    _saveLocalCatalog();
    return null;
  }

  /// A type already used by an expense is switched off instead of deleted.
  String? _localDeleteExpenseCategory(String id) {
    final used = _expenses.any((e) => e.categoryId == id);
    _expenseCategories = used
        ? [
            for (final c in _expenseCategories)
              if (c.id == id) (c..enabled = false) else c,
          ]
        : _expenseCategories.where((c) => c.id != id).toList();
    _saveLocalCatalog();
    return null;
  }

  // ------------------------------------------------------------------ sales

  /// The cashier's open shift, opened at sign-in by the store.
  CashShift? get _localOpenShift {
    final cashierId = localCashierId;
    if (cashierId == null) return null;
    return _shifts.where((s) => s.isOpen && s.cashierId == cashierId).firstOrNull;
  }

  /// A paid takeout sale, numbered like the server does (monthly receipt number, shared daily
  /// order number, both in Tripoli time) and added to the shift's totals.
  /// [reissueOf] re-rings a sale voided today under its order number, with a new receipt number.
  String? _localQuickTakeout(List<OrderLine> lines, String? paymentTypeId, {String? reissueOf, bool presto = false}) {
    final cashierId = localCashierId;
    final shift = _localOpenShift;
    if (cashierId == null || shift == null) return 'sign in as a cashier first';
    double? prestoRate;
    if (presto) {
      if (_cafe['prestoEnabled'] != true) return 'presto is off';
      if (reissueOf != null) return 'cannot reissue';
      prestoRate = (_cafe['prestoRate'] as num?)?.toDouble() ?? 0;
      paymentTypeId = _localPrestoPaymentType();
    }
    int? keptDay;
    if (reissueOf != null) {
      final source = _payments.where((p) => p.id == reissueOf).firstOrNull;
      final today = _tripoliKey(DateTime.now().toUtc(), withDay: true);
      if (source == null || !source.isVoided || source.isPresto || source.shiftOrderNumber == null) return 'cannot reissue';
      if (_tripoliKey(source.paidAt, withDay: true) != today) return 'cannot reissue';
      if (_payments.any((p) => p.reissueOf == source.id)) return 'already reissued';
      keptDay = source.shiftOrderNumber;
    }
    final orders = <CafeOrder>[];
    final payments = <Payment>[];
    final id = Secrets.id();
    final paidAt = DateTime.now().toUtc();
    final error = applyQuickTakeout(
      orders: orders,
      payments: payments,
      lines: lines,
      paymentTypeId: paymentTypeId,
      cashierId: cashierId,
      shiftId: shift.id,
      orderId: id,
      paymentId: id,
      paidAt: paidAt,
      prestoRate: prestoRate,
    );
    if (error != null) return error;
    final yymm = _tripoliKey(paidAt, withDay: false);
    final dayKey = _tripoliKey(paidAt, withDay: true);
    final type = _paymentTypes.where((t) => t.id == paymentTypeId).firstOrNull;
    final cashier = _cashiers.where((c) => c.id == cashierId).firstOrNull;
    final base = payments.single;
    _store.transaction(() {
      final day = keptDay ?? _nextLocalNumber('day:$dayKey');
      final month = _nextLocalNumber('month:$yymm');
      final order = orders.single
        ..yearMonth = yymm
        ..shiftOrderNumber = day;
      final payment = Payment(
        id: base.id,
        orderId: base.orderId,
        tableId: '',
        isTakeout: true,
        cashierName: cashier?.name ?? '',
        paymentTypeNameEn: type?.nameEn,
        paymentTypeNameAr: type?.nameAr,
        totalDue: base.totalDue,
        cashReceived: base.totalDue,
        changeDue: 0,
        cashierId: cashierId,
        shiftId: shift.id,
        paidAt: paidAt,
        paymentTypeId: paymentTypeId,
        yearMonth: yymm,
        shiftOrderNumber: day,
        monthlyOrderNumber: month,
        shiftDisplayNumber: formatSaleNumber(yymm, day),
        monthlyDisplayNumber: formatSaleNumber(yymm, month),
        reissueOf: reissueOf,
        prestoRate: base.prestoRate,
      );
      shift
        ..cashSales += payment.totalDue
        ..transactionCount += 1;
      _store.putRecords('orders', [order.toJson()]);
      _store.putRecords('payments', [_paymentToLocal(payment)]);
      _store.putRecords('shifts', [shift.toJson()]);
      _orders = [..._orders, order];
      _payments = [payment, ..._payments];
      _localTakeStock(lines);
      _localTakeMaterials(lines);
    });
    return null;
  }

  /// Lowers the stock of each dish in [lines], like the server's take_dish_stock trigger:
  /// never below 0, and at 0 the dish is sold out.
  void _localTakeStock(List<OrderLine> lines) {
    var changed = false;
    for (final line in lines) {
      if (line.qty <= 0) continue;
      for (final item in _menuItems.where((item) => item.id == line.menuItemId && item.stockQty != null)) {
        final left = item.stockQty! - line.qty;
        item.stockQty = left < 0 ? 0 : left;
        if (item.stockQty == 0) item.soldOut = true;
        changed = true;
      }
    }
    if (changed) _store.writeDoc('menuItems', [for (final m in _menuItems) m.toJson()]);
  }

  String? _localSetDishStock(String id, int? qty) {
    final item = _menuItems.where((item) => item.id == id).firstOrNull;
    if (item == null) return 'not_found';
    item.stockQty = qty;
    if (qty != null) item.soldOut = qty == 0;
    _saveLocalCatalog();
    return null;
  }

  /// Next value of a numbering counter (monthly receipts, daily orders, expenses).
  int _nextLocalNumber(String scope) {
    final counters = Map<String, dynamic>.from(_store.readDoc('counters') as Map? ?? const {});
    final next = (counters[scope] as int? ?? 0) + 1;
    counters[scope] = next;
    _store.writeDoc('counters', counters);
    return next;
  }

  /// `YYMM` (or `YYMMDD`) of [instant] in Tripoli time, as the server numbers sales.
  String _tripoliKey(DateTime instant, {required bool withDay}) {
    final t = toTripoli(instant);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.year % 100)}${two(t.month)}${withDay ? two(t.day) : ''}';
  }

  String? _localChangePaymentType(String paymentId, String typeId) {
    final payment = _payments.where((p) => p.id == paymentId).firstOrNull;
    if (payment == null) return 'not_found';
    if (payment.isPresto || typeId == _cafe['prestoPaymentTypeId']) return 'presto sale';
    final type = _paymentTypes.where((t) => t.id == typeId).firstOrNull;
    final changed = Payment(
      id: payment.id,
      orderId: payment.orderId,
      tableId: payment.tableId,
      tableNumber: payment.tableNumber,
      isTakeout: payment.isTakeout,
      cashierName: payment.cashierName,
      paymentTypeNameEn: type?.nameEn,
      paymentTypeNameAr: type?.nameAr,
      totalDue: payment.totalDue,
      cashReceived: payment.cashReceived,
      changeDue: payment.changeDue,
      cashierId: payment.cashierId,
      shiftId: payment.shiftId,
      paidAt: payment.paidAt,
      paymentTypeId: typeId,
      yearMonth: payment.yearMonth,
      shiftOrderNumber: payment.shiftOrderNumber,
      monthlyOrderNumber: payment.monthlyOrderNumber,
      shiftDisplayNumber: payment.shiftDisplayNumber,
      monthlyDisplayNumber: payment.monthlyDisplayNumber,
      voidedAt: payment.voidedAt,
      voidReason: payment.voidReason,
      splitGroup: payment.splitGroup,
      reissueOf: payment.reissueOf,
      prestoRate: payment.prestoRate,
      refunds: payment.refunds,
      changes: [
        ...payment.changes,
        PaymentMethodChange(
          id: Secrets.id(),
          paymentId: payment.id,
          oldTypeId: payment.paymentTypeId,
          newTypeId: typeId,
          actorName: _admin?.displayName ?? 'Admin',
          actorRole: 'admin',
          createdAt: DateTime.now().toUtc(),
        ),
      ],
    );
    _payments = [for (final p in _payments) p.id == paymentId ? changed : p];
    _store.putRecords('payments', [_paymentToLocal(changed)]);
    return null;
  }

  /// Like the server: the cashier's own sale on an open shift is marked void and leaves the
  /// shift's sales total. The order stays paid, so its table is not reopened.
  String? _localVoidPayment(String paymentId, String reason) {
    final trimmed = reason.trim();
    if (trimmed.isEmpty) return 'reason required';
    final payment = _payments.where((p) => p.id == paymentId && p.cashierId == localCashierId).firstOrNull;
    if (payment == null) return 'not_found';
    if (payment.isVoided) return 'already voided';
    final shift = _shifts.where((s) => s.id == payment.shiftId && s.isOpen).firstOrNull;
    if (shift == null) return 'shift closed';
    final counted = _localBillCounts(payment);
    _store.transaction(() {
      payment
        ..voidedAt = DateTime.now().toUtc()
        ..voidReason = trimmed.length > 200 ? trimmed.substring(0, 200) : trimmed;
      // What was already refunded left the sales and, for cash, the drawer; the void takes the rest.
      shift
        ..cashSales = max(0.0, _round2(shift.cashSales - payment.netTotal))
        ..cashRefunds = max(0.0, _round2(shift.cashRefunds - (_localIsCash(payment) ? payment.refundedTotal : 0)))
        ..transactionCount = max(0, shift.transactionCount - (counted && !_localBillCounts(payment) ? 1 : 0));
      _store.putRecords('payments', [_paymentToLocal(payment)]);
      _store.putRecords('shifts', [shift.toJson()]);
    });
    return null;
  }

  /// Whether [payment]'s bill still counts as a sale: some part of it (a split bill is one bill)
  /// is neither voided nor refunded down to nothing. Mirrors private.bill_counts.
  bool _localBillCounts(Payment payment) {
    final group = payment.splitGroup;
    return _payments.any((p) =>
        (p.id == payment.id || (group != null && p.splitGroup == group)) && !p.isVoided && p.netTotal > 0);
  }

  /// Voids every live part of the split bill [paymentId] belongs to, or none of them.
  String? _localVoidPaymentGroup(String paymentId, String reason) {
    final payment = _payments.where((p) => p.id == paymentId).firstOrNull;
    final group = payment?.splitGroup;
    if (payment == null || group == null) return _localVoidPayment(paymentId, reason);
    final parts = _payments.where((p) => p.splitGroup == group && !p.isVoided).toList();
    for (final part in parts) {
      if (part.cashierId != localCashierId) return 'not_found';
      if (!_shifts.any((s) => s.id == part.shiftId && s.isOpen)) return 'shift closed';
    }
    for (final part in parts) {
      final error = _localVoidPayment(part.id, reason);
      if (error != null) return error;
    }
    return null;
  }

  /// A sale paid in cash: no payment type, or a type named Cash (as refund_payment_line decides).
  bool _localIsCash(Payment payment) {
    final id = payment.paymentTypeId;
    if (id == null || id.isEmpty) return true;
    return _paymentTypes.where((type) => type.id == id).firstOrNull?.nameEn.trim().toLowerCase() == 'cash';
  }

  /// Gives back [qty] of the order line [lineKey] of the cashier's own sale on their open shift,
  /// with the server's rules (refund_payment_line): the dish's share of what was paid, the last
  /// refund takes what is left, the shift's sales drop and a cash refund leaves the drawer.
  String? _localRefundLine(String paymentId, String lineKey, int qty, String reason) {
    final trimmed = reason.trim();
    if (trimmed.isEmpty) return 'reason required';
    if (qty < 1) return 'too many';
    final index = _payments.indexWhere((p) => p.id == paymentId && p.cashierId == localCashierId);
    if (index < 0) return 'not_found';
    final payment = _payments[index];
    if (payment.isVoided) return 'already voided';
    final shift = _shifts.where((s) => s.id == payment.shiftId && s.isOpen).firstOrNull;
    if (shift == null) return 'shift closed';
    final order = _orders.where((o) => o.id == payment.orderId).firstOrNull;
    final lines = order?.lines ?? const <OrderLine>[];
    final at = lines.indexed.where((entry) => orderLineKey(entry.$2, entry.$1) == lineKey).firstOrNull;
    if (at == null) return 'not_found';
    final line = at.$2;
    if (payment.refundedQty(lineKey) + qty > line.qty) return 'too many';
    final amount = refundAmount(payment, lines, line, qty);
    final changed = Payment.fromJson({
      ..._paymentToLocal(payment),
      'refunds': [
        for (final refund in payment.refunds) refund.toJson(),
        PaymentRefund(
          lineKey: lineKey,
          menuItemId: line.menuItemId.isEmpty ? null : line.menuItemId,
          name: line.name,
          qty: qty,
          amount: amount,
          reason: trimmed.length > 200 ? trimmed.substring(0, 200) : trimmed,
          at: DateTime.now().toUtc(),
        ).toJson(),
      ],
    })
      ..changes.addAll(payment.changes);
    final counted = _localBillCounts(payment);
    _payments = [for (final p in _payments) p.id == paymentId ? changed : p];
    final stillCounts = _localBillCounts(changed);
    _store.transaction(() {
      shift
        ..cashSales = max(0.0, _round2(shift.cashSales - amount))
        ..cashRefunds = _round2(shift.cashRefunds + (_localIsCash(payment) ? amount : 0))
        ..transactionCount = max(0, shift.transactionCount - (counted && !stillCounts ? 1 : 0));
      _store.putRecords('payments', [_paymentToLocal(changed)]);
      _store.putRecords('shifts', [shift.toJson()]);
    });
    return null;
  }

  // ------------------------------------------------------------------ tables (open tabs)

  /// The table's unpaid order, newest first, like the server picks it.
  CafeOrder? _localOpenOrder(String tableId) {
    final open = _orders.where((o) => o.tableId == tableId && o.status != OrderStatus.paid).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return open.firstOrNull;
  }

  void _saveLocalCarts() {
    _store.writeDoc('carts', [
      for (final cart in _carts.values)
        if (cart.lines.isNotEmpty) cart.toJson(),
    ]);
  }

  void _saveLocalTables() =>
      _store.writeDoc('tables', [for (final t in _tables) {...t.toJson(), 'archived': t.archived}]);

  /// The cashier sends the table's cart: its dishes join the open tab as a new round (or open
  /// one, with the shared daily order number). Cashier-entered dishes need no kitchen step, so
  /// the tab is ready to settle at once.
  String? _localSendTableCart(String tableId) {
    final table = _tables.where((t) => t.id == tableId && !t.archived).firstOrNull;
    if (table == null) return 'not_found';
    final lines = [
      for (final line in _carts[tableId]?.lines ?? const <OrderLine>[])
        if (line.menuItemId.isNotEmpty && line.qty > 0) line,
    ];
    if (lines.isEmpty) return ErrorCodes.cartEmpty;
    final unavailable = [
      for (final line in lines)
        if (!_menuItems.any((m) => m.id == line.menuItemId && m.available && !m.soldOut)) line.name,
    ];
    if (unavailable.isNotEmpty) return '${AppDatabase.unavailableItemsError}${unavailable.join(', ')}';
    final now = DateTime.now().toUtc();
    _store.transaction(() {
      var order = _localOpenOrder(tableId);
      if (order == null) {
        order = CafeOrder(
          id: Secrets.id(),
          tableId: tableId,
          tableNumber: table.number,
          status: OrderStatus.served,
          createdAt: now,
          lines: [],
          cashierId: localCashierId,
          yearMonth: _tripoliKey(now, withDay: false),
          shiftOrderNumber: _nextLocalNumber('day:${_tripoliKey(now, withDay: true)}'),
        );
        _orders = [..._orders, order];
      }
      final round = order.lines.isEmpty ? 1 : order.latestRound + 1;
      order
        ..status = OrderStatus.served
        ..lines.addAll([
          for (final line in lines)
            OrderLine(
              id: Secrets.id(),
              menuItemId: line.menuItemId,
              name: line.name,
              qty: line.qty,
              unitPrice: line.unitPrice,
              listUnitPrice: line.listUnitPrice,
              round: round,
              choices: line.choices,
            ),
        ]);
      table.status = TableStatus.dining;
      _carts = {..._carts}..remove(tableId);
      _store.putRecords('orders', [order.toJson()]);
      _saveLocalTables();
      _saveLocalCarts();
      _localTakeStock(lines);
      _localTakeMaterials(lines);
    });
    return null;
  }

  /// Settles the table's tab like the server's settle_cash: dishes plus the cafe's service rate
  /// (when applied), rounded to 2 places; numbered with the monthly receipt counter and the tab's
  /// daily number; the table is freed and the shift's totals grow.
  String? _localSettleCash(String tableId, double cashReceived, {required bool applyService, String? paymentTypeId}) {
    final cashierId = localCashierId;
    final shift = _localOpenShift;
    if (cashierId == null || shift == null) return 'sign in as a cashier first';
    final order = _localOpenOrder(tableId);
    if (order == null) return 'no open bill';
    if (order.status != OrderStatus.served) return 'order is not served';
    final due = _localDue(order.lines, applyService);
    if (cashReceived < due) return 'insufficient cash';
    _store.transaction(() {
      final group = _payments.any((p) => p.splitGroup == order.id) ? order.id : null;
      _localPayOrder(order, tableId, due, cashReceived, paymentTypeId, freeTable: true, splitGroup: group);
    });
    return null;
  }

  double _localDue(List<OrderLine> lines, bool applyService) {
    final rate = (_cafe['serviceChargeRate'] as num?)?.toDouble() ?? 0;
    final subtotal = lines.fold<double>(0, (sum, line) => sum + line.total);
    return _round2(applyService ? subtotal * (1 + rate) : subtotal);
  }

  /// Splits the picked dishes ([picks]: line key to quantity) off the table's served tab into
  /// their own paid order with the tab's number, as settle_part does; the rest stays open.
  String? _localSettlePart(String tableId, Map<String, int> picks, double cashReceived,
      {required bool applyService, String? paymentTypeId}) {
    final cashierId = localCashierId;
    final shift = _localOpenShift;
    if (cashierId == null || shift == null) return 'sign in as a cashier first';
    final order = _localOpenOrder(tableId);
    if (order == null) return 'no open bill';
    if (order.status != OrderStatus.served) return 'order is not served';
    final keys = [for (final (index, line) in order.lines.indexed) orderLineKey(line, index)];
    if (picks.isEmpty || picks.entries.any((pick) => pick.value < 1 || !keys.contains(pick.key))) return 'pick dishes';
    final picked = <OrderLine>[];
    final kept = <OrderLine>[];
    for (final (index, line) in order.lines.indexed) {
      final qty = picks[keys[index]] ?? 0;
      if (qty > line.qty) return 'pick dishes';
      if (qty > 0) picked.add(line.withQty(qty));
      if (line.qty - qty > 0) kept.add(line.withQty(line.qty - qty));
    }
    if (kept.isEmpty) return 'whole bill';
    final due = _localDue(picked, applyService);
    if (cashReceived < due) return 'insufficient cash';
    _store.transaction(() {
      final day = order.shiftOrderNumber ?? _nextLocalNumber('day:${_tripoliKey(DateTime.now().toUtc(), withDay: true)}');
      order
        ..shiftOrderNumber = day
        ..lines.clear()
        ..lines.addAll(kept);
      final part = CafeOrder.fromJson({
        ...order.toJson(),
        'id': Secrets.id(),
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'lines': [for (final line in picked) line.toJson()],
      });
      _orders = [..._orders, part];
      _store.putRecords('orders', [order.toJson()]);
      _localPayOrder(part, tableId, due, cashReceived, paymentTypeId, freeTable: false, splitGroup: order.id);
    });
    return null;
  }

  /// Records the payment of [order] (its numbers, the shift totals) and marks it paid; frees the
  /// table when [freeTable]. Runs inside a transaction.
  void _localPayOrder(CafeOrder order, String tableId, double due, double cashReceived, String? paymentTypeId,
      {required bool freeTable, String? splitGroup}) {
    final cashierId = localCashierId!;
    final shift = _localOpenShift!;
    final wanted = paymentTypeId ?? order.paymentTypeId;
    final type = _paymentTypes.where((t) => t.id == wanted).firstOrNull;
    final table = _tables.where((t) => t.id == tableId).firstOrNull;
    final cashier = _cashiers.where((c) => c.id == cashierId).firstOrNull;
    final paidAt = DateTime.now().toUtc();
    final yymm = _tripoliKey(paidAt, withDay: false);
    final day = order.shiftOrderNumber ?? _nextLocalNumber('day:${_tripoliKey(paidAt, withDay: true)}');
    final month = _nextLocalNumber('month:$yymm');
    final payment = Payment(
      id: Secrets.id(),
      orderId: order.id,
      tableId: tableId,
      tableNumber: table?.number ?? order.tableNumber,
      cashierName: cashier?.name ?? '',
      paymentTypeNameEn: type?.nameEn,
      paymentTypeNameAr: type?.nameAr,
      totalDue: due,
      cashReceived: cashReceived,
      changeDue: _round2(cashReceived - due),
      cashierId: cashierId,
      shiftId: shift.id,
      paidAt: paidAt,
      paymentTypeId: type?.id,
      yearMonth: yymm,
      shiftOrderNumber: day,
      monthlyOrderNumber: month,
      shiftDisplayNumber: formatSaleNumber(order.yearMonth ?? yymm, day),
      monthlyDisplayNumber: formatSaleNumber(yymm, month),
      splitGroup: splitGroup,
    );
    order
      ..status = OrderStatus.paid
      ..paymentTypeId = type?.id
      ..shiftOrderNumber = day
      ..cashierId ??= cashierId;
    if (freeTable) {
      table
        ?..status = TableStatus.free
        ..guests = 0;
    }
    // A split bill counts once, when its last part is paid with the table.
    shift
      ..cashSales += due
      ..transactionCount += freeTable ? 1 : 0;
    _store.putRecords('orders', [order.toJson()]);
    _store.putRecords('payments', [_paymentToLocal(payment)]);
    _store.putRecords('shifts', [shift.toJson()]);
    _saveLocalTables();
    _payments = [payment, ..._payments];
  }

  /// Takes one sent dish off an unpaid tab (a cashier's correction). A tab left with no dishes
  /// is removed and its table freed.
  String? _localRemoveOrderLine(String lineId) {
    final order = _orders
        .where((o) => o.status != OrderStatus.paid && o.lines.any((line) => line.id == lineId))
        .firstOrNull;
    if (order == null) return ErrorCodes.lineNotFound;
    order.lines.removeWhere((line) => line.id == lineId);
    _store.transaction(() {
      if (order.lines.isEmpty) {
        _orders = _orders.where((o) => o.id != order.id).toList();
        _store.deleteRecord('orders', order.id);
        final table = _tables.where((t) => t.id == order.tableId).firstOrNull;
        if (table != null && _localOpenOrder(table.id) == null) table.status = TableStatus.free;
        _saveLocalTables();
      } else {
        _store.putRecords('orders', [order.toJson()]);
      }
    });
    return null;
  }

  /// Like the server's waiter_clear_table: refuses while the table has an unpaid order.
  String? _localWaiterClearTable(String tableId) {
    if (_orders.any((o) => o.tableId == tableId && o.status != OrderStatus.paid)) {
      return ErrorCodes.waitingForPayment;
    }
    return _localClearTable(tableId);
  }

  /// Frees a table whatever its state, like the server's cashier_clear_table: unpaid tabs are
  /// cancelled (paid history stays), the cart is emptied and the table's open calls are closed.
  String? _localClearTable(String tableId) {
    final table = _tables.where((t) => t.id == tableId && !t.archived).firstOrNull;
    if (table == null) return 'table not found';
    final unpaid = _orders.where((o) => o.tableId == tableId && o.status != OrderStatus.paid).toList();
    _store.transaction(() {
      _orders = _orders.where((o) => !unpaid.contains(o)).toList();
      for (final order in unpaid) {
        _store.deleteRecord('orders', order.id);
      }
      _carts = {..._carts}..remove(tableId);
      for (final call in _calls.where((c) => c.tableId == tableId)) {
        call.resolved = true;
      }
      table
        ..status = TableStatus.free
        ..guests = 0;
      _saveLocalTables();
      _saveLocalCarts();
    });
    return null;
  }

  /// Moves a table's unpaid tab and cart to [toId], or merges them into its tab, with the
  /// server's rules (cashier_move_table): merged rounds are capped at the other tab's last round
  /// so the kitchen does not print them again, guests add up and the first table is freed.
  String? _localMoveTable(String fromId, String toId) {
    if (fromId == toId) return 'pick another table';
    final src = _tables.where((t) => t.id == fromId && !t.archived).firstOrNull;
    final dst = _tables.where((t) => t.id == toId && !t.archived).firstOrNull;
    if (src == null || dst == null) return 'table not found';
    final srcOrder = _localOpenOrder(fromId);
    final cart = _carts[fromId]?.lines ?? const <OrderLine>[];
    if (srcOrder == null && cart.isEmpty) return 'nothing to move';
    final dstOrder = _localOpenOrder(toId);
    _store.transaction(() {
      if (srcOrder != null && dstOrder == null) {
        final moved = CafeOrder.fromJson({...srcOrder.toJson(), 'tableId': toId, 'tableNumber': dst.number});
        _orders = [for (final o in _orders) o.id == srcOrder.id ? moved : o];
        _store.putRecords('orders', [moved.toJson()]);
      } else if (srcOrder != null && dstOrder != null) {
        final last = dstOrder.latestRound;
        final joined = CafeOrder.fromJson({
          ...dstOrder.toJson(),
          'lines': [
            for (final line in dstOrder.lines) line.toJson(),
            for (final line in srcOrder.lines) {...line.toJson(), 'round': min(line.round, last)},
          ],
        });
        _orders = [
          for (final o in _orders)
            if (o.id != srcOrder.id) o.id == dstOrder.id ? joined : o,
        ];
        _store.deleteRecord('orders', srcOrder.id);
        _store.putRecords('orders', [joined.toJson()]);
      }
      if (cart.isNotEmpty) {
        _carts = {
          ..._carts,
          toId: CartState(tableId: toId, lines: [...?_carts[toId]?.lines, ...cart]),
        }..remove(fromId);
      }
      dst
        ..status = dst.status == TableStatus.free ? src.status : dst.status
        ..guests = dst.guests + src.guests;
      src
        ..status = TableStatus.free
        ..guests = 0;
      _saveLocalTables();
      _saveLocalCarts();
    });
    return null;
  }

  /// The payment method picked for a table's tab before it is settled.
  String? _localSetTablePaymentType(String qrSlug, String typeId) {
    final table = _tables.where((t) => t.qrSlug == qrSlug).firstOrNull;
    final order = table == null ? null : _localOpenOrder(table.id);
    if (order == null) return 'no open bill';
    order.paymentTypeId = typeId;
    _store.putRecords('orders', [order.toJson()]);
    return null;
  }

  // ------------------------------------------------------------------ expenses

  String? _localAddExpense({
    required String shiftId,
    required String cashierId,
    required String categoryId,
    required bool paidToCafe,
    required String? paidToCashierId,
    required double amount,
    required String description,
    String? editedFrom,
    String? staffId,
    String staffName = '',
  }) {
    final shift = _shifts.where((s) => s.id == shiftId && s.isOpen && s.cashierId == cashierId).firstOrNull;
    if (shift == null) return 'not_found';
    if (amount <= 0 || description.trim().isEmpty) return 'invalid';
    final category = _expenseCategories.where((c) => c.id == categoryId).firstOrNull;
    final cashier = _cashiers.where((c) => c.id == cashierId).firstOrNull;
    _store.transaction(() {
      final number = _nextLocalNumber('expense');
      final expense = ShiftExpense(
        id: Secrets.id(),
        shiftId: shiftId,
        cashierId: cashierId,
        cashierName: cashier?.name ?? '',
        paidToCafe: paidToCafe,
        paidToCashierId: paidToCafe ? null : paidToCashierId,
        paidToCashierName: paidToCafe ? '' : (cashier?.name ?? ''),
        staffId: paidToCafe ? staffId : null,
        staffName: paidToCafe ? staffName : '',
        amount: amount,
        description: description.trim(),
        createdAt: DateTime.now().toUtc(),
        editedFrom: editedFrom,
        displayNumber: 'E-${number.toString().padLeft(3, '0')}',
        categoryId: categoryId,
        categoryNameEn: category?.nameEn,
        categoryNameAr: category?.nameAr,
      );
      _store.putRecords('expenses', [_expenseToLocal(expense)]);
      _expenses = [expense, ..._expenses];
    });
    return null;
  }

  /// Like the server: the old expense is voided and a corrected copy (new number) replaces it.
  String? _localEditExpense({
    required String id,
    required String categoryId,
    required double amount,
    required String description,
  }) {
    final original = _expenses.where((e) => e.id == id && !e.voided && e.cashierId == localCashierId).firstOrNull;
    if (original == null) return 'not_found';
    if (!_shifts.any((s) => s.id == original.shiftId && s.isOpen)) return 'not_found';
    if (amount <= 0 || description.trim().isEmpty) return 'invalid';
    final withdrawal = _expenseCategories.where((c) => c.id == categoryId).firstOrNull?.nameEn == 'Cash Withdrawal';
    final voided = _copyExpense(original, voided: true);
    String? failure;
    _store.transaction(() {
      _store.putRecords('expenses', [_expenseToLocal(voided)]);
      failure = _localAddExpense(
        shiftId: original.shiftId,
        cashierId: original.cashierId,
        categoryId: categoryId,
        paidToCafe: !withdrawal,
        paidToCashierId: withdrawal ? original.cashierId : null,
        amount: amount,
        description: description,
        editedFrom: original.id,
        staffId: original.staffId,
        staffName: original.staffName,
      );
    });
    _expenses = [for (final e in _expenses) e.id == id ? voided : e];
    return failure;
  }

  ShiftExpense _copyExpense(ShiftExpense e, {required bool voided}) => ShiftExpense(
    id: e.id,
    shiftId: e.shiftId,
    cashierId: e.cashierId,
    cashierName: e.cashierName,
    paidToCafe: e.paidToCafe,
    paidToCashierId: e.paidToCashierId,
    paidToCashierName: e.paidToCashierName,
    staffId: e.staffId,
    staffName: e.staffName,
    amount: e.amount,
    description: e.description,
    createdAt: e.createdAt,
    kind: e.kind,
    voided: voided,
    editedFrom: e.editedFrom,
    displayNumber: e.displayNumber,
    categoryId: e.categoryId,
    categoryNameEn: e.categoryNameEn,
    categoryNameAr: e.categoryNameAr,
  );

  // ------------------------------------------------------------------ images

  /// Keeps a picked picture inside the local database, shrunk like the online upload.
  String _localImage(String value) {
    if (!value.startsWith('data:')) return value;
    final comma = value.indexOf(',');
    if (comma < 0) return value;
    final shrunk = shrinkImage(base64Decode(value.substring(comma + 1)));
    if (shrunk == null) return value;
    return 'data:${shrunk.contentType};base64,${base64Encode(shrunk.bytes)}';
  }
}

const _localCafeId = 'local';

/// Half-up to 2 decimals like Postgres round(x, 2); the nudge stops 2.475 (stored as 2.4749...) going down.
double _round2(double value) => (value * 100 + 1e-6).round() / 100;
const _maxPinTries = 5;
const _pinLock = Duration(minutes: 15);
const _hashRounds = 20000;

/// A remembered admin sign-in lasts this long, so a till left on overnight asks again.
const _adminRemember = Duration(hours: 12);

/// Lock after wrong admin passwords: 5 tries lock 1 minute, 10 lock 5, every 5 after lock 15.
Duration? _adminLockFor(int failed) {
  if (failed < 5 || failed % 5 != 0) return null;
  if (failed == 5) return const Duration(minutes: 1);
  if (failed == 10) return const Duration(minutes: 5);
  return const Duration(minutes: 15);
}

/// Compares two hashes in time that does not depend on where they first differ.
bool _sameHash(String a, String b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

/// Salted, repeated SHA-256 for local PINs and the admin password (no server to check them).
String _localHash(String secret, String salt) {
  var digest = sha256.convert(utf8.encode('$salt:$secret')).bytes;
  for (var i = 1; i < _hashRounds; i++) {
    digest = sha256.convert([...digest, ...utf8.encode(salt)]).bytes;
  }
  return base64Encode(digest);
}

Map<String, dynamic> _paymentTypeToLocal(PaymentType p) =>
    {'id': p.id, 'nameEn': p.nameEn, 'nameAr': p.nameAr, 'enabled': p.enabled, 'sortOrder': p.sortOrder, 'archived': p.archived};

PaymentType _paymentTypeFromLocal(Map<String, dynamic> r) => PaymentType(
  id: r['id'] as String,
  nameEn: r['nameEn'] as String? ?? '',
  nameAr: r['nameAr'] as String? ?? '',
  enabled: r['enabled'] as bool? ?? true,
  sortOrder: r['sortOrder'] as int? ?? 0,
  archived: r['archived'] as bool? ?? false,
);

Map<String, dynamic> _expenseCategoryToLocal(ExpenseCategory e) =>
    {'id': e.id, 'nameEn': e.nameEn, 'nameAr': e.nameAr, 'enabled': e.enabled, 'sortOrder': e.sortOrder};

ExpenseCategory _expenseCategoryFromLocal(Map<String, dynamic> r) => ExpenseCategory(
  id: r['id'] as String,
  nameEn: r['nameEn'] as String? ?? '',
  nameAr: r['nameAr'] as String? ?? '',
  enabled: r['enabled'] as bool? ?? true,
  sortOrder: r['sortOrder'] as int? ?? 0,
);

Map<String, dynamic> _paymentToLocal(Payment p) => {
  ...p.toJson(),
  'changes': [
    for (final c in p.changes)
      {
        'id': c.id,
        'oldTypeId': c.oldTypeId,
        'newTypeId': c.newTypeId,
        'actorName': c.actorName,
        'actorRole': c.actorRole,
        'createdAt': c.createdAt.toIso8601String(),
      },
  ],
};

Payment _paymentFromLocal(Map<String, dynamic> row) {
  final base = Payment.fromJson(row);
  base.changes.addAll([
    for (final c in (row['changes'] as List? ?? const []))
      PaymentMethodChange(
        id: (c as Map)['id'] as String,
        paymentId: base.id,
        oldTypeId: c['oldTypeId'] as String?,
        newTypeId: c['newTypeId'] as String?,
        actorName: c['actorName'] as String? ?? '',
        actorRole: c['actorRole'] as String? ?? 'admin',
        createdAt: DateTime.parse(c['createdAt'] as String),
      ),
  ]);
  return base;
}

Map<String, dynamic> _expenseToLocal(ShiftExpense e) => {
  'id': e.id,
  'shiftId': e.shiftId,
  'cashierId': e.cashierId,
  'cashierName': e.cashierName,
  'paidToCafe': e.paidToCafe,
  'paidToCashierId': e.paidToCashierId,
  'paidToCashierName': e.paidToCashierName,
  'staffId': e.staffId,
  'staffName': e.staffName,
  'amount': e.amount,
  'description': e.description,
  'createdAt': e.createdAt.toIso8601String(),
  'kind': e.kind,
  'voided': e.voided,
  'editedFrom': e.editedFrom,
  'displayNumber': e.displayNumber,
  'categoryId': e.categoryId,
  'categoryNameEn': e.categoryNameEn,
  'categoryNameAr': e.categoryNameAr,
};

ShiftExpense _expenseFromLocal(Map<String, dynamic> j) => ShiftExpense(
  id: j['id'] as String,
  shiftId: j['shiftId'] as String,
  cashierId: j['cashierId'] as String,
  cashierName: j['cashierName'] as String? ?? '',
  paidToCafe: j['paidToCafe'] as bool,
  paidToCashierId: j['paidToCashierId'] as String?,
  paidToCashierName: j['paidToCashierName'] as String? ?? '',
  staffId: j['staffId'] as String?,
  staffName: j['staffName'] as String? ?? '',
  amount: (j['amount'] as num).toDouble(),
  description: j['description'] as String,
  createdAt: DateTime.parse(j['createdAt'] as String),
  kind: j['kind'] as String? ?? 'cash_out',
  voided: j['voided'] as bool? ?? false,
  editedFrom: j['editedFrom'] as String?,
  displayNumber: j['displayNumber'] as String?,
  categoryId: j['categoryId'] as String?,
  categoryNameEn: j['categoryNameEn'] as String?,
  categoryNameAr: j['categoryNameAr'] as String?,
);
