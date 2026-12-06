import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/cost_calc.dart';
import '../core/profit_report.dart';
import '../core/report_error.dart';
import '../core/sales_report.dart' show tripoliDay;
import '../offline/offline_sync.dart' show isNetworkError;
import 'app_database.dart';
import 'error_codes.dart';

typedef CostData = ({
  List<CostMaterial> materials,
  List<CostRecipeLine> lines,
  List<CostPurchase> purchases,
  List<CostFixedCost> fixedCosts,
  CostSettings settings,
  String? error,
});

CostData _failed(String error) => (
  materials: const <CostMaterial>[],
  lines: const <CostRecipeLine>[],
  purchases: const <CostPurchase>[],
  fixedCosts: const <CostFixedCost>[],
  settings: const CostSettings(),
  error: error,
);

/// The owner's materials, purchases, recipe lines, monthly costs and report settings. Online
/// they live on the café's server (row security lets only the café's signed-in owner read or
/// write them); offline, in this PC's local database. Ids come from the app and every save
/// replaces the row with that id, so a retried save never makes a second row.
abstract interface class CostRepository {
  /// The server for an online install, this PC's database for an offline one.
  factory CostRepository(AppDatabase db) => db.isLocal ? LocalCostRepository(db) : OnlineCostRepository(db);

  /// A material name this café already uses.
  static const duplicateName = 'cost_duplicate_name';

  /// A material used in a recipe or a purchase can't switch between weight, volume and pieces.
  static const unitInUse = 'cost_unit_in_use';

  static String newId() => Secrets.id();

  Future<CostData> load();
  Future<String?> saveMaterial(CostMaterial material);
  Future<String?> deleteMaterial(String id);
  Future<String?> saveLine(CostRecipeLine line);
  Future<String?> deleteLine(String id);
  Future<String?> savePurchase(CostPurchase purchase);
  Future<String?> deletePurchase(String id);

  /// Saves the rows together: changing an amount ends one row and starts another.
  Future<String?> saveFixedCosts(List<CostFixedCost> costs);
  Future<String?> deleteFixedCost(String id);
  Future<String?> saveSettings(CostSettings settings);
}

/// Rows in the server's shape, used by both stores.
abstract final class CostRows {
  static String day(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  static DateTime? _day(Object? value) {
    final parsed = value is String ? DateTime.tryParse(value) : null;
    return parsed == null ? null : costDay(parsed);
  }

  static Map<String, dynamic> material(CostMaterial material, String? cafeId) => {
    'id': material.id,
    'restaurant_id': ?cafeId,
    'name': material.name.trim(),
    'price_unit': material.priceUnit.key,
  };

  static Map<String, dynamic> line(CostRecipeLine line, String? cafeId) => {
    'id': line.id,
    'restaurant_id': ?cafeId,
    'menu_item_id': line.menuItemId,
    'material_id': line.materialId,
    'unit': line.unit.key,
    'amount': line.amount,
    'amount_low': line.low,
    'amount_high': line.high,
  };

  static Map<String, dynamic> purchase(CostPurchase purchase, String? cafeId) => {
    'id': purchase.id,
    'restaurant_id': ?cafeId,
    'material_id': purchase.materialId,
    'purchased_on': day(purchase.purchasedOn),
    'pack_count': purchase.packCount,
    'pack_size': purchase.packSize,
    'pack_unit': purchase.packUnit.key,
    'total_paid': purchase.totalPaid,
  };

  static Map<String, dynamic> fixedCost(CostFixedCost cost, String? cafeId) {
    final ends = cost.endsOn;
    return {
      'id': cost.id,
      'restaurant_id': ?cafeId,
      'name': cost.name.trim(),
      'kind': cost.kind.key,
      'monthly_amount': cost.monthlyAmount,
      'starts_on': day(monthOf(cost.startsOn)),
      'ends_on': ends == null ? null : day(monthOf(ends)),
    };
  }

  static Map<String, dynamic> settings(CostSettings settings, String? cafeId) => {
    'restaurant_id': ?cafeId,
    'excluded_expense_keys': (settings.excludedExpenseKeys ?? const <String>{}).toList()..sort(),
    'wage_source': settings.wages?.source.key,
    'wage_category_id': settings.wages?.categoryId,
  };

  static double? _num(Object? value) => value is num ? value.toDouble() : (value is String ? double.tryParse(value) : null);

  static CostMaterial? toMaterial(Map<String, dynamic> row) {
    final unit = CostUnit.fromKey(row['price_unit'] as String?);
    if (unit == null) return null;
    return CostMaterial(id: row['id'] as String, name: (row['name'] as String?) ?? '', priceUnit: unit);
  }

  static CostRecipeLine? toLine(Map<String, dynamic> row) {
    final unit = CostUnit.fromKey(row['unit'] as String?);
    if (unit == null) return null;
    return CostRecipeLine(
      id: row['id'] as String,
      menuItemId: row['menu_item_id'] as String,
      materialId: row['material_id'] as String,
      unit: unit,
      amount: _num(row['amount']),
      low: _num(row['amount_low']),
      high: _num(row['amount_high']),
    );
  }

  static CostPurchase? toPurchase(Map<String, dynamic> row) {
    final unit = CostUnit.fromKey(row['pack_unit'] as String?);
    final on = _day(row['purchased_on']);
    final count = _num(row['pack_count']);
    final size = _num(row['pack_size']);
    final paid = _num(row['total_paid']);
    if (unit == null || on == null || count == null || size == null || paid == null) return null;
    return CostPurchase(
      id: row['id'] as String,
      materialId: row['material_id'] as String,
      purchasedOn: on,
      packCount: count,
      packSize: size,
      packUnit: unit,
      totalPaid: paid,
    );
  }

  static CostFixedCost? toFixedCost(Map<String, dynamic> row) {
    final starts = _day(row['starts_on']);
    final amount = _num(row['monthly_amount']);
    if (starts == null || amount == null) return null;
    return CostFixedCost(
      id: row['id'] as String,
      name: (row['name'] as String?) ?? '',
      kind: CostFixedKind.fromKey(row['kind'] as String?),
      monthlyAmount: amount,
      startsOn: starts,
      endsOn: _day(row['ends_on']),
    );
  }

  static CostSettings toSettings(Map<String, dynamic>? row) {
    final keys = row?['excluded_expense_keys'];
    final source = CostWageSource.fromKey(row?['wage_source']);
    final category = row?['wage_category_id'];
    return CostSettings(
      excludedExpenseKeys: keys is List
          ? {
              for (final key in keys)
                if (key is String) key,
            }
          : null,
      wages: source != null && category is String && category.isNotEmpty ? CostWageChoice(source: source, categoryId: category) : null,
    );
  }

  static List<CostMaterial> materials(Iterable<Map<String, dynamic>> rows) {
    final list = [for (final row in rows) ?toMaterial(row)]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return List.unmodifiable(list);
  }

  static List<CostRecipeLine> lines(Iterable<Map<String, dynamic>> rows) => List.unmodifiable([for (final row in rows) ?toLine(row)]);

  static List<CostPurchase> purchases(Iterable<Map<String, dynamic>> rows) =>
      List.unmodifiable([for (final row in rows) ?toPurchase(row)]..sort((a, b) => a.purchasedOn.compareTo(b.purchasedOn)));

  static List<CostFixedCost> fixedCosts(Iterable<Map<String, dynamic>> rows) => List.unmodifiable(
    [for (final row in rows) ?toFixedCost(row)]..sort(
      (a, b) => a.name.toLowerCase() != b.name.toLowerCase()
          ? a.name.toLowerCase().compareTo(b.name.toLowerCase())
          : a.startsOn.compareTo(b.startsOn),
    ),
  );
}

class OnlineCostRepository implements CostRepository {
  OnlineCostRepository(this._db);

  final AppDatabase _db;

  @override
  Future<CostData> load() async {
    final client = _db.client;
    final cafe = _db.restaurantId;
    if (client == null || cafe == null) return _failed(ErrorCodes.notConfigured);
    try {
      final results = await Future.wait<dynamic>([
        client.from('cost_materials').select().eq('restaurant_id', cafe),
        client.from('cost_recipe_lines').select().eq('restaurant_id', cafe).order('created_at'),
        client.from('cost_purchases').select().eq('restaurant_id', cafe),
        client.from('cost_fixed_costs').select().eq('restaurant_id', cafe),
        client.from('cost_settings').select().eq('restaurant_id', cafe).maybeSingle(),
      ]);
      Iterable<Map<String, dynamic>> rows(Object? list) => (list as List).map((row) => Map<String, dynamic>.from(row as Map));
      final settings = results[4];
      return (
        materials: CostRows.materials(rows(results[0])),
        lines: CostRows.lines(rows(results[1])),
        purchases: CostRows.purchases(rows(results[2])),
        fixedCosts: CostRows.fixedCosts(rows(results[3])),
        settings: CostRows.toSettings(settings is Map ? Map<String, dynamic>.from(settings) : null),
        error: null,
      );
    } catch (error, stack) {
      reportError('load costs', error, stack);
      return _failed(_code(error));
    }
  }

  @override
  Future<String?> saveMaterial(CostMaterial material) =>
      _write('save material', (client, cafe) => client.from('cost_materials').upsert(CostRows.material(material, cafe)), units: true);

  @override
  Future<String?> deleteMaterial(String id) =>
      _write('delete material', (client, cafe) => client.from('cost_materials').delete().eq('id', id).eq('restaurant_id', cafe));

  @override
  Future<String?> saveLine(CostRecipeLine line) =>
      _write('save recipe line', (client, cafe) => client.from('cost_recipe_lines').upsert(CostRows.line(line, cafe)), units: true);

  @override
  Future<String?> deleteLine(String id) =>
      _write('delete recipe line', (client, cafe) => client.from('cost_recipe_lines').delete().eq('id', id).eq('restaurant_id', cafe));

  @override
  Future<String?> savePurchase(CostPurchase purchase) =>
      _write('save purchase', (client, cafe) => client.from('cost_purchases').upsert(CostRows.purchase(purchase, cafe)), units: true);

  @override
  Future<String?> deletePurchase(String id) =>
      _write('delete purchase', (client, cafe) => client.from('cost_purchases').delete().eq('id', id).eq('restaurant_id', cafe));

  @override
  Future<String?> saveFixedCosts(List<CostFixedCost> costs) => _write(
    'save monthly costs',
    (client, cafe) => client.from('cost_fixed_costs').upsert([for (final cost in costs) CostRows.fixedCost(cost, cafe)]),
  );

  @override
  Future<String?> deleteFixedCost(String id) =>
      _write('delete monthly cost', (client, cafe) => client.from('cost_fixed_costs').delete().eq('id', id).eq('restaurant_id', cafe));

  @override
  Future<String?> saveSettings(CostSettings settings) =>
      _write('save cost settings', (client, cafe) => client.from('cost_settings').upsert(CostRows.settings(settings, cafe)));

  Future<String?> _write(String what, Future<void> Function(SupabaseClient client, String cafe) run, {bool units = false}) async {
    final client = _db.client;
    final cafe = _db.restaurantId;
    if (client == null || cafe == null) return ErrorCodes.notConfigured;
    try {
      await run(client, cafe);
      return null;
    } catch (error, stack) {
      reportError(what, error, stack);
      return _code(error, units: units);
    }
  }

  static String _code(Object error, {bool units = false}) {
    if (error is PostgrestException && error.code == '23505') return CostRepository.duplicateName;
    if (units && error is PostgrestException && error.code == '23514') return CostRepository.unitInUse;
    return isNetworkError(error) ? ErrorCodes.network : ErrorCodes.failed;
  }
}

/// Offline: the same rules as the server's tables and triggers, checked here.
class LocalCostRepository implements CostRepository {
  LocalCostRepository(this._db, {DateTime Function()? today}) : _today = today ?? (() => tripoliDay(DateTime.now()));

  final AppDatabase _db;
  final DateTime Function() _today;

  static const _oldPurchaseKeys = ['pack_count', 'pack_size', 'pack_unit', 'total_paid'];

  @override
  Future<CostData> load() async {
    try {
      final rows = _db.readLocalCosts();
      if (_moveOldPurchases(rows)) _db.writeLocalCosts(rows);
      return (
        materials: CostRows.materials(rows.materials),
        lines: CostRows.lines(rows.lines),
        purchases: CostRows.purchases(rows.purchases),
        fixedCosts: CostRows.fixedCosts(rows.fixedCosts),
        settings: CostRows.toSettings(rows.settings),
        error: null,
      );
    } catch (error, stack) {
      reportError('load local costs', error, stack);
      return _failed(ErrorCodes.failed);
    }
  }

  /// A material saved by the first Cost Calculator kept its last purchase on its own row: it
  /// becomes a purchase dated today. True when anything moved.
  bool _moveOldPurchases(LocalCostRows rows) {
    var moved = false;
    for (final row in rows.materials) {
      if (!_oldPurchaseKeys.any(row.containsKey)) continue;
      final unit = CostUnit.fromKey(row['pack_unit'] as String?);
      final count = CostRows._num(row['pack_count']);
      final size = CostRows._num(row['pack_size']);
      final paid = CostRows._num(row['total_paid']);
      if (unit != null && count != null && size != null && paid != null) {
        rows.purchases.add(
          CostRows.purchase(
            CostPurchase(
              id: CostRepository.newId(),
              materialId: row['id'] as String,
              purchasedOn: _today(),
              packCount: count,
              packSize: size,
              packUnit: unit,
              totalPaid: paid,
            ),
            null,
          ),
        );
      }
      _oldPurchaseKeys.forEach(row.remove);
      moved = true;
    }
    return moved;
  }

  @override
  Future<String?> saveMaterial(CostMaterial material) => _write('save local material', (rows) {
    final name = material.name.trim().toLowerCase();
    if (name.isEmpty || name.length > 80) return ErrorCodes.failed;
    if (rows.materials.any((row) => row['id'] != material.id && (row['name'] as String? ?? '').trim().toLowerCase() == name)) {
      return CostRepository.duplicateName;
    }
    final before = rows.materials.where((row) => row['id'] == material.id).map(CostRows.toMaterial).firstOrNull;
    final used =
        rows.lines.any((row) => row['material_id'] == material.id) || rows.purchases.any((row) => row['material_id'] == material.id);
    if (before != null && used && !before.priceUnit.canConvertTo(material.priceUnit)) return CostRepository.unitInUse;
    _replace(rows.materials, CostRows.material(material, null));
    return null;
  });

  @override
  Future<String?> deleteMaterial(String id) => _write('delete local material', (rows) {
    rows.materials.removeWhere((row) => row['id'] == id);
    rows.lines.removeWhere((row) => row['material_id'] == id);
    rows.purchases.removeWhere((row) => row['material_id'] == id);
    return null;
  });

  @override
  Future<String?> saveLine(CostRecipeLine line) => _write('save local recipe line', (rows) {
    final material = _material(rows, line.materialId);
    if (material == null || !line.unit.canConvertTo(material.priceUnit)) return CostRepository.unitInUse;
    if (!CostRecipeLine.amountsInOrder(amount: line.amount, low: line.low, high: line.high)) return ErrorCodes.failed;
    if (rows.lines.any((row) => row['id'] != line.id && row['menu_item_id'] == line.menuItemId && row['material_id'] == line.materialId)) {
      return ErrorCodes.failed;
    }
    _replace(rows.lines, CostRows.line(line, null));
    return null;
  });

  @override
  Future<String?> deleteLine(String id) => _write('delete local recipe line', (rows) {
    rows.lines.removeWhere((row) => row['id'] == id);
    return null;
  });

  @override
  Future<String?> savePurchase(CostPurchase purchase) => _write('save local purchase', (rows) {
    final material = _material(rows, purchase.materialId);
    if (material == null || !purchase.packUnit.canConvertTo(material.priceUnit)) return CostRepository.unitInUse;
    if (!purchase.isValid) return ErrorCodes.failed;
    _replace(rows.purchases, CostRows.purchase(purchase, null));
    return null;
  });

  @override
  Future<String?> deletePurchase(String id) => _write('delete local purchase', (rows) {
    rows.purchases.removeWhere((row) => row['id'] == id);
    return null;
  });

  @override
  Future<String?> saveFixedCosts(List<CostFixedCost> costs) => _write('save local monthly costs', (rows) {
    for (final cost in costs) {
      final name = cost.name.trim();
      final ends = cost.endsOn;
      final bad =
          name.isEmpty ||
          name.length > 80 ||
          cost.monthlyAmount < 0 ||
          !cost.monthlyAmount.isFinite ||
          (ends != null && monthOf(ends).isBefore(monthOf(cost.startsOn)));
      if (bad) return ErrorCodes.failed;
    }
    for (final cost in costs) {
      _replace(rows.fixedCosts, CostRows.fixedCost(cost, null));
    }
    return null;
  });

  @override
  Future<String?> deleteFixedCost(String id) => _write('delete local monthly cost', (rows) {
    rows.fixedCosts.removeWhere((row) => row['id'] == id);
    return null;
  });

  @override
  Future<String?> saveSettings(CostSettings settings) => _write('save local cost settings', (rows) {
    rows.settings = CostRows.settings(settings, null);
    return null;
  });

  static CostMaterial? _material(LocalCostRows rows, String id) =>
      rows.materials.where((row) => row['id'] == id).map(CostRows.toMaterial).firstOrNull;

  static void _replace(List<Map<String, dynamic>> rows, Map<String, dynamic> row) {
    final at = rows.indexWhere((item) => item['id'] == row['id']);
    if (at < 0) {
      rows.add(row);
    } else {
      rows[at] = row;
    }
  }

  /// Runs [change] on copies of the rows and saves them only when it returns no error.
  Future<String?> _write(String what, String? Function(LocalCostRows rows) change) async {
    if (!_db.isLocal) return ErrorCodes.notConfigured;
    try {
      final rows = _db.readLocalCosts();
      _moveOldPurchases(rows);
      final error = change(rows);
      if (error != null) return error;
      _db.writeLocalCosts(rows);
      return null;
    } catch (error, stack) {
      reportError(what, error, stack);
      return ErrorCodes.failed;
    }
  }
}
