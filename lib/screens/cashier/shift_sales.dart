part of '../cashier_screens.dart';

class CashierShiftsScreen extends StatefulWidget {
  const CashierShiftsScreen({super.key});

  @override
  State<CashierShiftsScreen> createState() => _CashierShiftsScreenState();
}

class _CashierShiftsScreenState extends State<CashierShiftsScreen> {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<CafeStore>();
    final shift = store.currentShift ?? store.openShift;
    // Only this shift's sales: from the cashier's sign-in until they end the shift.
    final shiftSales = shift == null
        ? const <Payment>[]
        : store.payments.where((payment) => payment.shiftId == shift.id && !payment.isVoided).toList();
    final sales = shiftSales.fold<double>(0, (sum, payment) => sum + payment.netTotal);
    // Refunded sales leave the count, and a split bill is one receipt.
    final txs = countBills(shiftSales);
    final drawer = shift == null ? 0.0 : store.expectedDrawer(shift);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 600;
              final cards = [
                _mini(
                  context.l10n.cashierTotalShiftGrossSales,
                  store.currency.format(sales),
                  color: CafeSurfaces.of(context).header,
                  expand: !stacked,
                ),
                _mini(
                  context.l10n.cashierSettledOrders,
                  '$txs',
                  detail: txs == 0
                      ? null
                      : context.l10n.cashierAvgTicket(
                          store.currency.format(sales / txs),
                        ),
                  expand: !stacked,
                ),
                _mini(
                  context.l10n.cashierCashInDrawer,
                  store.currency.format(drawer),
                  color: const Color(0xFF4F7A45),
                  expand: !stacked,
                ),
              ];
              if (stacked) {
                return Column(
                  children: [
                    for (final card in cards)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: card,
                      ),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(width: 14), cards[i]]],
              );
            },
          ),
          const SizedBox(height: 18),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final shiftId = shift?.id;
                // The cashier's list starts empty each day; older receipts and expenses stay in the
                // database and on the admin screens.
                final today = formatTripoliDate(DateTime.now());
                bool isToday(DateTime at) => formatTripoliDate(at) == today;
                final allLoadedAreToday = store.payments.every((payment) => isToday(payment.paidAt));
                final events = <Object>[
                  ...store.payments.where((payment) => isToday(payment.paidAt)),
                  ...store.expenses.where(
                    (item) => !item.voided && (shiftId == null || item.shiftId == shiftId) && isToday(item.createdAt),
                  ),
                ]..sort((a, b) {
                    DateTime at(Object item) => item is Payment ? item.paidAt : (item as ShiftExpense).createdAt;
                    return at(b).compareTo(at(a));
                  });
                // Below the full width the columns tighten and row buttons show icons only, so a
                // 1024px till sees every column without scrolling sideways.
                final compact = constraints.maxWidth < _fullLedgerWidth;
                final ledger = WideTable(
                  minWidth: compact ? 700 : _fullLedgerWidth,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                    child: events.isEmpty
                        ? EmptyHint(context.l10n.noTransactions)
                        : ListView(
                            children: [
                              _ledgerRow(
                                header: true,
                                compact: compact,
                                first: TableHead(context.l10n.cashierColOrderTable),
                                time: TableHead(context.l10n.cashierColTime),
                                method: TableHead(context.l10n.salesColMethod),
                                status: TableHead(context.l10n.cashierColStatus),
                                amount: TableHead(context.l10n.cashierColAmount, align: TextAlign.end),
                                actions: TableHead(context.l10n.cashierColActions, align: TextAlign.end),
                              ),
                              for (final event in events)
                                if (event is ShiftExpense)
                                  _expenseLedgerRow(context, store, event, compact: compact)
                                else
                                  _paymentLedgerRow(context, store, event as Payment, compact: compact),
                              if (store.salesHasMore && allLoadedAreToday)
                                Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: TextButton(
                                      onPressed: () => store.loadMoreSales(),
                                      child: Text(context.l10n.salesLoadMore),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
                );
                final bar = TawlaPanel(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (store.allows(AppFeature.expenses))
                      SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                          onPressed: shift == null ? null : () => _addExpense(context, store),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: Text(context.l10n.cashierAddExpense, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        ),
                      ),
                      SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: shift == null ? null : () => _closeRegister(context, store, shift),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.lock_outline, size: 18),
                          label: Text(context.l10n.cashierCloseRegister, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        ),
                      ),
                    ],
                  ),
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: ledger),
                    const SizedBox(height: 12),
                    bar,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _mini(
    String label,
    String value, {
    String? detail,
    Color? color,
    bool expand = true,
  }) {
    final card = FigureCard(label: label, value: value, caption: detail, valueColor: color ?? CafeColors.ink);
    return expand ? Expanded(child: card) : card;
  }

  /// One line of the shift ledger; the header uses the same column widths.
  Widget _ledgerRow({
    bool header = false,
    bool compact = false,
    Color? background,
    required Widget first,
    required Widget time,
    required Widget method,
    required Widget status,
    required Widget amount,
    required Widget actions,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: header ? 14 : 10),
      decoration: BoxDecoration(
        color: background,
        border: const Border(bottom: BorderSide(color: TawlaTokens.hairline)),
      ),
      child: Row(
        children: [
          Expanded(child: first),
          SizedBox(width: compact ? 64 : 90, child: time),
          SizedBox(width: compact ? 104 : 120, child: Align(alignment: AlignmentDirectional.centerStart, child: method)),
          SizedBox(width: compact ? 100 : 110, child: Align(alignment: AlignmentDirectional.centerStart, child: status)),
          SizedBox(width: compact ? 110 : 120, child: amount),
          // Arabic button labels run wider: the column has room for print, refund and void, and
          // shrinks them a little rather than overflow if a label is longer still.
          SizedBox(
            width: compact ? 150 : 240,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: actions),
            ),
          ),
        ],
      ),
    );
  }

  /// A row button with its label, or only its icon (the label as tooltip) in the tight ledger.
  Widget _rowAction({required bool compact, required IconData icon, required String label, required VoidCallback onPressed}) {
    if (compact) {
      return Tooltip(
        message: label,
        child: OutlinedButton(
          style: _rowActionStyle,
          onPressed: onPressed,
          child: Semantics(label: label, child: Icon(icon, size: 18)),
        ),
      );
    }
    return OutlinedButton.icon(
      style: _rowActionStyle,
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
    );
  }

  Widget _twoLines(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: TawlaTokens.muted, fontSize: 12)),
      ],
    );
  }

  Widget _paymentLedgerRow(BuildContext context, CafeStore store, Payment payment, {bool compact = false}) {
    final place = payment.isPresto
        ? context.l10n.navPresto
        : payment.isTakeout || store.paymentIsTakeout(payment) ? context.l10n.serviceTakeout : context.l10n.cashierTableNumber(payment.tableNumber);
    final parts = store.splitParts(payment);
    final split = parts.length > 1
        ? '  ·  ${context.l10n.splitPartLabel(parts.indexWhere((p) => p.id == payment.id) + 1, parts.length)}'
        : '';
    return _ledgerRow(
      compact: compact,
      first: _twoLines(
        context.l10n.salesReceiptLine(store.receiptNumber(payment)),
        '$place  ·  ${context.l10n.cashierOrderNumber(store.orderNumber(payment.shiftOrderNumber))}$split',
      ),
      time: Text(formatTripoliTime(payment.paidAt), style: const TextStyle(fontSize: 14)),
      method: StatusBadge(store.typeName(payment.paymentTypeId), tone: BadgeTone.navy),
      status: payment.isVoided
          ? Tooltip(
              message: context.l10n.voidReasonLine(payment.voidReason ?? ''),
              child: StatusBadge(context.l10n.voidStatus, tone: BadgeTone.danger, dot: true),
            )
          : StatusBadge(context.l10n.cashierSettled, tone: BadgeTone.success, dot: true),
      amount: Text(
        store.currency.format(payment.isVoided ? payment.totalDue : payment.netTotal),
        textAlign: TextAlign.end,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 14,
          color: payment.isVoided ? TawlaTokens.muted : null,
          decoration: payment.isVoided ? TextDecoration.lineThrough : null,
        ),
      ),
      actions: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!payment.isVoided)
            _rowAction(
              compact: compact,
              icon: Icons.print_outlined,
              label: context.l10n.cashierPrintChit,
              onPressed: () {
                final host = context;
                showReceiptPrint(store, payment, host.l10n).catchError((error) {
                  if (!host.mounted) return;
                  ScaffoldMessenger.of(host).showSnackBar(SnackBar(content: Text(host.l10n.receiptReprintFailed)));
                });
              },
            ),
          if (store.canRefund(payment)) ...[
            const SizedBox(width: 6),
            Tooltip(
              message: context.l10n.refundItem,
              child: OutlinedButton(
                style: _rowActionStyle,
                onPressed: () => showRefundLineDialog(context, store, payment),
                child: Semantics(label: context.l10n.refundItem, child: const Icon(Icons.undo, size: 18)),
              ),
            ),
          ],
          if (store.canReissue(payment))
            _rowAction(
              compact: compact,
              icon: Icons.replay,
              label: context.l10n.reissueAction(store.orderNumber(payment.shiftOrderNumber)),
              onPressed: () {
                store.startReissue(payment);
                context.go('/pos/takeout');
              },
            ),
          if (store.canVoid(payment)) ...[
            const SizedBox(width: 6),
            Tooltip(
              message: context.l10n.voidSale,
              child: OutlinedButton(
                style: _rowActionStyle.merge(CafeButtons.destructiveOutlined),
                onPressed: () => showVoidSaleDialog(context, store, payment),
                child: Semantics(label: context.l10n.voidSale, child: const Icon(Icons.block, size: 18)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _expenseLedgerRow(
    BuildContext context,
    CafeStore store,
    ShiftExpense expense, {
    bool compact = false,
  }) {
    final open = store.currentShift ?? store.openShift;
    final mine = store.currentCashier?.id == expense.cashierId;
    final canEdit = mine &&
        open != null &&
        open.isOpen &&
        open.id == expense.shiftId &&
        !expense.voided;
    return _ledgerRow(
      compact: compact,
      background: CafeColors.card,
      first: _twoLines(
        store.expenseCategoryLabel(expense),
        [expense.shortId, if (expense.description.isNotEmpty) expense.description, if (expense.staffName.isNotEmpty) expense.staffName].join('  ·  '),
      ),
      time: Text(formatTripoliTime(expense.createdAt), style: const TextStyle(fontSize: 14)),
      method: StatusBadge(context.l10n.cashierCashOut, tone: BadgeTone.terracotta),
      status: _expenseStatusPill(
        context,
        label: expense.editedFrom == null ? context.l10n.expenseLogged : context.l10n.expenseEdited,
        edited: expense.editedFrom != null,
        onTap: expense.editedFrom == null ? null : () => _showOriginal(context, store, expense),
      ),
      amount: Text(
        store.currency.format(-expense.amount),
        textAlign: TextAlign.end,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: CafeColors.alert),
      ),
      actions: canEdit
          ? _rowAction(
              compact: compact,
              icon: Icons.edit_outlined,
              label: context.l10n.expenseEdit,
              onPressed: () => _addExpense(context, store, editing: expense),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _expenseStatusPill(
    BuildContext context, {
    required String label,
    required bool edited,
    VoidCallback? onTap,
  }) {
    final pill = StatusBadge(label, tone: edited ? BadgeTone.danger : BadgeTone.navy, dot: true);
    if (onTap == null) return pill;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(8), child: pill);
  }

  void _showOriginal(BuildContext context, CafeStore store, ShiftExpense expense) {
    final prior = store.expenses.where((item) => item.id == expense.editedFrom);
    final original = prior.isEmpty ? null : prior.first;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.expenseOriginal),
        content: Text(
          original == null
              ? context.l10n.expenseOriginalMissing
              : '${original.shortId}\n${original.description}\n${store.currency.format(-original.amount)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.commonCancel),
          ),
        ],
      ),
    );
  }

  Future<void> _addExpense(
    BuildContext context,
    CafeStore store, {
    ShiftExpense? editing,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x99000000),
      builder: (context) => _ExpenseDialog(store: store, editing: editing),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.cashierExpenseSaved)));
    }
  }

  Future<void> _closeRegister(
    BuildContext context,
    CafeStore store,
    CashShift shift,
  ) async {
    final counted = TextEditingController();
    final expected = store.expectedDrawer(shift);
    // Two steps: type the count, then check it against what the drawer should hold. The count
    // must be a real number, so a blank or mistyped field can no longer close the drawer at 0.
    double? review;
    final actual = await showDialog<double>(
      context: context,
      barrierColor: const Color(0x99000000),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            final typed = parseMoneyInput(counted.text);
            final money = store.currency.format;
            final checking = review;
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 16, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.l10n.cashierCloseRegister,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (checking == null)
                        TextField(
                          key: const Key('close-register-count'),
                          controller: counted,
                          autofocus: true,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) {
                            if (typed != null) setState(() => review = typed);
                          },
                          decoration: InputDecoration(
                            labelText: context.l10n.cashierActualCashCounted,
                          ),
                        )
                      else ...[
                        _closeRow(context.l10n.cashierExpectedCash, money(expected)),
                        _closeRow(context.l10n.cashierCountedCash, money(checking)),
                        const Divider(height: 20),
                        _closeRow(
                          context.l10n.cashierDifferenceLabel,
                          money(checking - expected),
                          bold: true,
                          color: (checking - expected).abs() < 0.005
                              ? CafeColors.success
                              : CafeColors.alert,
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
                            onPressed: checking == null
                                ? () => Navigator.pop(context)
                                : () => setState(() => review = null),
                            child: Text(
                              checking == null
                                  ? context.l10n.commonCancel
                                  : context.l10n.cashierCloseBack,
                            ),
                          ),
                          const SizedBox(width: 12),
                          FilledButton(
                            key: const Key('close-register-confirm'),
                            style: FilledButton.styleFrom(minimumSize: const Size(120, 48)),
                            onPressed: checking != null
                                ? () => Navigator.pop(context, checking)
                                : typed == null
                                    ? null
                                    : () => setState(() => review = typed),
                            child: Text(
                              checking == null
                                  ? context.l10n.cashierCloseNext
                                  : context.l10n.cashierCloseRegister,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    counted.dispose();
    if (actual == null || !context.mounted) return;
    final error = await store.closeShift(actualCash: actual);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ??
              context.l10n.cashierDifference(
                store.currency.format(actual - expected),
              ),
        ),
      ),
    );
  }

}

class _ExpenseDialog extends StatefulWidget {
  const _ExpenseDialog({required this.store, this.editing});

  final CafeStore store;
  final ShiftExpense? editing;

  @override
  State<_ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<_ExpenseDialog> {
  late final amount = TextEditingController(
    text: widget.editing == null ? '' : widget.editing!.amount.toString(),
  );
  late final description = TextEditingController(
    text: widget.editing?.description ?? '',
  );
  late String? categoryId = _initialCategoryId();
  String? paidToId;

  bool get _isWithdrawal =>
      widget.store.expenseCategories.where((item) => item.id == categoryId && item.nameEn == 'Cash Withdrawal').isNotEmpty;

  String? _initialCategoryId() {
    final editing = widget.editing;
    if (editing == null) return null;
    if (editing.categoryId != null) return editing.categoryId;
    final name = editing.paidToCafe ? 'Café Expense' : 'Cash Withdrawal';
    final match = widget.store.expenseCategories.where((item) => item.nameEn == name);
    return match.isEmpty ? null : match.first.id;
  }
  var saving = false;
  String? error;

  @override
  void dispose() {
    amount.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (saving) return;
    final parsed = double.tryParse(amount.text.trim().replaceAll(',', '.'));
    if (categoryId == null ||
        parsed == null ||
        parsed <= 0 ||
        description.text.trim().isEmpty) {
      setState(() => error = context.l10n.cashierExpenseInvalid);
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final editing = widget.editing;
    final failure = editing == null
        ? await widget.store.addShiftExpense(
            categoryId: categoryId!,
            amount: parsed,
            description: description.text,
            paidToId: paidToId,
          )
        : await widget.store.editShiftExpense(
            expense: editing,
            categoryId: categoryId!,
            amount: parsed,
            description: description.text,
          );
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        saving = false;
        error = failure;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.editing == null
                    ? context.l10n.cashierAddExpense
                    : context.l10n.expenseEdit,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: categoryId,
                decoration: InputDecoration(
                  labelText: context.l10n.expenseType,
                ),
                items: [
                  for (final category in widget.store.expenseCategories.where((item) => item.enabled || item.id == categoryId).toList()
                    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)))
                    DropdownMenuItem(
                      value: category.id,
                      child: Text(category.label(widget.store.locale)),
                    ),
                ],
                onChanged: saving
                    ? null
                    : (value) => setState(() {
                        categoryId = value;
                        paidToId = null;
                      }),
              ),
              if (widget.editing == null && widget.store.payees.isNotEmpty && (_isWithdrawal ? widget.store.payees.length > 1 : true)) ...[
                const SizedBox(height: 10),
                // A withdrawal is paid to someone (the cashier unless picked); any other expense can be
                // tagged with an employee, or none.
                DropdownButtonFormField<String?>(
                  key: ValueKey(_isWithdrawal),
                  initialValue: paidToId ?? (_isWithdrawal ? widget.store.currentCashier?.id : null),
                  decoration: InputDecoration(labelText: _isWithdrawal ? context.l10n.expensePaidTo : context.l10n.expenseEmployee),
                  items: [
                    if (!_isWithdrawal) DropdownMenuItem<String?>(value: null, child: Text(context.l10n.expenseEmployeeNone)),
                    for (final person in widget.store.payees)
                      DropdownMenuItem<String?>(value: person.id, child: Text(person.name)),
                  ],
                  onChanged: saving ? null : (value) => setState(() => paidToId = value),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: amount,
                enabled: !saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: context.l10n.cashierExpenseAmount,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: description,
                enabled: !saving,
                decoration: InputDecoration(
                  labelText: context.l10n.cashierExpenseDescription,
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: const TextStyle(color: CafeColors.alert, fontSize: 12),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: saving
                        ? null
                        : () => Navigator.pop(context, false),
                    child: Text(context.l10n.commonCancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: saving ? null : _save,
                    child: Text(context.l10n.cashierExpenseAdd),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Width at which the ledger shows every column and labelled row buttons.
const _fullLedgerWidth = 960.0;

final _rowActionStyle = OutlinedButton.styleFrom(
  minimumSize: const Size(0, 40),
  padding: const EdgeInsets.symmetric(horizontal: 12),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
);

/// One "label ... amount" line of the close-register check.
Widget _closeRow(String label, String amount, {bool bold = false, Color? color}) {
  final style = TextStyle(fontSize: 16, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, color: color);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(amount, style: style),
      ],
    ),
  );
}
