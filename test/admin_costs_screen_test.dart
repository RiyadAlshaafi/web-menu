import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';
import 'package:menu_web_v1/core/material_stock.dart';
import 'package:menu_web_v1/core/profit_report.dart';
import 'package:menu_web_v1/core/sales_report.dart';
import 'package:menu_web_v1/data/app_database.dart';
import 'package:menu_web_v1/data/cost_repository.dart';
import 'package:menu_web_v1/features/app_feature.dart';
import 'package:menu_web_v1/data/profit_sales_source.dart';
import 'package:menu_web_v1/l10n/app_localizations.dart';
import 'package:menu_web_v1/models/models.dart';
import 'package:menu_web_v1/screens/admin_screens.dart';
import 'package:menu_web_v1/state/cafe_store.dart';
import 'package:menu_web_v1/widgets/tawla_ui.dart';

import 'support/admin_test_app.dart';

/// Keeps rows in memory; saving the same id twice keeps one row, like the server's upsert.
class _FakeCosts implements CostRepository {
  _FakeCosts(
    List<CostMaterial> materials,
    List<CostRecipeLine> lines, {
    List<CostPurchase> purchases = const [],
    List<CostFixedCost> fixedCosts = const [],
  })  : _materials = {for (final m in materials) m.id: m},
        _lines = {for (final l in lines) l.id: l},
        _purchases = {for (final p in purchases) p.id: p},
        _fixed = {for (final f in fixedCosts) f.id: f};

  final Map<String, CostMaterial> _materials;
  final Map<String, CostRecipeLine> _lines;
  final Map<String, CostPurchase> _purchases;
  final Map<String, CostFixedCost> _fixed;
  CostSettings _settings = const CostSettings();

  @override
  Future<CostData> load() async => (
        materials: _materials.values.toList(),
        lines: _lines.values.toList(),
        purchases: _purchases.values.toList(),
        fixedCosts: _fixed.values.toList(),
        settings: _settings,
        error: null,
      );

  @override
  Future<String?> saveMaterial(CostMaterial material) async {
    _materials[material.id] = material;
    return null;
  }

  @override
  Future<String?> deleteMaterial(String id) async {
    _materials.remove(id);
    _lines.removeWhere((_, line) => line.materialId == id);
    _purchases.removeWhere((_, purchase) => purchase.materialId == id);
    return null;
  }

  @override
  Future<String?> saveLine(CostRecipeLine line) async {
    _lines[line.id] = line;
    return null;
  }

  @override
  Future<String?> deleteLine(String id) async {
    _lines.remove(id);
    return null;
  }

  @override
  Future<String?> savePurchase(CostPurchase purchase) async {
    _purchases[purchase.id] = purchase;
    return null;
  }

  @override
  Future<String?> deletePurchase(String id) async {
    _purchases.remove(id);
    return null;
  }

  @override
  Future<String?> saveFixedCosts(List<CostFixedCost> costs) async {
    for (final cost in costs) {
      _fixed[cost.id] = cost;
    }
    return null;
  }

  @override
  Future<String?> deleteFixedCost(String id) async {
    _fixed.remove(id);
    return null;
  }

  @override
  Future<String?> saveSettings(CostSettings settings) async {
    _settings = settings;
    return null;
  }

  @override
  Future<CostCountResult> countStock(String materialId, double? counted) async {
    final material = _materials[materialId];
    if (material == null) return (expected: null, difference: null, error: 'failed');
    final expected = material.stockQty;
    _materials[materialId] = CostMaterial(
      id: material.id,
      name: material.name,
      priceUnit: material.priceUnit,
      stockQty: counted,
      lossPercent: material.lossPercent,
      lowAt: material.lowAt,
    );
    return (expected: expected, difference: expected == null || counted == null ? null : roundStock(counted - expected), error: null);
  }

  /// What [loadMoves] returns.
  List<CostStockMove> moves = const [];

  @override
  Future<({List<CostStockMove> moves, String? error})> loadMoves(String materialId) async => (moves: moves, error: null);

  CostMaterial material(String id) => _materials[id]!;

  int get materialCount => _materials.length;
  int get purchaseCount => _purchases.length;
  List<CostFixedCost> get fixedCosts => _fixed.values.toList();
  CostSettings get settings => _settings;
}

/// Lattes sold: 100 in January, 80 in February, 50 in March so far, at 5 each. In January the
/// till also paid 30 of café expenses and 100 of cash withdrawals.
class _FakeSales implements ProfitSalesSource {
  static const _lattes = {1: 100, 2: 80, 3: 50};

  @override
  Future<({SalesReport? report, String? error})> monthReport(DateTime from, DateTime to) async {
    final sold = _lattes[from.month] ?? 0;
    return (
      report: SalesReport(
        from: from,
        to: to,
        salesCount: sold,
        salesTotal: sold * 5,
        voidCount: 0,
        voidTotal: 0,
        methods: const [],
        expenses: [
          if (from.month == 1) ...const [
            ReportExpenseGroup(typeKey: 'cafe', typeId: null, typeEn: 'Café Expense', typeAr: '', employeeId: null, employee: '', count: 1, total: 30),
            ReportExpenseGroup(typeKey: 'withdrawal', typeId: null, typeEn: 'Cash Withdrawal', typeAr: '', employeeId: null, employee: '', count: 1, total: 100),
          ],
        ],
      ),
      error: null,
    );
  }

  @override
  Future<({List<DishSalesPeriod>? periods, String? error})> dishPeriods(DateTime from, DateTime to, List<DateTime> breaks) async {
    return (
      periods: [
        for (final period in reportPeriods(from, to, breaks))
          DishSalesPeriod(
            from: period.from,
            to: period.to,
            dishes: [
              if (period.from.day == 1 && (_lattes[period.from.month] ?? 0) > 0)
                ReportDish(id: 'latte', name: 'Latte', qty: _lattes[period.from.month]!, total: _lattes[period.from.month]! * 5.0),
            ],
          ),
      ],
      error: null,
    );
  }
}

CafeStore _store(String locale) {
  final store = CafeStore(AppDatabase.instance);
  store.locale = locale;
  store.categories = [MenuCategory(id: 'c1', nameEn: 'Coffee', nameAr: 'قهوة')];
  store.menuItems = [MenuItem(id: 'latte', nameIt: 'لاتيه', nameEn: 'Latte', price: 5, categoryId: 'c1')];
  return store;
}

final _today = DateTime(2026, 3, 15);
const _beans = CostMaterial(id: 'beans', name: 'Beans', priceUnit: CostUnit.kg);
const _milk = CostMaterial(id: 'milk', name: 'Milk', priceUnit: CostUnit.l);
CostPurchase _beansBought(String id, DateTime on, double paid) =>
    CostPurchase(id: id, materialId: 'beans', purchasedOn: on, packCount: 2, packSize: 1, packUnit: CostUnit.kg, totalPaid: paid);
final _january = _beansBought('p1', DateTime(2026, 1, 1), 80);
final _february = _beansBought('p2', DateTime(2026, 2, 1), 100);
const _latte = CostRecipeLine(id: 'l1', menuItemId: 'latte', materialId: 'beans', unit: CostUnit.g, amount: 18);

Widget _screen(_FakeCosts repo, {ProfitSalesSource? sales}) =>
    AdminCostsScreen(repository: repo, sales: sales ?? _FakeSales(), today: _today);

/// March only: 100 of sales (10 teas), and 30 of wages the cashier recorded under "Salaries"
/// (id 'wage-cat') for Sara.
class _WageSales implements ProfitSalesSource {
  @override
  Future<({SalesReport? report, String? error})> monthReport(DateTime from, DateTime to) async => (
        report: SalesReport(
          from: from,
          to: to,
          salesCount: from.month == 3 ? 10 : 0,
          salesTotal: from.month == 3 ? 100 : 0,
          voidCount: 0,
          voidTotal: 0,
          methods: const [],
          expenses: [
            if (from.month == 3)
              const ReportExpenseGroup(
                typeKey: 'wage-cat',
                typeId: 'wage-cat',
                typeEn: 'Salaries',
                typeAr: 'رواتب',
                employeeId: 'sara',
                employee: 'Sara',
                count: 1,
                total: 30,
              ),
          ],
        ),
        error: null,
      );

  @override
  Future<({List<DishSalesPeriod>? periods, String? error})> dishPeriods(DateTime from, DateTime to, List<DateTime> breaks) async => (
        periods: [
          for (final period in reportPeriods(from, to, breaks))
            DishSalesPeriod(
              from: period.from,
              to: period.to,
              dishes: [if (period.from.month == 3) const ReportDish(id: 'tea', name: 'Tea', qty: 10, total: 100)],
            ),
        ],
        error: null,
      );
}

List<ExpenseCategory> _wageCategories() => [
      ExpenseCategory(id: 'wage-cat', nameEn: 'Salaries', nameAr: 'رواتب', enabled: true, sortOrder: 1),
      ExpenseCategory(id: 'cw-cat', nameEn: 'Cash Withdrawal', nameAr: 'سحب نقدي', enabled: true, sortOrder: 2),
    ];

/// 40 a month of wages the owner enters by hand, from March.
final _manualWages = CostFixedCost(id: 'wages', name: 'Wages', kind: CostFixedKind.wages, monthlyAmount: 40, startsOn: DateTime(2026, 3));

/// The Profit report's "profit estimate" figure.
String _profit(WidgetTester tester, AppLocalizations l10n) =>
    tester.widgetList<FigureCard>(find.byType(FigureCard)).firstWhere((card) => card.label == l10n.costsReportProfitEstimate).value;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final en = lookupAppLocalizations(const Locale('en'));
  final ar = lookupAppLocalizations(const Locale('ar'));

  testWidgets('shows the cost range, price left and names a missing price', (tester) async {
    final repo = _FakeCosts([_beans, _milk], const [
      CostRecipeLine(id: 'l1', menuItemId: 'latte', materialId: 'beans', unit: CostUnit.g, amount: 18, low: 17, high: 20),
      CostRecipeLine(id: 'l2', menuItemId: 'latte', materialId: 'milk', unit: CostUnit.ml, amount: 200),
    ], purchases: [_january]);
    await pumpAdminScreen(tester, _screen(repo), _store('en'));
    await tester.pumpAndSettle();

    expect(find.text('0.680 – 0.800 LYD'), findsWidgets, reason: 'beans line and total');
    expect(find.text('5.000 LYD'), findsOneWidget);
    expect(find.text('4.200 – 4.320 LYD'), findsOneWidget);
    expect(find.text(en.costsIncomplete), findsWidgets);
    expect(find.text(en.costsGapNoPrice('Milk')), findsOneWidget);
  });

  testWidgets("the calculator uses today's price: the latest purchase", (tester) async {
    final repo = _FakeCosts([_beans], const [_latte], purchases: [_january, _february]);
    await pumpAdminScreen(tester, _screen(repo), _store('en'));
    await tester.pumpAndSettle();
    expect(find.text('0.900 LYD'), findsWidgets, reason: '18 g at 50 per kg');
  });

  testWidgets('a dish with no recipe says so', (tester) async {
    await pumpAdminScreen(tester, _screen(_FakeCosts([_beans], const [])), _store('en'));
    await tester.pumpAndSettle();
    expect(find.text(en.costsGapNoRecipe), findsOneWidget);
  });

  testWidgets('adding a material with its first purchase shows the unit price and saves once', (tester) async {
    final repo = _FakeCosts(const [], const []);
    await pumpAdminScreen(tester, _screen(repo), _store('en'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.costsTabMaterials));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.costsAddMaterial));
    await tester.pumpAndSettle();

    // Name, loss %, warn below, then the first purchase: packs, size, paid.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Coffee beans');
    await tester.enterText(fields.at(3), '2');
    await tester.enterText(fields.at(4), '1');
    await tester.enterText(fields.at(5), '80');
    await tester.pump();
    expect(find.text('${en.costsReceived('2 kg')} · ${en.costsPerUnit('40.000 LYD', 'kg')}'), findsOneWidget);

    await tester.tap(find.text(en.costsSave));
    await tester.pumpAndSettle();
    expect(repo.materialCount, 1);
    expect(repo.purchaseCount, 1);
    expect(find.text(en.costsPerUnit('40.000 LYD', 'kg')), findsOneWidget);
  });

  testWidgets("a material's purchases are listed newest first, and a new one is added", (tester) async {
    final repo = _FakeCosts([_beans], const [], purchases: [_january, _february]);
    await pumpAdminScreen(tester, _screen(repo), _store('en'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.costsTabMaterials));
    await tester.pumpAndSettle();
    expect(find.text(en.costsPerUnit('50.000 LYD', 'kg')), findsOneWidget, reason: "today's price is February's");

    await tester.tap(find.text('Beans'));
    await tester.pumpAndSettle();
    expect(find.text(en.costsPurchasesOf('Beans')), findsOneWidget);
    final feb = tester.getTopLeft(find.text('Feb 1, 2026'));
    final jan = tester.getTopLeft(find.text('Jan 1, 2026'));
    expect(feb.dy, lessThan(jan.dy));

    await tester.tap(find.widgetWithText(FilledButton, en.costsAddPurchase));
    await tester.pumpAndSettle();
    final fields = find.descendant(of: find.byType(AlertDialog).last, matching: find.byType(TextField));
    await tester.enterText(fields.at(0), '1');
    await tester.enterText(fields.at(1), '1');
    await tester.enterText(fields.at(2), '35');
    await tester.tap(find.text(en.costsSave));
    await tester.pumpAndSettle();
    expect(repo.purchaseCount, 3);
    expect(find.text('Mar 15, 2026'), findsOneWidget, reason: 'dated today, listed in the open dialog');
  });

  testWidgets('a monthly cost is added, and till expense types can be left out', (tester) async {
    final repo = _FakeCosts(const [], const []);
    final store = _store('en')
      ..expenseCategories = [
        ExpenseCategory(id: 'cafe-cat', nameEn: 'Café Expense', nameAr: 'مصروف المقهى', enabled: true, sortOrder: 1),
        ExpenseCategory(id: 'cw-cat', nameEn: 'Cash Withdrawal', nameAr: 'سحب نقدي', enabled: true, sortOrder: 2),
      ];
    await pumpAdminScreen(tester, _screen(repo), store);
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.costsTabMonthly));
    await tester.pumpAndSettle();

    await tester.tap(find.text(en.costsAddFixed));
    await tester.pumpAndSettle();
    final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    await tester.enterText(fields.at(1), '1500');
    await tester.tap(find.text(en.costsSave));
    await tester.pumpAndSettle();
    expect(repo.fixedCosts.single.name, en.costsKindRent, reason: 'a blank name takes the type');
    expect(repo.fixedCosts.single.startsOn, DateTime(2026, 3));
    expect(find.text(en.costsPerMonth('1,500.000 LYD')), findsOneWidget);

    final withdrawals = find.widgetWithText(CheckboxListTile, 'Cash Withdrawal');
    expect(tester.widget<CheckboxListTile>(withdrawals).value, isFalse, reason: 'left out until ticked');
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Café Expense'));
    await tester.pumpAndSettle();
    expect(repo.settings.excludedExpenseKeys, containsAll(['cafe-cat', 'cafe', 'cw-cat', 'withdrawal']));
  });


  testWidgets('stock purchases can stay in the till but be excluded from profit by id', (tester) async {
    final repo = _FakeCosts(const [], const []);
    final store = _store('en')..expenseCategories = [
      ExpenseCategory(id: 'stock', nameEn: 'Stock purchases', nameAr: 'مشتريات المواد', enabled: true, sortOrder: 3),
    ];
    await pumpAdminScreen(tester, _screen(repo), store);
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.costsTabMonthly));
    await tester.pumpAndSettle();
    final setup = find.text(en.costsSetupStockPurchases);
    await tester.ensureVisible(setup);
    await tester.tap(setup);
    await tester.pumpAndSettle();
    expect(repo.settings.excludedExpenseKeys, contains('stock'));
    expect(store.expenseCategories.single.enabled, isTrue);
    expect(tester.widget<CheckboxListTile>(find.byKey(const ValueKey('expense-stock'))).value, isFalse);
  });

  testWidgets('the profit report costs each month at its own price and shares the costs', (tester) async {
    final rent = CostFixedCost(id: 'rent', name: 'Rent', kind: CostFixedKind.rent, monthlyAmount: 150, startsOn: DateTime(2026, 1));
    final repo = _FakeCosts([_beans], const [_latte], purchases: [_january, _february], fixedCosts: [rent]);
    await pumpAdminScreen(tester, _screen(repo), _store('en'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.costsTabReport));
    await tester.pumpAndSettle();
    ignoreOverflow(tester);

    // Sales 1150; materials 100 × 0.72 + 80 × 0.90 + 50 × 0.90 = 189; till 30 (withdrawals
    // left out); rent 3 × 150 = 450. Left 481, all of it shared over the 230 lattes.
    expect(find.text('1,150.000 LYD'), findsOneWidget);
    expect(find.text('189.000 LYD'), findsOneWidget);
    expect(find.text('30.000 LYD'), findsOneWidget);
    expect(find.text('450.000 LYD'), findsOneWidget);
    expect(find.text('481.000 LYD'), findsOneWidget);
    expect(find.text('0.720 – 0.900'), findsOneWidget, reason: "the latte's material cost changed in February");
    expect(find.text('481.000'), findsNWidgets(2), reason: 'the total row and the latte row');
    expect(find.text(en.costsReportPartMonth), findsOneWidget);
  });

  testWidgets('wages: before a choice the old 30 stays; Automatic shows 70 and Manual 60', (tester) async {
    final repo = _FakeCosts(const [], const [], fixedCosts: [_manualWages]);
    final store = _store('en')..expenseCategories = _wageCategories();
    await pumpAdminScreen(tester, _screen(repo, sales: _WageSales()), store);
    await tester.pumpAndSettle();
    Finder tab(String text) => find.descendant(of: find.byType(TabBar), matching: find.text(text));
    Future<void> open(String text) async {
      await tester.tap(tab(text));
      await tester.pumpAndSettle();
      ignoreOverflow(tester);
    }

    await open(en.costsTabReport);
    expect(_profit(tester, en), '30.000 LYD', reason: 'not chosen yet: both wage records count, as before');
    expect(find.text(en.costsReportWagesNotChosen), findsOneWidget);

    await open(en.costsTabMonthly);
    final automatic = find.byKey(const ValueKey('wage-source-automatic'));
    final manual = find.byKey(const ValueKey('wage-source-manual'));
    await tester.ensureVisible(automatic);
    await tester.pumpAndSettle();
    expect(tester.widget<RadioListTile<CostWageSource>>(automatic).enabled, isFalse, reason: 'pick the wage type first');
    expect(find.text(en.costsWagesPickCategory), findsOneWidget);
    expect(find.text(en.costsWagesHelp), findsOneWidget, reason: 'says the choice applies to the report range');

    final dropdown = find.byType(DropdownButtonFormField<String>);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salaries').last);
    await tester.pumpAndSettle();
    expect(repo.settings.wages, isNull, reason: 'nothing is saved until a source is chosen');
    expect(find.text(en.costsWagesNotChosen), findsOneWidget);

    await tester.tap(automatic);
    await tester.pumpAndSettle();
    expect(repo.settings.wages, const CostWageChoice(source: CostWageSource.automatic, categoryId: 'wage-cat'));
    expect(repo.settings.excludedExpenseKeys, containsAll(['cw-cat', 'withdrawal']), reason: 'cash withdrawals stay left out');
    expect(repo.fixedCosts, hasLength(1), reason: 'the manual wages row is kept');
    final wageBox = find.byKey(const ValueKey('expense-wage-cat'));
    expect(tester.widget<CheckboxListTile>(wageBox).value, isTrue);
    expect(tester.widget<CheckboxListTile>(wageBox).onChanged, isNull, reason: 'the wage choice decides this type');
    expect(find.text(en.costsWagesSetByChoice(en.costsWagesAutomatic)), findsOneWidget);
    expect(find.text(en.costsWagesRange), findsOneWidget);

    await open(en.costsTabReport);
    expect(_profit(tester, en), '70.000 LYD');
    expect(find.text(en.costsReportWages(en.costsWagesAutomatic)), findsOneWidget);

    await open(en.costsTabMonthly);
    await tester.ensureVisible(manual);
    await tester.pumpAndSettle();
    await tester.tap(manual);
    await tester.pumpAndSettle();
    expect(repo.settings.wages, const CostWageChoice(source: CostWageSource.manual, categoryId: 'wage-cat'));
    expect(tester.widget<CheckboxListTile>(wageBox).value, isFalse);

    await open(en.costsTabReport);
    expect(_profit(tester, en), '60.000 LYD');
    expect(find.text(en.costsReportWages(en.costsWagesManual)), findsOneWidget);
  });

  testWidgets('leaving out another expense type keeps the wage choice', (tester) async {
    final repo = _FakeCosts(const [], const [], fixedCosts: [_manualWages]);
    const choice = CostWageChoice(source: CostWageSource.manual, categoryId: 'wage-cat');
    await repo.saveSettings(const CostSettings(excludedExpenseKeys: {'withdrawal'}, wages: choice));
    final store = _store('en')
      ..expenseCategories = [
        ..._wageCategories(),
        ExpenseCategory(id: 'cafe-cat', nameEn: 'Café Expense', nameAr: 'مصروف المقهى', enabled: true, sortOrder: 3),
      ];
    await pumpAdminScreen(tester, _screen(repo, sales: _WageSales()), store);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text(en.costsTabMonthly)));
    await tester.pumpAndSettle();
    final cafe = find.byKey(const ValueKey('expense-cafe-cat'));
    await tester.ensureVisible(cafe);
    await tester.pumpAndSettle();
    await tester.tap(cafe);
    await tester.pumpAndSettle();
    expect(repo.settings.excludedExpenseKeys, containsAll(['cafe-cat', 'withdrawal']));
    expect(repo.settings.wages, choice);
  });

  testWidgets('the wage choice reads right to left in Arabic', (tester) async {
    final repo = _FakeCosts(const [], const [], fixedCosts: [_manualWages]);
    await repo.saveSettings(
      const CostSettings(excludedExpenseKeys: {'withdrawal'}, wages: CostWageChoice(source: CostWageSource.manual, categoryId: 'wage-cat')),
    );
    final store = _store('ar')..expenseCategories = _wageCategories();
    await pumpAdminScreen(
      tester,
      Directionality(textDirection: TextDirection.rtl, child: _screen(repo, sales: _WageSales())),
      store,
    );
    await tester.pumpAndSettle();
    Finder tab(String text) => find.descendant(of: find.byType(TabBar), matching: find.text(text));

    await tester.tap(tab(ar.costsTabMonthly));
    await tester.pumpAndSettle();
    ignoreOverflow(tester);
    expect(find.text(ar.costsWagesTitle), findsOneWidget);
    expect(find.text(ar.costsWagesAutomatic), findsOneWidget);
    expect(find.text(ar.costsWagesManual), findsOneWidget);
    expect(find.text('رواتب'), findsWidgets, reason: 'the chosen type, by its Arabic name');
    expect(tester.widget<RadioGroup<CostWageSource>>(find.byType(RadioGroup<CostWageSource>)).groupValue, CostWageSource.manual);
    expect(find.text(ar.costsWagesSetByChoice(ar.costsWagesManual)), findsOneWidget);

    await tester.tap(tab(ar.costsTabReport));
    await tester.pumpAndSettle();
    ignoreOverflow(tester);
    expect(_profit(tester, ar), '60.000 د.ل');
    expect(find.text(ar.costsReportWages(ar.costsWagesManual)), findsOneWidget);
  });

  testWidgets('works right to left in Arabic', (tester) async {
    final rent = CostFixedCost(id: 'rent', name: 'إيجار', kind: CostFixedKind.rent, monthlyAmount: 150, startsOn: DateTime(2026, 1));
    final repo = _FakeCosts([_beans], const [_latte], purchases: [_january], fixedCosts: [rent]);
    await pumpAdminScreen(
      tester,
      Directionality(textDirection: TextDirection.rtl, child: _screen(repo)),
      _store('ar'),
    );
    await tester.pumpAndSettle();
    expect(find.text(ar.costsTabCalculator), findsOneWidget);
    expect(find.text(ar.costsComplete), findsOneWidget);
    expect(find.text('0.720 د.ل'), findsWidgets);

    Finder tab(String text) => find.descendant(of: find.byType(TabBar), matching: find.text(text));
    await tester.tap(tab(ar.costsTabReport));
    await tester.pumpAndSettle();
    ignoreOverflow(tester);
    // Materials 230 × 0.72 = 165.6; left 1150 − 165.6 − 30 − 450 = 504.4.
    expect(find.text('504.400 د.ل'), findsOneWidget);
    expect(find.text(ar.costsReportByItem), findsOneWidget);

    await tester.tap(tab(ar.costsTabMonthly));
    await tester.pumpAndSettle();
    expect(find.text(ar.costsPerMonth('150.000 د.ل')), findsOneWidget);
  });

  group('material stock', () {
    const counted = CostMaterial(id: 'beans', name: 'Beans', priceUnit: CostUnit.kg, stockQty: 0.4, lossPercent: 5, lowAt: 0.5);

    testWidgets('a material shows what is left, in red with Low under its mark', (tester) async {
      final repo = _FakeCosts([counted, _milk], const []);
      await pumpAdminScreen(tester, _screen(repo), _store('en'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.costsTabMaterials));
      await tester.pumpAndSettle();
      expect(find.text(en.costsStockLeft('0.4 kg')), findsOneWidget);
      expect(find.text(en.costsStockLow), findsOneWidget);
      expect(find.text(en.costsLossShort('5')), findsOneWidget);
      expect(find.text(en.costsStockNotCounted), findsOneWidget, reason: 'milk was never counted');
    });

    testWidgets('counting shows the gap from what the app expected', (tester) async {
      final repo = _FakeCosts([counted], const []);
      await pumpAdminScreen(tester, _screen(repo), _store('en'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.costsTabMaterials));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(en.costsCountStock));
      await tester.pumpAndSettle();
      expect(find.text(en.costsCountExpected(en.costsStockLeft('0.4 kg'))), findsOneWidget);
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), '0.3');
      await tester.tap(find.text(en.costsSave));
      await tester.pumpAndSettle();
      expect(repo.material('beans').stockQty, 0.3);
      expect(find.text(en.costsCountDifference('0.4 kg', '0.3 kg', '0.1 kg', 'less')), findsOneWidget);
      expect(find.text(en.costsStockLeft('0.3 kg')), findsOneWidget);
    });

    testWidgets('a bad count is refused, and Stop counting untracks the material', (tester) async {
      final repo = _FakeCosts([counted], const []);
      await pumpAdminScreen(tester, _screen(repo), _store('en'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.costsTabMaterials));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(en.costsCountStock));
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'abc');
      await tester.tap(find.text(en.costsSave));
      await tester.pumpAndSettle();
      expect(find.text(en.costsInvalidNumber), findsOneWidget);
      await tester.tap(find.text(en.costsStockStop));
      await tester.pumpAndSettle();
      expect(repo.material('beans').stockQty, isNull);
      expect(find.text(en.costsStockNotCounted), findsOneWidget);
    });

    testWidgets('the material dialog saves the loss % and warning, and keeps the stock', (tester) async {
      final repo = _FakeCosts([counted], const []);
      await pumpAdminScreen(tester, _screen(repo), _store('en'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.costsTabMaterials));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(en.commonEdit));
      await tester.pumpAndSettle();
      final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
      await tester.enterText(fields.at(1), '120');
      await tester.tap(find.text(en.costsSave));
      await tester.pumpAndSettle();
      expect(find.text(en.costsInvalidNumber), findsOneWidget, reason: 'loss is 0–100 %');

      await tester.enterText(fields.at(1), '8');
      await tester.enterText(fields.at(2), '');
      await tester.tap(find.text(en.costsSave));
      await tester.pumpAndSettle();
      final saved = repo.material('beans');
      expect(saved.lossPercent, 8);
      expect(saved.lowAt, isNull);
      expect(saved.stockQty, 0.4);
    });

    testWidgets('the history lists changes and offers the loss % the counts suggest', (tester) async {
      final repo = _FakeCosts([counted], const []);
      CostStockMove move(int hour, CostStockMoveKind kind, double change, {double? expected, double? counted}) => CostStockMove(
            id: 'm$hour',
            materialId: 'beans',
            kind: kind,
            change: change,
            createdAt: DateTime.utc(2026, 3, 1, hour),
            expected: expected,
            counted: counted,
          );
      // Counted 2 kg, sold 1.05 kg (1 kg of recipe + 5 %), then counted 0.85 kg: 0.1 kg more lost.
      repo.moves = [
        move(1, CostStockMoveKind.count, 2, counted: 2),
        move(2, CostStockMoveKind.sale, -1.05),
        move(3, CostStockMoveKind.count, -0.1, expected: 0.95, counted: 0.85),
      ];
      await pumpAdminScreen(tester, _screen(repo), _store('en'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.costsTabMaterials));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(en.costsStockHistory));
      await tester.pumpAndSettle();
      expect(find.text(en.costsMoveSale), findsOneWidget);
      expect(find.text(en.costsMoveCount), findsNWidgets(2));
      expect(find.text(en.costsLossSuggestion('15', '5')), findsOneWidget);
      await tester.tap(find.text(en.costsLossUse));
      await tester.pumpAndSettle();
      expect(repo.material('beans').lossPercent, 15);
    });

    testWidgets('with material stock off the Materials tab shows prices only', (tester) async {
      final repo = _FakeCosts([counted], const []);
      final store = _store('en')..features = FeatureSet.fromKeys(const ['cost_calculator', 'stock']);
      await pumpAdminScreen(tester, _screen(repo), store);
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.costsTabMaterials));
      await tester.pumpAndSettle();
      expect(find.text(en.costsStockLeft('0.4 kg')), findsNothing);
      expect(find.byTooltip(en.costsCountStock), findsNothing);
      await tester.tap(find.byTooltip(en.commonEdit));
      await tester.pumpAndSettle();
      expect(find.text(en.costsLossPercent), findsNothing);
      await tester.tap(find.text(en.costsSave));
      await tester.pumpAndSettle();
      expect(repo.material('beans').lossPercent, 5, reason: 'a hidden loss % is kept');
    });

    testWidgets('the Dishes tab holds dish stock and can open first', (tester) async {
      final repo = _FakeCosts([_beans], const []);
      await pumpAdminScreen(
        tester,
        AdminCostsScreen(repository: repo, sales: _FakeSales(), today: _today, initialTab: AdminCostsScreen.dishesTab),
        _store('en'),
      );
      await tester.pumpAndSettle();
      expect(find.text(en.costsTabDishes), findsOneWidget);
      expect(find.text(en.stockHelp), findsOneWidget);
    });
  });
}
