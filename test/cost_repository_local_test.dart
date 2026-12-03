import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';
import 'package:menu_web_v1/data/app_database.dart';
import 'package:menu_web_v1/data/cost_repository.dart';
import 'package:menu_web_v1/data/local_state_store.dart';

const _beans = CostMaterial(
  id: 'beans',
  name: 'Beans',
  priceUnit: CostUnit.kg,
  purchase: CostPurchase(packCount: 2, packSize: 1, packUnit: CostUnit.kg, totalPaid: 80),
);
const _milk = CostMaterial(id: 'milk', name: 'Milk', priceUnit: CostUnit.l);
const _line = CostRecipeLine(id: 'l1', menuItemId: 'latte', materialId: 'beans', unit: CostUnit.g, amount: 18, low: 17, high: 20);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase.instance;
  late LocalStateStore store;

  setUp(() async {
    store = openMemoryLocalStateStore();
    await db.initLocal(store);
  });

  test('an offline install keeps costs in the local database', () async {
    final repo = CostRepository(db);
    expect(repo, isA<LocalCostRepository>());
    expect(await repo.saveMaterial(_beans), isNull);
    expect(await repo.saveMaterial(_milk), isNull);
    expect(await repo.saveLine(_line), isNull);

    // A fresh repository on the same database reads the same rows back.
    final loaded = await CostRepository(db).load();
    expect(loaded.error, isNull);
    expect(loaded.materials.map((m) => m.name), ['Beans', 'Milk']);
    expect(loaded.materials.first.unitPrice, 40);
    expect(loaded.lines.single.low, 17);
    expect(loaded.lines.single.high, 20);
    final result = calculateItemCost(
      sellingPrice: 5,
      recipe: loaded.lines,
      materials: {for (final m in loaded.materials) m.id: m},
    );
    expect(result.usual, closeTo(0.72, 1e-9));
  });

  test('saving the same id again keeps one row', () async {
    final repo = CostRepository(db);
    await repo.saveMaterial(_beans);
    await repo.saveMaterial(_beans);
    await repo.saveLine(_line);
    await repo.saveLine(_line);
    final loaded = await repo.load();
    expect(loaded.materials, hasLength(1));
    expect(loaded.lines, hasLength(1));
  });

  test('refuses what the server refuses', () async {
    final repo = CostRepository(db);
    await repo.saveMaterial(_beans);
    await repo.saveMaterial(_milk);
    await repo.saveLine(_line);

    expect(await repo.saveMaterial(const CostMaterial(id: 'x', name: ' beans ', priceUnit: CostUnit.g)), CostRepository.duplicateName);
    expect(await repo.saveMaterial(const CostMaterial(id: 'beans', name: 'Beans', priceUnit: CostUnit.l)), CostRepository.unitInUse,
        reason: 'beans are in a recipe');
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
      await repo.saveMaterial(const CostMaterial(
        id: 'sugar',
        name: 'Sugar',
        priceUnit: CostUnit.kg,
        purchase: CostPurchase(packCount: 1, packSize: 1, packUnit: CostUnit.l, totalPaid: 5),
      )),
      isNotNull,
      reason: 'a purchase in litres for a kg-priced material',
    );
    final loaded = await repo.load();
    expect(loaded.materials, hasLength(2), reason: 'nothing refused was saved');
    expect(loaded.lines, hasLength(1));
  });

  test('deleting a material removes it from recipes', () async {
    final repo = CostRepository(db);
    await repo.saveMaterial(_beans);
    await repo.saveLine(_line);
    expect(await repo.deleteMaterial('beans'), isNull);
    final loaded = await repo.load();
    expect(loaded.materials, isEmpty);
    expect(loaded.lines, isEmpty);
  });

  test('deleting a recipe line keeps the material', () async {
    final repo = CostRepository(db);
    await repo.saveMaterial(_beans);
    await repo.saveLine(_line);
    expect(await repo.deleteLine('l1'), isNull);
    final loaded = await repo.load();
    expect(loaded.materials, hasLength(1));
    expect(loaded.lines, isEmpty);
  });
}
