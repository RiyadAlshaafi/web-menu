import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/core/cost_calc.dart';
import 'package:menu_web_v1/data/app_database.dart';
import 'package:menu_web_v1/data/cost_repository.dart';
import 'package:menu_web_v1/l10n/app_localizations.dart';
import 'package:menu_web_v1/models/models.dart';
import 'package:menu_web_v1/screens/admin_screens.dart';
import 'package:menu_web_v1/state/cafe_store.dart';

import 'support/admin_test_app.dart';

/// Keeps rows in memory; saving the same id twice keeps one row, like the server's upsert.
class _FakeCosts implements CostRepository {
  _FakeCosts(List<CostMaterial> materials, List<CostRecipeLine> lines)
      : _materials = {for (final m in materials) m.id: m},
        _lines = {for (final l in lines) l.id: l};

  final Map<String, CostMaterial> _materials;
  final Map<String, CostRecipeLine> _lines;

  @override
  bool get available => true;

  @override
  Future<({List<CostMaterial> materials, List<CostRecipeLine> lines, String? error})> load() async =>
      (materials: _materials.values.toList(), lines: _lines.values.toList(), error: null);

  @override
  Future<String?> saveMaterial(CostMaterial material) async {
    _materials[material.id] = material;
    return null;
  }

  @override
  Future<String?> deleteMaterial(String id) async {
    _materials.remove(id);
    _lines.removeWhere((_, line) => line.materialId == id);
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

  int get materialCount => _materials.length;
}

CafeStore _store(String locale) {
  final store = CafeStore(AppDatabase.instance);
  store.locale = locale;
  store.categories = [MenuCategory(id: 'c1', nameEn: 'Coffee', nameAr: 'قهوة')];
  store.menuItems = [MenuItem(id: 'latte', nameIt: 'لاتيه', nameEn: 'Latte', price: 5, categoryId: 'c1')];
  return store;
}

const _beans = CostMaterial(
  id: 'beans',
  name: 'Beans',
  priceUnit: CostUnit.kg,
  purchase: CostPurchase(packCount: 2, packSize: 1, packUnit: CostUnit.kg, totalPaid: 80),
);
const _milk = CostMaterial(id: 'milk', name: 'Milk', priceUnit: CostUnit.l);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final en = lookupAppLocalizations(const Locale('en'));

  testWidgets('shows the cost range, price left and names a missing price', (tester) async {
    final repo = _FakeCosts([_beans, _milk], const [
      CostRecipeLine(id: 'l1', menuItemId: 'latte', materialId: 'beans', unit: CostUnit.g, amount: 18, low: 17, high: 20),
      CostRecipeLine(id: 'l2', menuItemId: 'latte', materialId: 'milk', unit: CostUnit.ml, amount: 200),
    ]);
    await pumpAdminScreen(tester, AdminCostsScreen(repository: repo), _store('en'));
    await tester.pumpAndSettle();

    expect(find.text('0.680 – 0.800 LYD'), findsWidgets, reason: 'beans line and total');
    expect(find.text('5.000 LYD'), findsOneWidget);
    expect(find.text('4.200 – 4.320 LYD'), findsOneWidget);
    expect(find.text(en.costsIncomplete), findsWidgets);
    expect(find.text(en.costsGapNoPrice('Milk')), findsOneWidget);
  });

  testWidgets('a dish with no recipe says so', (tester) async {
    await pumpAdminScreen(tester, AdminCostsScreen(repository: _FakeCosts([_beans], const [])), _store('en'));
    await tester.pumpAndSettle();
    expect(find.text(en.costsGapNoRecipe), findsOneWidget);
  });

  testWidgets('adding a material shows the unit price and saves once', (tester) async {
    final repo = _FakeCosts(const [], const []);
    await pumpAdminScreen(tester, AdminCostsScreen(repository: repo), _store('en'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.costsTabMaterials));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.costsAddMaterial));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Coffee beans');
    await tester.enterText(fields.at(1), '2');
    await tester.enterText(fields.at(2), '1');
    await tester.enterText(fields.at(3), '80');
    await tester.pump();
    expect(find.text('${en.costsReceived('2 kg')} · ${en.costsPerUnit('40.000 LYD', 'kg')}'), findsOneWidget);

    await tester.tap(find.text(en.costsSave));
    await tester.pumpAndSettle();
    expect(repo.materialCount, 1);
    expect(find.text(en.costsPerUnit('40.000 LYD', 'kg')), findsOneWidget);
  });

  testWidgets('works right to left in Arabic', (tester) async {
    final repo = _FakeCosts([_beans], const [
      CostRecipeLine(id: 'l1', menuItemId: 'latte', materialId: 'beans', unit: CostUnit.g, amount: 18),
    ]);
    await pumpAdminScreen(
      tester,
      Directionality(textDirection: TextDirection.rtl, child: AdminCostsScreen(repository: repo)),
      _store('ar'),
    );
    await tester.pumpAndSettle();
    final ar = lookupAppLocalizations(const Locale('ar'));
    expect(find.text(ar.costsTabCalculator), findsOneWidget);
    expect(find.text(ar.costsComplete), findsOneWidget);
    expect(find.text('0.720 د.ل'), findsWidgets);
  });
}
