import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';
import 'package:menu_web_v1/core/profit_report.dart';
import 'package:menu_web_v1/data/app_database.dart';
import 'package:menu_web_v1/data/cost_repository.dart';
import 'package:menu_web_v1/data/local_state_store.dart';

const _beans = CostMaterial(id: 'beans', name: 'Beans', priceUnit: CostUnit.kg);
const _milk = CostMaterial(id: 'milk', name: 'Milk', priceUnit: CostUnit.l);
const _line = CostRecipeLine(id: 'l1', menuItemId: 'latte', materialId: 'beans', unit: CostUnit.g, amount: 18, low: 17, high: 20);
final _january = CostPurchase(
  id: 'p1',
  materialId: 'beans',
  purchasedOn: DateTime(2026, 1, 5),
  packCount: 2,
  packSize: 1,
  packUnit: CostUnit.kg,
  totalPaid: 80,
);
final _april = CostPurchase(
  id: 'p2',
  materialId: 'beans',
  purchasedOn: DateTime(2026, 4, 2),
  packCount: 4,
  packSize: 500,
  packUnit: CostUnit.g,
  totalPaid: 100,
);
final _rent = CostFixedCost(id: 'rent', name: 'Rent', kind: CostFixedKind.rent, monthlyAmount: 1500, startsOn: DateTime(2026, 1));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase.instance;
  late LocalStateStore store;

  setUp(() async {
    store = openMemoryLocalStateStore();
    await db.initLocal(store);
  });

  test('an offline install keeps materials, purchases and recipes in the local database', () async {
    final repo = CostRepository(db);
    expect(repo, isA<LocalCostRepository>());
    expect(await repo.saveMaterial(_beans), isNull);
    expect(await repo.saveMaterial(_milk), isNull);
    expect(await repo.savePurchase(_january), isNull);
    expect(await repo.savePurchase(_april), isNull);
    expect(await repo.saveLine(_line), isNull);

    // A fresh repository on the same database reads the same rows back.
    final loaded = await CostRepository(db).load();
    expect(loaded.error, isNull);
    expect(loaded.materials.map((m) => m.name), ['Beans', 'Milk']);
    expect(loaded.purchases.map((p) => p.purchasedOn), [DateTime(2026, 1, 5), DateTime(2026, 4, 2)]);
    expect(loaded.lines.single.low, 17);
    expect(loaded.lines.single.high, 20);
    final prices = CostPriceBook(loaded.purchases);
    double latte(DateTime day) => calculateItemCost(
          sellingPrice: 5,
          recipe: loaded.lines,
          materials: {for (final m in loaded.materials) m.id: m},
          prices: prices,
          day: day,
        ).usual;
    expect(latte(DateTime(2026, 2, 1)), closeTo(0.72, 1e-9));
    expect(latte(DateTime(2026, 5, 1)), closeTo(0.90, 1e-9));
  });

  test('saving the same id again keeps one row', () async {
    final repo = CostRepository(db);
    await repo.saveMaterial(_beans);
    await repo.saveMaterial(_beans);
    await repo.saveLine(_line);
    await repo.saveLine(_line);
    await repo.savePurchase(_january);
    await repo.savePurchase(_january);
    await repo.saveFixedCosts([_rent]);
    await repo.saveFixedCosts([_rent]);
    final loaded = await repo.load();
    expect(loaded.materials, hasLength(1));
    expect(loaded.lines, hasLength(1));
    expect(loaded.purchases, hasLength(1));
    expect(loaded.fixedCosts, hasLength(1));
  });

  test('refuses what the server refuses', () async {
    final repo = CostRepository(db);
    await repo.saveMaterial(_beans);
    await repo.saveMaterial(_milk);
    await repo.saveLine(_line);
    await repo.savePurchase(CostPurchase(
      id: 'm1',
      materialId: 'milk',
      purchasedOn: DateTime(2026, 1, 5),
      packCount: 1,
      packSize: 1,
      packUnit: CostUnit.l,
      totalPaid: 5,
    ));

    expect(await repo.saveMaterial(const CostMaterial(id: 'x', name: ' beans ', priceUnit: CostUnit.g)), CostRepository.duplicateName);
    expect(await repo.saveMaterial(const CostMaterial(id: 'beans', name: 'Beans', priceUnit: CostUnit.l)), CostRepository.unitInUse,
        reason: 'beans are in a recipe');
    expect(await repo.saveMaterial(const CostMaterial(id: 'milk', name: 'Milk', priceUnit: CostUnit.kg)), CostRepository.unitInUse,
        reason: 'milk has a purchase');
    expect(await repo.saveMaterial(const CostMaterial(id: 'beans', name: 'Beans', priceUnit: CostUnit.g)), isNull,
        reason: 'kg to g stays weight');
    expect(
      await repo.saveLine(const CostRecipeLine(id: 'l2', menuItemId: 'latte', materialId: 'milk', unit: CostUnit.g, amount: 5)),
      CostRepository.unitInUse,
    );
    expect(
      await repo.saveLine(const CostRecipeLine(id: 'l3', menuItemId: 'latte', materialId: 'beans', unit: CostUnit.g, amount: 5)),
      isNotNull,
      reason: 'one line per material per dish',
    );
    expect(
      await repo.saveLine(const CostRecipeLine(id: 'l4', menuItemId: 'tea', materialId: 'milk', unit: CostUnit.ml, amount: 5, low: 6)),
      isNotNull,
      reason: 'low above usual',
    );
    expect(
      await repo.savePurchase(CostPurchase(
        id: 'bad',
        materialId: 'beans',
        purchasedOn: DateTime(2026, 2, 1),
        packCount: 1,
        packSize: 1,
        packUnit: CostUnit.l,
        totalPaid: 5,
      )),
      CostRepository.unitInUse,
      reason: 'a purchase in litres for a kg-priced material',
    );
    expect(
      await repo.savePurchase(CostPurchase(
        id: 'none',
        materialId: 'beans',
        purchasedOn: DateTime(2026, 2, 1),
        packCount: 0,
        packSize: 1,
        packUnit: CostUnit.kg,
        totalPaid: 5,
      )),
      isNotNull,
      reason: 'zero packs',
    );
    expect(
      await repo.saveFixedCosts([
        CostFixedCost(id: 'back', name: 'Back', kind: CostFixedKind.other, monthlyAmount: 5, startsOn: DateTime(2026, 3), endsOn: DateTime(2026, 2)),
      ]),
      isNotNull,
      reason: 'ends before it starts',
    );
    expect(
      await repo.saveFixedCosts([CostFixedCost(id: 'minus', name: 'Minus', kind: CostFixedKind.other, monthlyAmount: -1, startsOn: DateTime(2026, 3))]),
      isNotNull,
      reason: 'a negative amount',
    );
    final loaded = await repo.load();
    expect(loaded.materials, hasLength(2), reason: 'nothing refused was saved');
    expect(loaded.lines, hasLength(1));
    expect(loaded.purchases, hasLength(1));
    expect(loaded.fixedCosts, isEmpty);
  });

  test('deleting a material removes its recipe lines and purchases', () async {
    final repo = CostRepository(db);
    await repo.saveMaterial(_beans);
    await repo.saveLine(_line);
    await repo.savePurchase(_january);
    expect(await repo.deleteMaterial('beans'), isNull);
    final loaded = await repo.load();
    expect(loaded.materials, isEmpty);
    expect(loaded.lines, isEmpty);
    expect(loaded.purchases, isEmpty);
  });

  test('deleting a recipe line or a purchase keeps the material', () async {
    final repo = CostRepository(db);
    await repo.saveMaterial(_beans);
    await repo.saveLine(_line);
    await repo.savePurchase(_january);
    expect(await repo.deleteLine('l1'), isNull);
    expect(await repo.deletePurchase('p1'), isNull);
    final loaded = await repo.load();
    expect(loaded.materials, hasLength(1));
    expect(loaded.lines, isEmpty);
    expect(loaded.purchases, isEmpty);
  });

  test('a change of monthly amount ends the old row and starts a new one, together', () async {
    final repo = CostRepository(db);
    await repo.saveFixedCosts([_rent]);
    expect(await repo.saveFixedCosts(CostFixedCost.changeAmount(_rent, 1800, DateTime(2026, 7, 15), 'rent2')), isNull);
    final loaded = await repo.load();
    expect(loaded.fixedCosts.map((c) => (c.monthlyAmount, c.startsOn, c.endsOn)), [
      (1500, DateTime(2026, 1), DateTime(2026, 6)),
      (1800, DateTime(2026, 7), null),
    ]);
  });

  test('report settings are kept; none saved means cash withdrawals are left out', () async {
    final repo = CostRepository(db);
    expect((await repo.load()).settings.excludedExpenseKeys, isNull);
    expect(await repo.saveSettings(const CostSettings(excludedExpenseKeys: {'withdrawal', 'cat-materials'})), isNull);
    expect((await repo.load()).settings.excludedExpenseKeys, {'withdrawal', 'cat-materials'});
  });

  test('the wage choice is kept offline with the types left out, and no record is removed', () async {
    const automatic = CostWageChoice(source: CostWageSource.automatic, categoryId: 'wage-cat');
    const manual = CostWageChoice(source: CostWageSource.manual, categoryId: 'wage-cat');
    final wages = CostFixedCost(id: 'wages', name: 'Wages', kind: CostFixedKind.wages, monthlyAmount: 40, startsOn: DateTime(2026, 1));
    await CostRepository(db).saveFixedCosts([_rent, wages]);
    expect((await CostRepository(db).load()).settings.wages, isNull, reason: 'not chosen on a new install');

    expect(await CostRepository(db).saveSettings(const CostSettings(excludedExpenseKeys: {'withdrawal'}, wages: automatic)), isNull);
    final loaded = await CostRepository(db).load();
    expect(loaded.settings.wages, automatic, reason: 'a fresh repository reads the choice back');
    expect(loaded.settings.excludedExpenseKeys, {'withdrawal'});
    expect(loaded.fixedCosts.map((cost) => cost.id), containsAll(['rent', 'wages']), reason: 'manual wages are kept, only left out of profit');

    await CostRepository(db).saveSettings(loaded.settings.copyWith(wages: () => manual));
    final switched = await CostRepository(db).load();
    await CostRepository(db).saveSettings(switched.settings.copyWith(excludedExpenseKeys: () => {'withdrawal', 'stock'}));
    final last = await CostRepository(db).load();
    expect(last.settings.wages, manual, reason: 'leaving another type out keeps the choice');
    expect(last.settings.excludedExpenseKeys, {'withdrawal', 'stock'});
    expect((store.readDoc('costSettings') as Map)['wage_source'], 'manual');
    expect((store.readDoc('costSettings') as Map)['wage_category_id'], 'wage-cat');
    expect(last.fixedCosts, hasLength(2));
  });

  test('settings saved before the wage choice read as not chosen', () async {
    store.writeDoc('costSettings', {
      'excluded_expense_keys': ['withdrawal'],
    });
    final loaded = await CostRepository(db).load();
    expect(loaded.settings.wages, isNull);
    expect(loaded.settings.excludedExpenseKeys, {'withdrawal'});
  });

  test("the first Cost Calculator's last purchase becomes a dated purchase", () async {
    store.writeDoc('costMaterials', [
      {'id': 'beans', 'name': 'Beans', 'price_unit': 'kg', 'pack_count': 2, 'pack_size': 1, 'pack_unit': 'kg', 'total_paid': 80},
      {'id': 'cups', 'name': 'Cups', 'price_unit': 'pc', 'pack_count': null, 'pack_size': null, 'pack_unit': null, 'total_paid': null},
    ]);
    final repo = LocalCostRepository(db, today: () => DateTime(2026, 12, 3));
    final loaded = await repo.load();
    expect(loaded.materials.map((m) => m.name), ['Beans', 'Cups']);
    final purchase = loaded.purchases.single;
    expect(purchase.materialId, 'beans');
    expect(purchase.purchasedOn, DateTime(2026, 12, 3));
    expect(purchase.unitPrice(CostUnit.kg), 40);
    final saved = store.readDoc('costMaterials') as List;
    expect(saved.every((row) => !(row as Map).containsKey('pack_count')), isTrue, reason: 'the old fields are gone');
    // Loading again moves nothing twice.
    expect((await repo.load()).purchases, hasLength(1));
  });
}
