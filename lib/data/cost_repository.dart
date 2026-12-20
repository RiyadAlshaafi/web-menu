import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/cost_calc.dart';
import '../core/material_stock.dart';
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

  /// The owner counted [counted] of a material (in its unit): stock becomes that amount and the
  /// difference from what the app expected is kept. Null stops tracking the material's stock.
  Future<CostCountResult> countStock(String materialId, double? counted);

  /// The material's latest stock changes, newest first.
  Future<({List<CostStockMove> moves, String? error})> loadMoves(String materialId);
}

/// Rows in the server's shape, used by both stores.
abstract final class CostRows {
  static String day(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  static DateTime? _day(Object? value) {
    final parsed = value is String ? DateTime.tryParse(value) : null;
    return parsed == null ? null : costDay(parsed);
  }

  /// The stock amount is never sent: only purchases, sales and counts change it. [withStock]
  /// false leaves out the loss % and low mark too, for a server without material stock yet.
  static Map<String, dynamic> material(CostMaterial material, String? cafeId, {bool withStock = true}) => {
    'id': material.id,
    'restaurant_id': ?cafeId,
    'name': material.name.trim(),
    'price_unit': material.priceUnit.key,
    if (withStock) 'loss_percent': material.lossPercent,
    if (withStock) 'low_at': material.lowAt,
  };

  static Map<String, dynamic> move(CostStockMove move) => {
    'id': move.id,
    'material_id': move.materialId,
    'kind': move.kind.key,
    'change': move.change,
    'stock_after': move.stockAfter,
    'order_line_id': move.orderLineId,
    'purchase_id': move.purchaseId,
    'expected': move.expected,
    'counted': move.counted,
    'created_at': move.createdAt.toUtc().toIso8601String(),
  };

  static CostStockMove? toMove(Map<String, dynamic> row) {
    final kind = CostStockMoveKind.fromKey(row['kind']);
    final change = _num(row['change']);
    final at = row['created_at'] is String ? DateTime.tryParse(row['created_at'] as String) : null;
    if (kind == null || change == null || at == null) return null;
    return CostStockMove(
      id: row['id'] as String,
      materialId: row['material_id'] as String,
      kind: kind,
      change: change,
      createdAt: at,
      stockAfter: _num(row['stock_after']),
      orderLineId: row['order_line_id'] as String?,
      purchaseId: row['purchase_id'] as String?,
      expected: _num(row['expected']),
      counted: _num(row['counted']),
    );
  }

  /// Newest first.
  static List<CostStockMove> moves(Iterable<Map<String, dynamic>> rows) =>
      List.unmodifiable([for (final row in rows) ?toMove(row)]..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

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
    return CostMaterial(
      id: row['id'] as String,
      name: (row['name'] as String?) ?? '',
      priceUnit: unit,
      stockQty: _num(row['stock_qty']),
      lossPercent: _num(row['loss_percent']) ?? 0,
      lowAt: _num(row['low_at']),
    );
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

  /// Whether the server's materials have the loss % and low mark (20261220120000_material_stock).
  bool _stockColumns = false;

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
      final materialRows = rows(results[0]).toList();
      if (materialRows.any((row) => row.containsKey('loss_percent'))) _stockColumns = true;
      return (
        materials: CostRows.materials(materialRows),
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
  Future<String?> saveMaterial(CostMaterial material) {
    // A server without material stock yet still saves a material with no loss % or low mark.
    final withStock = _stockColumns || material.lossPercent != 0 || material.lowAt != null;
    return _write(
      'save material',
      (client, cafe) => client.from('cost_materials').upsert(CostRows.material(material, cafe, withStock: withStock)),
      units: true,
    );
  }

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

  @override
  Future<CostCountResult> countStock(String materialId, double? counted) async {
    final client = _db.client;
    if (client == null || _db.restaurantId == null) return (expected: null, difference: null, error: ErrorCodes.notConfigured);
    try {
      final result = await client.rpc('count_material_stock', params: {'p_material_id': materialId, 'p_counted': counted});
      final row = result is Map ? Map<String, dynamic>.from(result) : const <String, dynamic>{};
      if (row['ok'] != true) return (expected: null, difference: null, error: ErrorCodes.failed);
      return (expected: CostRows._num(row['expected']), difference: CostRows._num(row['difference']), error: null);
    } catch (error, stack) {
      reportError('count material stock', error, stack);
      return (expected: null, difference: null, error: _code(error));
    }
  }

  @override
  Future<({List<CostStockMove> moves, String? error})> loadMoves(String materialId) async {
    final client = _db.client;
    final cafe = _db.restaurantId;
    if (client == null || cafe == null) return (moves: const <CostStockMove>[], error: ErrorCodes.notConfigured);
    try {
      final rows = await client
          .from('cost_stock_moves')
          .select()
          .eq('restaurant_id', cafe)
          .eq('material_id', materialId)
          .order('created_at', ascending: false)
          .limit(LocalCostRepository.movesShown);
      return (moves: CostRows.moves(rows.map((row) => Map<String, dynamic>.from(row))), error: null);
    } catch (error, stack) {
      reportError('load stock moves', error, stack);
      return (moves: const <CostStockMove>[], error: _code(error));
    }
  }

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
  LocalCostRepository(this._db, {DateTime Function()? today, DateTime Function()? now})
      : _today = today ?? (() => tripoliDay(DateTime.now())),
        _now = now ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final DateTime Function() _today;
  final DateTime Function() _now;

  /// How many stock changes a material's history shows.
  static const movesShown = 200;

  /// Kept on a purchase row: what it added to the stock, and when it first did.
  static const _addedKey = 'stock_added';
  static const _addedAtKey = 'stock_added_at';

  /// Kept on a material row: when the owner last counted it.
  static const _countedAtKey = 'stock_counted_at';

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
    final low = material.lowAt;
    final badStock = !material.lossPercent.isFinite ||
        material.lossPercent < 0 ||
        material.lossPercent > 100 ||
        (low != null && (!low.isFinite || low < 0 || low > maxStockAmount));
    if (badStock) return ErrorCodes.failed;
    // The stock amount stays as it is (only purchases, sales and counts change it), in the new
    // unit when the owner switches kg ↔ g or L ↔ mL.
    final stock = before?.stockQty;
    final converted = stock == null || before == null ? null : before.priceUnit.convert(stock, material.priceUnit);
    final old = rows.materials.where((row) => row['id'] == material.id).firstOrNull;
    _replace(rows.materials, {
      ...CostRows.material(material, null),
      if (converted != null) 'stock_qty': clampStock(converted),
      if (old != null && old.containsKey(_countedAtKey)) _countedAtKey: old[_countedAtKey],
    });
    return null;
  });

  @override
  Future<String?> deleteMaterial(String id) => _write('delete local material', (rows) {
    rows.materials.removeWhere((row) => row['id'] == id);
    rows.lines.removeWhere((row) => row['material_id'] == id);
    rows.purchases.removeWhere((row) => row['material_id'] == id);
    rows.droppedMoveMaterials.add(id);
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
    _replace(rows.purchases, _purchaseStock(rows, purchase, material));
    return null;
  });

  @override
  Future<String?> deletePurchase(String id) => _write('delete local purchase', (rows) {
    final old = rows.purchases.where((row) => row['id'] == id).firstOrNull;
    if (old != null) _forgetPurchase(rows, old);
    rows.purchases.removeWhere((row) => row['id'] == id);
    return null;
  });

  /// The purchase's row, after adding what it received to a tracked material's stock, as the
  /// server's cost_purchase_stock trigger does: a new purchase adds it; a correction changes the
  /// stock by the difference, only when it was added and the owner has not counted since.
  Map<String, dynamic> _purchaseStock(LocalCostRows rows, CostPurchase purchase, CostMaterial material) {
    final row = CostRows.purchase(purchase, null);
    var old = rows.purchases.where((item) => item['id'] == purchase.id).firstOrNull;
    if (old != null && old['material_id'] != purchase.materialId) {
      _forgetPurchase(rows, old);
      old = null;
    }
    final added = CostRows._num(old?[_addedKey]);
    final addedAt = _time(old?[_addedAtKey]);
    if (old != null) {
      if (added != null) row[_addedKey] = added;
      if (addedAt != null) row[_addedAtKey] = addedAt.toIso8601String();
    }
    final stock = material.stockQty;
    final target = purchaseReceived(purchase, material.priceUnit);
    if (stock == null || target == null) return row;
    if (old != null && (added == null || addedAt == null || _countedSince(rows, material.id, addedAt))) return row;
    final delta = roundStock(target - (added ?? 0));
    row[_addedKey] = target;
    row[_addedAtKey] = (addedAt ?? _now()).toIso8601String();
    if (delta != 0) _moveStock(rows, material.id, CostStockMoveKind.purchase, delta, purchaseId: purchase.id);
    return row;
  }

  /// Takes back what the purchase [old] added to its material's stock, unless counted since.
  void _forgetPurchase(LocalCostRows rows, Map<String, dynamic> old) {
    final added = CostRows._num(old[_addedKey]);
    final addedAt = _time(old[_addedAtKey]);
    final materialId = old['material_id'] as String?;
    if (added == null || added == 0 || addedAt == null || materialId == null) return;
    final material = _material(rows, materialId);
    if (material?.stockQty == null || _countedSince(rows, materialId, addedAt)) return;
    _moveStock(rows, materialId, CostStockMoveKind.purchase, -added, purchaseId: old['id'] as String?);
  }

  static DateTime? _time(Object? value) => value is String ? DateTime.tryParse(value) : null;

  static bool _countedSince(LocalCostRows rows, String materialId, DateTime since) {
    final row = rows.materials.where((item) => item['id'] == materialId).firstOrNull;
    final counted = _time(row?[_countedAtKey]);
    return counted != null && counted.isAfter(since);
  }

  /// Changes a tracked material's stock by [change] and keeps the move.
  void _moveStock(LocalCostRows rows, String materialId, CostStockMoveKind kind, double change, {String? purchaseId}) {
    final at = rows.materials.indexWhere((row) => row['id'] == materialId);
    final stock = at < 0 ? null : CostRows._num(rows.materials[at]['stock_qty']);
    if (stock == null) return;
    final after = clampStock(stock + change);
    rows.materials[at] = {...rows.materials[at], 'stock_qty': after};
    rows.newMoves.add(
      CostRows.move(
        CostStockMove(
          id: CostRepository.newId(),
          materialId: materialId,
          kind: kind,
          change: change,
          createdAt: _now(),
          stockAfter: after,
          purchaseId: purchaseId,
        ),
      ),
    );
  }

  @override
  Future<CostCountResult> countStock(String materialId, double? counted) async {
    if (counted != null && (!counted.isFinite || counted < 0 || counted > maxStockAmount)) {
      return (expected: null, difference: null, error: ErrorCodes.failed);
    }
    double? expected;
    final error = await _write('count local material', (rows) {
      final at = rows.materials.indexWhere((row) => row['id'] == materialId);
      if (at < 0) return ErrorCodes.failed;
      expected = CostRows._num(rows.materials[at]['stock_qty']);
      if (counted == null) {
        rows.materials[at] = {...rows.materials[at]}..remove('stock_qty');
        return null;
      }
      final amount = roundStock(counted);
      final now = _now();
      rows.materials[at] = {...rows.materials[at], 'stock_qty': amount, _countedAtKey: now.toIso8601String()};
      rows.newMoves.add(
        CostRows.move(
          CostStockMove(
            id: CostRepository.newId(),
            materialId: materialId,
            kind: CostStockMoveKind.count,
            change: roundStock(amount - (expected ?? 0)),
            createdAt: now,
            stockAfter: amount,
            expected: expected,
            counted: amount,
          ),
        ),
      );
      return null;
    });
    if (error != null) return (expected: null, difference: null, error: error);
    final was = expected;
    return (expected: was, difference: counted == null || was == null ? null : roundStock(roundStock(counted) - was), error: null);
  }

  @override
  Future<({List<CostStockMove> moves, String? error})> loadMoves(String materialId) async {
    if (!_db.isLocal) return (moves: const <CostStockMove>[], error: ErrorCodes.notConfigured);
    try {
      final moves = CostRows.moves(_db.readLocalStockMoves(materialId));
      return (moves: List<CostStockMove>.unmodifiable(moves.take(movesShown)), error: null);
    } catch (error, stack) {
      reportError('load local stock moves', error, stack);
      return (moves: const <CostStockMove>[], error: ErrorCodes.failed);
    }
  }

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
