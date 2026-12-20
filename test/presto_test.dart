import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/sales_report.dart';
import 'package:menu_web_v1/data/app_database.dart';
import 'package:menu_web_v1/data/local_state_store.dart';
import 'package:menu_web_v1/models/models.dart';
import 'package:menu_web_v1/state/cafe_store.dart';

final db = AppDatabase.instance;

/// A store with Sara signed in on the till, her shift open.
Future<CafeStore> _signedInStore() async {
  await db.createCashier(name: 'Sara', pin: '1234', initials: 'S');
  final store = CafeStore(db)..cafe = db.cafe;
  await store.syncFromDisk();
  store.selectCashier(store.cashiers.single.id);
  for (final digit in '1234'.split('')) {
    store.enterPinDigit(digit);
  }
  expect(await store.signInCashier(), isTrue, reason: store.loginError);
  return store;
}

Future<CashShift> _signIn() async {
  final id = (await db.createCashier(name: 'Sara', pin: '1234', initials: 'S'))!;
  expect((await db.loginCashier(id, '1234'))['ok'], isTrue);
  final shift = CashShift(id: 'shift-$id', cashierId: id, openedAt: DateTime.now().toUtc(), openingCash: 0);
  await db.writeShifts([shift, ...db.shifts]);
  return shift;
}

MenuItem _tea() => MenuItem(
      id: 'tea',
      nameIt: 'Tea',
      nameEn: 'Tea',
      price: 5,
      categoryId: 'drinks',
      discountPercent: 10,
      discountApplied: true,
      prestoPrice: 7,
    );

Payment _sale(double total, {double? rate, DateTime? voidedAt}) => Payment(
      id: 'p$total$rate',
      orderId: 'o',
      tableId: '',
      totalDue: total,
      cashReceived: total,
      changeDue: 0,
      cashierId: 'c',
      shiftId: 's',
      paidAt: DateTime.utc(2026, 12, 20, 10),
      prestoRate: rate,
      voidedAt: voidedAt,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('dish prices', () {
    test('a Presto line uses the Presto price and no discount; extras go on top', () {
      final tea = _tea();
      final line = tea.lineWith(locale: 'en', presto: true, qty: 2);
      expect(line.unitPrice, 7);
      expect(line.listUnitPrice, 7);
      expect(line.total, 14);
      expect(tea.lineWith(locale: 'en').unitPrice, 4.5, reason: 'a normal sale keeps the discount');
    });

    test('a dish without a Presto price sells on Presto at its normal price, not discounted', () {
      final tea = _tea()..prestoPrice = null;
      expect(tea.prestoSalePrice, 5);
      expect(tea.lineWith(locale: 'en', presto: true).unitPrice, 5);
    });

    test('the Presto price is saved and read back with the dish', () {
      final back = MenuItem.fromJson(_tea().toJson());
      expect(back.prestoPrice, 7);
      expect(MenuItem.fromJson((_tea()..prestoPrice = null).toJson()).prestoPrice, isNull);
      expect(_tea().syncKey, isNot((_tea()..prestoPrice = 8).syncKey), reason: 'a Presto price change must sync');
    });
  });

  group('commission', () {
    test('is what was paid, less refunds, times the rate the sale kept', () {
      expect(_sale(40, rate: 0.15).prestoCommission, 6);
      expect(_sale(40).prestoCommission, 0);
      expect(_sale(40, rate: 0.15, voidedAt: DateTime.utc(2026)).prestoCommission, 0);
      expect(Payment.fromJson(_sale(40, rate: 0.2).toJson()).prestoRate, 0.2);
      expect(Payment.fromJson(_sale(40).toJson()).isPresto, isFalse);
    });

    test('the report adds up kept Presto sales and takes the cut off the net', () {
      final presto = ReportPresto.ofPayments([
        _sale(40, rate: 0.15),
        _sale(21, rate: 0.2),
        _sale(10),
        _sale(99, rate: 0.15, voidedAt: DateTime.utc(2026)),
      ]);
      expect(presto.count, 2);
      expect(presto.total, 61);
      expect(presto.commission, 10.2);
      expect(presto.payout, closeTo(50.8, 0.001));
      final report = SalesReport(
        from: DateTime(2026, 12, 20),
        to: DateTime(2026, 12, 20),
        salesCount: 3,
        salesTotal: 71,
        voidCount: 0,
        voidTotal: 0,
        methods: const [],
        expenses: const [],
        presto: presto,
      );
      expect(report.net, closeTo(60.8, 0.001));
      expect(report.withDishes(const []).presto.commission, 10.2, reason: 'adding dishes keeps Presto');
    });
  });

  group('on the offline till', () {
    setUp(() async => db.initLocal(openMemoryLocalStateStore()));
    tearDown(() => db.closeLocal());

    test('a Presto sale is refused until the admin turns Presto on', () async {
      await _signIn();
      final tea = _tea();
      final error = await db.quickTakeoutReceipt([tea.lineWith(locale: 'en', presto: true)], null, presto: true);
      expect(error, 'presto is off');
      expect(db.payments, isEmpty);
    });

    test('is paid by a disabled Presto type, keeps its rate, and stays out of the drawer', () async {
      final store = await _signedInStore();
      final shift = store.currentShift!;
      expect(await store.setPresto(enabled: true, rate: 0.15), isNull);
      expect(store.prestoEnabled, isTrue);
      final tea = _tea();
      expect(await store.checkoutTakeout(lines: [tea.lineWith(locale: 'en', presto: true, qty: 2)], presto: true), isNull);
      await store.syncFromDisk();

      final sale = store.payments.single;
      expect(sale.totalDue, 14);
      expect(sale.prestoRate, 0.15);
      expect(sale.isTakeout, isTrue);
      final type = store.paymentTypes.firstWhere((type) => type.id == sale.paymentTypeId);
      expect(type.nameEn, 'Presto');
      expect(type.enabled, isFalse);
      expect(store.enabledPaymentTypes.map((type) => type.id), isNot(contains(type.id)));
      expect(store.isCashSale(sale), isFalse);
      expect(store.expectedDrawer(store.shifts.firstWhere((item) => item.id == shift.id)), 0);

      // A later change of the rate leaves the sale as it was; the next sale reuses the type.
      await store.setPresto(enabled: true, rate: 0.2);
      expect(await store.checkoutTakeout(lines: [tea.lineWith(locale: 'en', presto: true)], presto: true), isNull);
      await store.syncFromDisk();
      expect(store.payments.firstWhere((p) => p.id == sale.id).prestoRate, 0.15);
      expect(store.payments.where((p) => p.paymentTypeId == type.id), hasLength(2));
      expect(store.paymentTypes.where((t) => t.nameEn == 'Presto'), hasLength(1));
      store.dispose();
    });

    test('a voided Presto sale cannot be re-rung', () async {
      final store = await _signedInStore();
      await store.setPresto(enabled: true, rate: 0.15);
      await store.checkoutTakeout(lines: [_tea().lineWith(locale: 'en', presto: true)], presto: true);
      await store.syncFromDisk();
      final sale = store.payments.single;
      expect(await db.voidPayment(sale.id, 'wrong order'), isNull);
      await store.syncFromDisk();
      expect(store.canReissue(store.payments.single), isFalse);
      expect(await db.quickTakeoutReceipt([_tea().lineWith(locale: 'en')], null, reissueOf: sale.id), 'cannot reissue');
      store.dispose();
    });

    test('a type the owner already named Presto is taken over, and Presto sales keep their type', () async {
      final store = await _signedInStore();
      expect(await db.addPaymentType('presto ', 'بريستو'), isNull);
      final own = db.paymentTypes.firstWhere((type) => type.nameEn == 'presto ');
      await store.setPresto(enabled: true, rate: 0.1);
      await store.checkoutTakeout(lines: [_tea().lineWith(locale: 'en', presto: true)], presto: true);
      await store.syncFromDisk();
      final sale = store.payments.single;
      expect(sale.paymentTypeId, own.id);
      expect(db.paymentTypes.where((type) => type.nameEn.trim().toLowerCase() == 'presto'), hasLength(1));
      expect(db.paymentTypes.firstWhere((type) => type.id == own.id).enabled, isFalse);
      expect(await db.changePaymentType(sale.id, db.paymentTypes.first.id), 'presto sale');
      store.dispose();
    });

    test('the Presto setting survives a restart of the till', () async {
      final store = CafeStore(db);
      await store.setPresto(enabled: true, rate: 0.125);
      expect(store.prestoPercentLabel, '12.5');
      expect(db.cafe['prestoEnabled'], isTrue);
      expect(db.cafe['prestoRate'], 0.125);
      store.dispose();
    });
  });
}
