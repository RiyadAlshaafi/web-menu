import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/cost_calc.dart';
import '../core/report_error.dart';
import '../offline/offline_sync.dart' show isNetworkError;
import 'app_database.dart';
import 'error_codes.dart';

typedef CostData = ({List<CostMaterial> materials, List<CostRecipeLine> lines, String? error});

/// The owner's materials and recipe lines. Online they live on the café's server (row security
/// lets only the café's signed-in owner read or write them); offline, in this PC's local database.
/// Ids come from the app and every save replaces the row with that id, so a retried save never
/// makes a second row.
abstract interface class CostRepository {
  /// The server for an online install, this PC's database for an offline one.
  factory CostRepository(AppDatabase db) => db.isLocal ? LocalCostRepository(db) : OnlineCostRepository(db);

  /// A material name this café already uses.
  static const duplicateName = 'cost_duplicate_name';

  /// A material used in a recipe can't switch between weight, volume and pieces.
  static const unitInUse = 'cost_unit_in_use';

  static String newId() => Secrets.id();

  Future<CostData> load();
  Future<String?> saveMaterial(CostMaterial material);
  Future<String?> deleteMaterial(String id);
  Future<String?> saveLine(CostRecipeLine line);
  Future<String?> deleteLine(String id);
}

/// Rows in the server's shape, used by both stores.
abstract final class CostRows {
  static Map<String, dynamic> material(CostMaterial material, String? cafeId) {
    final purchase = material.purchase;
    return {
      'id': material.id,
      'restaurant_id': ?cafeId,
      'name': material.name.trim(),
      'price_unit': material.priceUnit.key,
      'pack_count': purchase?.packCount,
      'pack_size': purchase?.packSize,
      'pack_unit': purchase?.packUnit.key,
      'total_paid': purchase?.totalPaid,
    };
  }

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

  static double? _num(Object? value) => value is num ? value.toDouble() : (value is String ? double.tryParse(value) : null);

  static CostMaterial? toMaterial(Map<String, dynamic> row) {
    final unit = CostUnit.fromKey(row['price_unit'] as String?);
    if (unit == null) return null;
    final count = _num(row['pack_count']);
    final size = _num(row['pack_size']);
    final packUnit = CostUnit.fromKey(row['pack_unit'] as String?);
    final paid = _num(row['total_paid']);
    return CostMaterial(
      id: row['id'] as String,
      name: (row['name'] as String?) ?? '',
      priceUnit: unit,
      purchase: count == null || size == null || packUnit == null || paid == null
          ? null
          : CostPurchase(packCount: count, packSize: size, packUnit: packUnit, totalPaid: paid),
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

  static List<CostMaterial> materials(Iterable<Map<String, dynamic>> rows) {
    final list = [for (final row in rows) ?toMaterial(row)]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return List.unmodifiable(list);
  }

  static List<CostRecipeLine> lines(Iterable<Map<String, dynamic>> rows) =>
      List.unmodifiable([for (final row in rows) ?toLine(row)]);
}

class OnlineCostRepository implements CostRepository {
  OnlineCostRepository(this._db);

  final AppDatabase _db;

  @override
  Future<CostData> load() async {
    final client = _db.client;
    final cafe = _db.restaurantId;
    if (client == null || cafe == null) {
      return (materials: const <CostMaterial>[], lines: const <CostRecipeLine>[], error: ErrorCodes.notConfigured);
    }
    try {
      final results = await Future.wait([
        client.from('cost_materials').select().eq('restaurant_id', cafe),
        client.from('cost_recipe_lines').select().eq('restaurant_id', cafe).order('created_at'),
      ]);
      Iterable<Map<String, dynamic>> rows(List<dynamic> list) => list.map((row) => Map<String, dynamic>.from(row as Map));
      return (materials: CostRows.materials(rows(results[0])), lines: CostRows.lines(rows(results[1])), error: null);
    } catch (error, stack) {
      reportError('load costs', error, stack);
      return (materials: const <CostMaterial>[], lines: const <CostRecipeLine>[], error: _code(error));
    }
  }

  @override
  Future<String?> saveMaterial(CostMaterial material) =>
      _write('save material', (client, cafe) => client.from('cost_materials').upsert(CostRows.material(material, cafe)));

  @override
  Future<String?> deleteMaterial(String id) =>
      _write('delete material', (client, cafe) => client.from('cost_materials').delete().eq('id', id).eq('restaurant_id', cafe));

  @override
  Future<String?> saveLine(CostRecipeLine line) =>
      _write('save recipe line', (client, cafe) => client.from('cost_recipe_lines').upsert(CostRows.line(line, cafe)));

  @override
  Future<String?> deleteLine(String id) =>
      _write('delete recipe line', (client, cafe) => client.from('cost_recipe_lines').delete().eq('id', id).eq('restaurant_id', cafe));

  Future<String?> _write(String what, Future<void> Function(SupabaseClient client, String cafe) run) async {
    final client = _db.client;
    final cafe = _db.restaurantId;
    if (client == null || cafe == null) return ErrorCodes.notConfigured;
    try {
      await run(client, cafe);
      return null;
    } catch (error, stack) {
      reportError(what, error, stack);
      return _code(error);
    }
  }

  static String _code(Object error) {
    if (error is PostgrestException && error.code == '23505') return CostRepository.duplicateName;
    if (error is PostgrestException && error.code == '23514') return CostRepository.unitInUse;
    return isNetworkError(error) ? ErrorCodes.network : ErrorCodes.failed;
  }
}

/// Offline: the same rules as the server's tables and triggers, checked here.
class LocalCostRepository implements CostRepository {
  LocalCostRepository(this._db);

  final AppDatabase _db;

  @override
  Future<CostData> load() async {
    try {
      return (materials: CostRows.materials(_db.localCostMaterials), lines: CostRows.lines(_db.localCostLines), error: null);
    } catch (error, stack) {
      reportError('load local costs', error, stack);
      return (materials: const <CostMaterial>[], lines: const <CostRecipeLine>[], error: ErrorCodes.failed);
    }
  }

  @override
  Future<String?> saveMaterial(CostMaterial material) => _write('save local material', (materials, lines) {
        final name = material.name.trim().toLowerCase();
        if (name.isEmpty) return ErrorCodes.failed;
        if (materials.any((row) => row['id'] != material.id && (row['name'] as String? ?? '').trim().toLowerCase() == name)) {
          return CostRepository.duplicateName;
        }
        final purchase = material.purchase;
        if (purchase != null && (!purchase.isValid || !purchase.packUnit.canConvertTo(material.priceUnit))) return ErrorCodes.failed;
        final before = materials.where((row) => row['id'] == material.id).map(CostRows.toMaterial).firstOrNull;
        final used = lines.any((row) => row['material_id'] == material.id);
        if (before != null && used && !before.priceUnit.canConvertTo(material.priceUnit)) return CostRepository.unitInUse;
        _replace(materials, CostRows.material(material, null));
        return null;
      });

  @override
  Future<String?> deleteMaterial(String id) => _write('delete local material', (materials, lines) {
        materials.removeWhere((row) => row['id'] == id);
        lines.removeWhere((row) => row['material_id'] == id);
        return null;
      });

  @override
  Future<String?> saveLine(CostRecipeLine line) => _write('save local recipe line', (materials, lines) {
        final material = materials.where((row) => row['id'] == line.materialId).map(CostRows.toMaterial).firstOrNull;
        if (material == null || !line.unit.canConvertTo(material.priceUnit)) return CostRepository.unitInUse;
        if (!CostRecipeLine.amountsInOrder(amount: line.amount, low: line.low, high: line.high)) return ErrorCodes.failed;
        if (lines.any((row) => row['id'] != line.id && row['menu_item_id'] == line.menuItemId && row['material_id'] == line.materialId)) {
          return ErrorCodes.failed;
        }
        _replace(lines, CostRows.line(line, null));
        return null;
      });

  @override
  Future<String?> deleteLine(String id) => _write('delete local recipe line', (materials, lines) {
        lines.removeWhere((row) => row['id'] == id);
        return null;
      });

  static void _replace(List<Map<String, dynamic>> rows, Map<String, dynamic> row) {
    final at = rows.indexWhere((item) => item['id'] == row['id']);
    if (at < 0) {
      rows.add(row);
    } else {
      rows[at] = row;
    }
  }

  /// Runs [change] on copies of both lists and saves them only when it returns no error.
  Future<String?> _write(
    String what,
    String? Function(List<Map<String, dynamic>> materials, List<Map<String, dynamic>> lines) change,
  ) async {
    if (!_db.isLocal) return ErrorCodes.notConfigured;
    try {
      final materials = _db.localCostMaterials;
      final lines = _db.localCostLines;
      final error = change(materials, lines);
      if (error != null) return error;
      _db.writeLocalCosts(materials: materials, lines: lines);
      return null;
    } catch (error, stack) {
      reportError(what, error, stack);
      return ErrorCodes.failed;
    }
  }
}
