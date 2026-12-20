import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';
import 'package:menu_web_v1/core/material_stock.dart';
import 'package:menu_web_v1/data/app_database.dart';
import 'package:menu_web_v1/data/cost_repository.dart';
import 'package:menu_web_v1/data/local_state_store.dart';
import 'package:menu_web_v1/models/models.dart';

/// Offline (local database) material stock: the same rules as the server's
/// 20261220120000_material_stock.sql, checked on this PC's database.
final db = AppDatabase.instance;

const _beans = CostMaterial(id: 'beans', name: 'Beans', priceUnit: CostUnit.kg, lossPercent: 10);
const _milk = CostMaterial(id: 'milk', name: 'Milk', priceUnit: CostUnit.l);
const _sugar = CostMaterial(id: 'sugar', name: 'Sugar', priceUnit: CostUnit.g);
const _cups = CostMaterial(id: 'cups', name: 'Cups', priceUnit: CostUnit.piece);

CostPurchase _purchase(String id, String materialId, double count, double size, CostUnit unit) => CostPurchase(
      id: id,
      materialId: materialId,
      purchasedOn: DateTime(2026, 12, 20),
      packCount: count,
      packSize: size,
      packUnit: unit,
      totalPaid: 10,
    );

List<OrderLine> _ticket(MenuItem dish, int qty) => [OrderLine(menuItemId: dish.id, name: dish.nameEn, qty: qty, unitPrice: dish.price)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LocalCostRepository repo;
  late MenuItem latte;
  var clock = DateTime.utc(2026, 12, 20, 8);

  Future<CostMaterial> material(String id) async => (await repo.load()).materials.singleWhere((m) => m.id == id);

  setUp(() async {
    await db.initLocal(openMemoryLocalStateStore());
    clock = DateTime.utc(2026, 12, 20, 8);
    // Each save happens a second after the one before, so "counted since" is clear.
    repo = LocalCostRepository(db, now: () => clock = clock.add(const Duration(seconds: 1)));
    latte = MenuItem(id: 'latte', nameIt: 'Latte', nameEn: 'Latte', price: 5, categoryId: 'drinks');
    await db.writeMenuItems([latte], changed: [latte]);
    for (final m in [_beans, _milk, _sugar, _cups]) {
      expect(await repo.saveMaterial(m), isNull);
    }
    for (final line in const [
      CostRecipeLine(id: 'l1', menuItemId: 'latte', materialId: 'beans', unit: CostUnit.g, amount: 18, low: 17, high: 20),
      CostRecipeLine(id: 'l2', menuItemId: 'latte', materialId: 'milk', unit: CostUnit.ml, amount: 200),
      CostRecipeLine(id: 'l3', menuItemId: 'latte', materialId: 'sugar', unit: CostUnit.g, amount: 5),
      CostRecipeLine(id: 'l4', menuItemId: 'latte', materialId: 'cups', unit: CostUnit.piece),
    ]) {
      expect(await repo.saveLine(line), isNull);
    }
  });
  tearDown(() => db.closeLocal());

  Future<void> openShift() async {
    final cashierId = (await db.createCashier(name: 'Sara', pin: '1234', initials: 'S'))!;
    expect((await db.loginCashier(cashierId, '1234'))['ok'], isTrue);
    final shift = CashShift(id: 'shift-1', cashierId: cashierId, openedAt: DateTime.now().toUtc(), openingCash: 0);
    await db.writeShifts([shift, ...db.shifts]);
  }

  test('a new material is untracked until counted; saving it again keeps the stock', () async {
    expect((await material('beans')).tracksStock, isFalse);
    final first = await repo.countStock('beans', 1);
    expect(first.error, isNull);
    expect(first.expected, isNull);
    expect(first.difference, isNull);
    // The app sends an older copy, even one carrying a made-up amount.
    expect(await repo.saveMaterial(const CostMaterial(id: 'beans', name: 'Beans', priceUnit: CostUnit.kg, stockQty: 50)), isNull);
    expect((await material('beans')).stockQty, 1);
  });

  test('purchases add stock; a correction or delete changes it by the difference', () async {
    await repo.countStock('beans', 1);
    await repo.countStock('milk', 10);
    expect(await repo.savePurchase(_purchase('bag', 'beans', 2, 1, CostUnit.kg)), isNull);
    expect((await material('beans')).stockQty, 3);
    await repo.savePurchase(_purchase('bag', 'beans', 2, 1, CostUnit.kg));
    expect((await material('beans')).stockQty, 3, reason: 'a retried save adds once');
    await repo.savePurchase(_purchase('bag', 'beans', 2, 500, CostUnit.g));
    expect((await material('beans')).stockQty, 2, reason: '2 × 500 g instead of 2 × 1 kg');

    await repo.savePurchase(_purchase('carton', 'milk', 1, 1, CostUnit.l));
    expect((await material('milk')).stockQty, 11);
    await repo.deletePurchase('carton');
    expect((await material('milk')).stockQty, 10);

    await repo.savePurchase(_purchase('sugar bag', 'sugar', 1, 1, CostUnit.kg));
    expect((await material('sugar')).tracksStock, isFalse, reason: 'an untracked material stays untracked');

    // After a count the counted amount stands; a later correction does not move it.
    final count = await repo.countStock('beans', 1.8);
    expect(count.expected, 2);
    expect(count.difference, closeTo(-0.2, 1e-9));
    await repo.savePurchase(_purchase('bag', 'beans', 2, 1, CostUnit.kg));
    expect((await material('beans')).stockQty, 1.8);
    await repo.deletePurchase('bag');
    expect((await material('beans')).stockQty, 1.8);
  });

  test('each sale on this PC takes recipe × qty × (1 + loss %); stock may go below 0', () async {
    await repo.countStock('beans', 1);
    await repo.countStock('milk', 1);
    await repo.countStock('cups', 100);
    await openShift();

    expect(await db.quickTakeoutReceipt(_ticket(latte, 2), null), isNull);
    expect((await material('beans')).stockQty, 0.9604, reason: '2 × 18 g × 1.1 = 39.6 g');
    expect((await material('milk')).stockQty, 0.6);
    expect((await material('cups')).stockQty, 100, reason: 'a line with no amount takes nothing');
    expect((await material('sugar')).tracksStock, isFalse);

    await db.writeCarts({'t1': CartState(tableId: 't1', lines: _ticket(latte, 4))});
    final table = CafeTable(id: 't1', number: '1', qrSlug: 't1');
    await db.writeTables([table], changed: [table]);
    expect(await db.sendTableCart('t1'), isNull);
    expect((await material('milk')).stockQty, closeTo(-0.2, 1e-9), reason: '0.6 − 0.8 L');
    expect((await material('milk')).isLow, isTrue);
    expect(db.menuItems.single.soldOut, isFalse, reason: 'running out only warns');

    final moves = await repo.loadMoves('milk');
    expect(moves.error, isNull);
    expect(moves.moves.where((m) => m.kind == CostStockMoveKind.sale).map((m) => m.change), unorderedEquals([-0.4, -0.8]));
  });

  test('switching kg to g converts the stock; null stops tracking', () async {
    await repo.countStock('beans', 0.9);
    expect(await repo.saveMaterial(_beans.copyWith(priceUnit: CostUnit.g)), isNull);
    expect((await material('beans')).stockQty, 900);
    expect((await material('beans')).lossPercent, 10, reason: 'editing keeps the loss %');
    await repo.countStock('beans', null);
    expect((await material('beans')).tracksStock, isFalse);
  });

  test('refuses a bad count or loss %, and a deleted material takes its history', () async {
    expect((await repo.countStock('beans', -1)).error, isNotNull);
    expect((await repo.countStock('nope', 1)).error, isNotNull);
    expect(await repo.saveMaterial(_beans.copyWith(lossPercent: 120)), isNotNull);
    await repo.countStock('beans', 1);
    expect((await repo.loadMoves('beans')).moves, hasLength(1));
    await repo.deleteMaterial('beans');
    expect((await repo.loadMoves('beans')).moves, isEmpty);
  });
}
