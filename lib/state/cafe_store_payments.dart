part of 'cafe_store.dart';

extension CafeStorePayments on CafeStore {
  CashShift? get openShift {
    final open = shifts.where((shift) => shift.isOpen).toList();
    return open.isEmpty ? null : open.first;
  }

  Payment? paymentForOrder(String? orderId) {
    if (orderId == null) return null;
    final matches = payments.where((payment) => payment.orderId == orderId).toList()
      ..sort((a, b) => b.paidAt.compareTo(a.paidAt));
    return matches.isEmpty ? null : matches.first;
  }

  String receiptNumber(Payment payment) {
    if (payment.monthlyOrderNumber == null) {
      return payment.monthlyDisplayNumber ?? '—';
    }
    return formatReceiptNumber(payment.yearMonth, payment.monthlyOrderNumber);
  }

  String orderNumber(int? sequence) => formatOrderNumber(sequence);

  String shiftTicket(CafeOrder order) =>
      formatOrderNumber(order.shiftOrderNumber);

  String typeName(String? id) {
    if (id == null || id.isEmpty) return locale == 'ar' ? 'نقداً' : 'Cash';
    final match = paymentTypes.where((type) => type.id == id);
    return match.isEmpty
        ? (locale == 'ar' ? 'نقداً' : 'Cash')
        : match.first.label(locale);
  }

  /// A sale paid in cash: no payment type (the default), or a type named Cash. Presto pays for
  /// its own sales, so they never are.
  bool isCashSale(Payment payment) {
    if (payment.isPresto) return false;
    final id = payment.paymentTypeId;
    if (id == null || id.isEmpty) return true;
    final type = paymentTypes.where((item) => item.id == id).firstOrNull;
    return (type?.nameEn ?? payment.paymentTypeNameEn ?? '').trim().toLowerCase() == 'cash';
  }

  /// Method name of a sale, read from the copy saved with the receipt first.
  String paymentLabel(Payment payment) {
    final saved = locale == 'ar' ? payment.paymentTypeNameAr : payment.paymentTypeNameEn;
    if (saved != null && saved.isNotEmpty) return saved;
    return typeName(payment.paymentTypeId);
  }

  /// Types a cashier can pick. Without the payment-types feature only cash (or the first type) is offered.
  List<PaymentType> get enabledPaymentTypes {
    final presto = prestoPaymentTypeId;
    final usable = paymentTypes.where((type) => type.enabled && !type.archived && type.id != presto).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    if (usable.isEmpty || allows(AppFeature.paymentTypes)) return usable;
    final cash = usable.where((type) => type.nameEn.toLowerCase() == 'cash');
    return [cash.isEmpty ? usable.first : cash.first];
  }

  Future<String?> _refreshAfter(Future<String?> action) async {
    final error = await action;
    _hydrateOperational();
    notifyListeners();
    return error;
  }

  Future<String?> setTablePaymentType(String tableId, String typeId) =>
      _refreshAfter(db.setTablePaymentType(tableById(tableId).qrSlug, typeId));

  Future<String?> changePaymentType(String paymentId, String typeId) =>
      _refreshAfter(db.changePaymentType(paymentId, typeId));

  Future<String?> addPaymentType(String nameEn, String nameAr) =>
      _refreshAfter(db.addPaymentType(nameEn, nameAr));

  Future<String?> savePaymentType(PaymentType type) =>
      _refreshAfter(db.savePaymentType(type));

  Future<String?> deletePaymentType(String id) async {
    final match = paymentTypes.where((type) => type.id == id);
    if (match.isEmpty) return null;
    final used =
        payments.any((payment) => payment.paymentTypeId == id) ||
        orders.any((order) => order.paymentTypeId == id) ||
        await db.paymentTypeUsedOnServer(id);
    if (used) {
      final type = match.first;
      type
        ..archived = true
        ..enabled = false;
      return savePaymentType(type);
    }
    return _refreshAfter(db.deletePaymentType(id));
  }

  bool get salesHasMore => db.salesHasMore;

  Future<void> loadMoreSales() async {
    await db.loadMoreSales();
    _hydrateOperational();
    notifyListeners();
  }

  Future<void> alignSalesWindow({DateTime? from, DateTime? to}) async {
    await db.alignSalesWindow(from: from, to: to);
    _hydrateOperational();
    notifyListeners();
  }

  Future<String?> settleCash({
    required String tableId,
    required double cashReceived,
    bool applyService = true,
    String? paymentTypeId,
  }) async {
    if (queuesTableOrders || hasQueuedTableOrders(tableId)) return l10n.errNetwork;
    final cashier = currentCashier;
    final shift = currentShift ?? openShift;
    if (cashier == null || shift == null) return l10n.errCashierSignInFirst;
    final order = openOrderFor(tableId);
    if (order == null) return l10n.errNoOpenBill;
    if (order.status != OrderStatus.served) return l10n.cashierWaitingServed;
    final due = tabTotal(tableId, applyService: applyService);
    if (cashReceived < due) return l10n.insufficientCash;
    final failure = await db.settleCash(
      tableId,
      cashReceived,
      applyService: applyService,
      paymentTypeId: paymentTypeId ?? openOrderFor(tableId)?.paymentTypeId,
    );
    if (failure != null) {
      if (_sessionExpired(failure)) return failure;
      if (failure == 'insufficient cash') return l10n.insufficientCash;
      if (failure == 'order is not served') return l10n.cashierWaitingServed;
      return failure;
    }
    await syncFromDisk();
    notifyListeners();
    return null;
  }

  /// Pays the picked dishes ([picks]: line key to quantity) of the table's tab on their own; the
  /// rest stays open. Picking every dish settles the whole bill. Returns the error, or the new
  /// payment.
  Future<({String? error, Payment? payment})> settlePart({
    required String tableId,
    required Map<String, int> picks,
    bool applyService = true,
    String? paymentTypeId,
  }) async {
    if (queuesTableOrders || hasQueuedTableOrders(tableId)) {
      return (error: l10n.errNetwork, payment: null);
    }
    final cashier = currentCashier;
    final shift = currentShift ?? openShift;
    if (cashier == null || shift == null) return (error: l10n.errCashierSignInFirst, payment: null);
    final order = openOrderFor(tableId);
    if (order == null) return (error: l10n.errNoOpenBill, payment: null);
    if (order.status != OrderStatus.served) return (error: l10n.cashierWaitingServed, payment: null);
    final picked = splitLines(order.lines, picks);
    if (picked.isEmpty) return (error: l10n.splitPickDishes, payment: null);
    final known = {for (final payment in payments) payment.id};
    final type = paymentTypeId ?? order.paymentTypeId;
    final whole = picked.fold<int>(0, (sum, line) => sum + line.qty) >= order.itemCount;
    final due = chargeTotal(picked.fold<double>(0, (sum, line) => sum + line.total), applyService: applyService);
    final failure = whole
        ? await db.settleCash(tableId, due, applyService: applyService, paymentTypeId: type)
        : await db.settlePart(tableId, picks, due, applyService: applyService, paymentTypeId: type);
    if (failure != null) {
      if (_sessionExpired(failure)) return (error: failure, payment: null);
      return (
        error: switch (failure) {
          'insufficient cash' => l10n.insufficientCash,
          'order is not served' => l10n.cashierWaitingServed,
          'pick dishes' || 'whole bill' => l10n.splitPickDishes,
          _ => failure,
        },
        payment: null,
      );
    }
    await syncFromDisk();
    notifyListeners();
    return (error: null, payment: payments.where((payment) => !known.contains(payment.id)).firstOrNull);
  }

  double expectedDrawer(CashShift shift) {
    final cashIds = paymentTypes
        .where((type) => type.nameEn.toLowerCase() == 'cash')
        .map((type) => type.id)
        .toSet();
    final cashTaken = payments
        .where(
          (payment) =>
              payment.shiftId == shift.id &&
              !payment.isVoided &&
              !payment.isPresto &&
              (payment.paymentTypeId == null ||
                  cashIds.contains(payment.paymentTypeId)),
        )
        .fold<double>(0, (sum, payment) => sum + payment.totalDue);
    final cashPaidOut = expenses
        .where((expense) => expense.shiftId == shift.id && !expense.voided)
        .fold<double>(0, (sum, expense) => sum + expense.amount);
    return shift.drawerCash(cashTaken: cashTaken, cashPaidOut: cashPaidOut);
  }

  String expenseCategoryLabel(ShiftExpense expense) {
    final en = expense.categoryNameEn;
    final ar = expense.categoryNameAr;
    if ((en != null && en.isNotEmpty) || (ar != null && ar.isNotEmpty)) {
      return locale == 'ar' && (ar ?? '').isNotEmpty ? ar! : (en ?? ar ?? '');
    }
    final match = expenseCategories.where((item) => item.id == expense.categoryId);
    if (match.isNotEmpty) return match.first.label(locale);
    return expense.paidToCafe ? l10n.expenseTypeCafe : l10n.expenseTypeWithdrawal;
  }

  Future<String?> addExpenseCategory(String nameEn, String nameAr) =>
      _refreshAfter(db.addExpenseCategory(nameEn, nameAr));

  Future<String?> saveExpenseCategory(ExpenseCategory category) =>
      _refreshAfter(db.saveExpenseCategory(category));

  Future<String?> deleteExpenseCategory(String id) =>
      _refreshAfter(db.deleteExpenseCategory(id));

  /// Who a cash withdrawal can be paid to: the signed-in cashier, then staff who never sign in.
  List<Cashier> get payees => [
    ...?(currentCashier == null ? null : [currentCashier!]),
    ...cashiers.where((item) => item.active && !item.canSignIn),
  ];

  Future<String?> addShiftExpense({
    required String categoryId,
    required double amount,
    required String description,
    String? paidToId,
  }) async {
    var shift = currentShift ?? openShift;
    final cashier = currentCashier;
    final category = expenseCategories.where((item) => item.id == categoryId);
    if (shift == null && cashier != null && offlineEnabled) {
      try {
        shift = await _openLocalShift(cashier);
      } catch (error, stackTrace) {
        reportError('open local shift', error, stackTrace);
        return l10n.offlineSaveFailed('$error');
      }
    }
    if (shift == null || (cashier == null && !offlineSession)) return l10n.errNoOpenShift;
    if (category.isEmpty ||
        !category.first.enabled ||
        amount <= 0 ||
        description.trim().isEmpty) {
      return l10n.cashierExpenseInvalid;
    }
    final paidTo = paidToId == null ? null : payees.where((item) => item.id == paidToId).firstOrNull;
    if (offlineEnabled) {
      final localShift = shift;
      return _guarded(
        'save expense on device',
        () => _addExpenseLocal(
          shift: localShift,
          cashier: cashier,
          category: category.first,
          amount: amount,
          description: description.trim(),
          paidTo: paidTo,
        ),
      );
    }
    if (cashier == null) return l10n.errNoOpenShift;
    final withdrawal = category.first.nameEn == 'Cash Withdrawal';
    // The shift row already exists on the server (opened at sign-in), so the
    // stale local totals are not written back here.
    if (db.client == null) await db.writeShifts(shifts);
    final failure = await db.addShiftExpense(
      shiftId: shift.id,
      cashierId: cashier.id,
      categoryId: categoryId,
      paidToCafe: !withdrawal,
      paidToCashierId: withdrawal ? (paidTo?.id ?? cashier.id) : null,
      staffId: withdrawal ? null : paidTo?.id,
      staffName: withdrawal ? '' : (paidTo?.name ?? ''),
      amount: amount,
      description: description.trim(),
    );
    if (failure != null) return _expenseError(failure);
    _hydrateOperational();
    _syncStampCache = null;
    notifyListeners();
    return null;
  }

  /// Whether the signed-in cashier may void [payment]: their own sale on their open shift.
  bool canVoid(Payment payment) {
    final cashier = currentCashier;
    final open = currentShift ?? openShift;
    return cashier != null &&
        open != null &&
        open.isOpen &&
        open.id == payment.shiftId &&
        payment.cashierId == cashier.id &&
        !payment.isVoided;
  }

  /// Voids a paid sale (whole order) taken by the signed-in cashier on their open shift.
  Future<String?> voidPayment(Payment payment, String reason) async {
    if (payment.isVoided) return l10n.voidAlreadyDone;
    if (!canVoid(payment)) return l10n.voidNotAllowed;
    if (reason.trim().isEmpty) return l10n.voidReasonRequired;
    if (_localItems.any((item) => item.kind == 'takeout' && item.id == payment.id)) {
      return l10n.voidWaitForSync;
    }
    final failure = await db.voidPayment(payment.id, reason.trim());
    if (failure != null) {
      if (_sessionExpired(failure)) return failure;
      return switch (failure) {
        'reason required' => l10n.voidReasonRequired,
        'already voided' => l10n.voidAlreadyDone,
        'not_found' || 'shift closed' => l10n.voidNotAllowed,
        _ => failure,
      };
    }
    await syncFromDisk();
    notifyListeners();
    return null;
  }

  /// Every part of [payment]'s split bill, oldest first; just [payment] when it was not split.
  List<Payment> splitParts(Payment payment) {
    final group = payment.splitGroup;
    if (group == null) return [payment];
    return payments.where((p) => p.splitGroup == group).toList()..sort((a, b) => a.paidAt.compareTo(b.paidAt));
  }

  /// The other parts of [payment]'s split bill that still count (not voided).
  List<Payment> liveSplitSiblings(Payment payment) =>
      [for (final part in splitParts(payment)) if (part.id != payment.id && !part.isVoided) part];

  /// Voids every live part of [payment]'s split bill. Null on success, else a message.
  Future<String?> voidSplitBill(Payment payment, String reason) async {
    final parts = [for (final part in splitParts(payment)) if (!part.isVoided) part];
    if (parts.isEmpty) return l10n.voidAlreadyDone;
    if (parts.any((part) => !canVoid(part))) return l10n.voidNotAllowed;
    if (reason.trim().isEmpty) return l10n.voidReasonRequired;
    final failure = await db.voidPaymentGroup(payment.id, reason.trim());
    if (failure != null) {
      if (_sessionExpired(failure)) return failure;
      return switch (failure) {
        'reason required' => l10n.voidReasonRequired,
        'already voided' => l10n.voidAlreadyDone,
        'not_found' || 'shift closed' => l10n.voidNotAllowed,
        _ => failure,
      };
    }
    await syncFromDisk();
    notifyListeners();
    return null;
  }

  /// Whether [payment] can be rung again under its order number: voided today, by this cashier,
  /// with its dishes loaded, and not re-rung already.
  bool canReissue(Payment payment) {
    if (!payment.isVoided || payment.isPresto || payment.shiftOrderNumber == null || currentCashier == null) return false;
    if (formatTripoliDate(payment.paidAt) != formatTripoliDate(DateTime.now())) return false;
    if (payments.any((p) => p.reissueOf == payment.id)) return false;
    return saleLines(payment).isNotEmpty;
  }

  /// Puts [payment]'s dishes on the takeout ticket; paying it keeps [payment]'s order number.
  void startReissue(Payment payment) {
    takeoutTicket
      ..clear()
      ..addAll([for (final line in saleLines(payment)) line.withQty(line.qty)]);
    takeoutReissue = payment;
    notifyListeners();
  }

  void cancelReissue() {
    if (takeoutReissue == null) return;
    takeoutReissue = null;
    notifyListeners();
  }

  /// The dishes of [payment]'s order, for refunding; empty when the order is not loaded.
  List<OrderLine> saleLines(Payment payment) =>
      orders.where((order) => order.id == payment.orderId).firstOrNull?.lines ?? const [];

  /// A sale the signed-in cashier can still refund a dish of: the same rule as voiding, and
  /// something left to give back.
  bool canRefund(Payment payment) => canVoid(payment) && payment.netTotal > 0 && saleLines(payment).isNotEmpty;

  /// Gives back [qty] of the sale's line [lineKey] (see [orderLineKey]). Null on success, else
  /// a message for the cashier.
  Future<String?> refundLine(Payment payment, String lineKey, int qty, String reason) async {
    if (!canRefund(payment)) return l10n.refundNotAllowed;
    if (reason.trim().isEmpty) return l10n.voidReasonRequired;
    if (_localItems.any((item) => item.kind == 'takeout' && item.id == payment.id)) {
      return l10n.refundWaitForSync;
    }
    final failure = await db.refundLine(payment.id, lineKey, qty, reason.trim());
    if (failure != null) {
      if (_sessionExpired(failure)) return failure;
      return switch (failure) {
        'reason required' => l10n.voidReasonRequired,
        'too many' => l10n.refundTooMany,
        'already voided' => l10n.voidAlreadyDone,
        'not_found' || 'shift closed' => l10n.refundNotAllowed,
        _ => failure,
      };
    }
    await syncFromDisk();
    notifyListeners();
    return null;
  }

  Future<String?> editShiftExpense({
    required ShiftExpense expense,
    required String categoryId,
    required double amount,
    required String description,
  }) async {
    final shift = shifts.where((item) => item.id == expense.shiftId);
    final open = currentShift ?? openShift;
    final cashier = currentCashier;
    if (cashier == null ||
        open == null ||
        !open.isOpen ||
        open.id != expense.shiftId ||
        expense.cashierId != cashier.id ||
        expense.voided ||
        shift.isEmpty ||
        !shift.first.isOpen) {
      return l10n.cashierExpenseNotEditable;
    }
    final category = expenseCategories.where((item) => item.id == categoryId);
    if (category.isEmpty || !category.first.enabled || amount <= 0 || description.trim().isEmpty) {
      return l10n.cashierExpenseInvalid;
    }
    final failure = await db.editShiftExpense(
      id: expense.id,
      categoryId: categoryId,
      amount: amount,
      description: description.trim(),
    );
    if (failure != null) return _expenseError(failure);
    _hydrateOperational();
    _syncStampCache = null;
    notifyListeners();
    return null;
  }

  String _expenseError(String failure) {
    if (failure == 'not_found') return l10n.cashierExpenseNotEditable;
    if (failure == 'sign in as a cashier first') return l10n.errCashierSignInFirst;
    if (failure == 'invalid') return l10n.cashierExpenseInvalid;
    return failure;
  }

  /// Whether any order this device knows of still owes money (an order with no dishes owes none).
  bool get _hasUnpaidOrders =>
      orders.any((order) => order.status != OrderStatus.paid && order.lines.isNotEmpty);

  /// Closes the signed-in cashier's shift. The server sets only the counted
  /// cash and the closing time; it keeps its own sales totals.
  Future<String?> closeShift({required double actualCash}) async {
    // An offline session's shift belongs to whoever claims it later; it can't be closed yet.
    if (offlineSession) return l10n.offlineCloseShiftNeedsConnection;
    final shift = currentShift ?? openShift;
    if (shift == null) return l10n.errNoOpenShift;
    final cashier = currentCashier;
    // Online, the server refuses too; this also covers a close queued behind uploads. Fully
    // offline the close goes ahead, because dine-in bills can't be settled without a connection.
    if (!isOffline && _hasUnpaidOrders) return l10n.errUnpaidOrdersOpen;
    // Offline, or sales still waiting to upload: close on the device so the close uploads after them.
    if (offlineEnabled && cashier != null && (isOffline || offline!.pendingCount > 0)) {
      return _guarded('close shift on device', () => _closeShiftLocal(shift, cashier, actualCash));
    }
    if (db.client == null) {
      shift
        ..actualCash = actualCash
        ..closedAt = DateTime.now();
      await db.writeShifts(shifts);
    } else {
      final failure = await db.closeShift(actualCash);
      if (failure != null) {
        if (offlineEnabled && cashier != null && isNetworkError(failure)) {
          return _guarded('close shift on device', () => _closeShiftLocal(shift, cashier, actualCash));
        }
        if (_sessionExpired(failure)) return failure;
        if (failure == 'unpaid orders still open') return l10n.errUnpaidOrdersOpen;
        return failure == 'no open shift' ? l10n.errNoOpenShift : failure;
      }
      await db.refreshFromDisk(liveOnly: true);
      _hydrateOperational();
    }
    currentShift = null;
    notifyListeners();
    return null;
  }

  Future<String?> setOpeningCash(double value) async {
    final shift = currentShift ?? openShift;
    if (shift == null) return l10n.errNoOpenShift;
    if (db.client == null) {
      shift.openingCash = value;
      await db.writeShifts(shifts);
    } else {
      final failure = await db.setOpeningCash(value);
      if (failure != null) {
        if (_sessionExpired(failure)) return failure;
        return failure == 'no open shift' ? l10n.errNoOpenShift : failure;
      }
      shift.openingCash = value;
    }
    notifyListeners();
    return null;
  }
}
