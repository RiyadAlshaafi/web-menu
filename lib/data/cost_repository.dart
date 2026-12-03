import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/cost_calc.dart';
import '../core/report_error.dart';
import '../offline/offline_sync.dart' show isNetworkError;
import 'app_database.dart';
import 'error_codes.dart';

/// Owner-only materials and recipe lines on the café's server. Row security lets only the
/// café's signed-in owner read or write them. Ids come from the app and every write is an
/// upsert on that id, so a retried save never makes a second row.
class CostRepository {
  CostRepository(this._db);

  final AppDatabase _db;

  SupabaseClient? get _client => _db.client;
  String? get _cafeId => _db.restaurantId;

  /// Online and signed in as the owner of a café.
  bool get available => !_db.isLocal && _client != null && _cafeId != null;

  /// A material name this café already uses.
  static const duplicateName = 'cost_duplicate_name';

  static String newId() => Secrets.id();

  Future<({List<CostMaterial> materials, List<CostRecipeLine> lines, String? error})> load() async {
    final client = _client;
    final cafe = _cafeId;
    if (_db.isLocal || client == null || cafe == null) {
      return (materials: const <CostMaterial>[], lines: const <CostRecipeLine>[], error: ErrorCodes.notConfigured);
    }
    try {
      final results = await Future.wait([
        client.from('cost_materials').select().eq('restaurant_id', cafe).order('name'),
        client.from('cost_recipe_lines').select().eq('restaurant_id', cafe).order('created_at'),
      ]);
      final materials = [
        for (final row in results[0]) ?_material(Map<String, dynamic>.from(row as Map)),
      ];
      final lines = [
        for (final row in results[1]) ?_line(Map<String, dynamic>.from(row as Map)),
      ];
      return (materials: List<CostMaterial>.unmodifiable(materials), lines: List<CostRecipeLine>.unmodifiable(lines), error: null);
    } catch (error, stack) {
      reportError('load costs', error, stack);
      return (materials: const <CostMaterial>[], lines: const <CostRecipeLine>[], error: _code(error));
    }
  }

  Future<String?> saveMaterial(CostMaterial material) => _write('save material', (client, cafe) {
        final purchase = material.purchase;
        return client.from('cost_materials').upsert({
          'id': material.id,
          'restaurant_id': cafe,
          'name': material.name.trim(),
          'price_unit': material.priceUnit.key,
          'pack_count': purchase?.packCount,
          'pack_size': purchase?.packSize,
          'pack_unit': purchase?.packUnit.key,
          'total_paid': purchase?.totalPaid,
        });
      });

  Future<String?> deleteMaterial(String id) =>
      _write('delete material', (client, cafe) => client.from('cost_materials').delete().eq('id', id).eq('restaurant_id', cafe));

  Future<String?> saveLine(CostRecipeLine line) => _write('save recipe line', (client, cafe) {
        return client.from('cost_recipe_lines').upsert({
          'id': line.id,
          'restaurant_id': cafe,
          'menu_item_id': line.menuItemId,
          'material_id': line.materialId,
          'unit': line.unit.key,
          'amount': line.amount,
          'amount_low': line.low,
          'amount_high': line.high,
        });
      });

  Future<String?> deleteLine(String id) =>
      _write('delete recipe line', (client, cafe) => client.from('cost_recipe_lines').delete().eq('id', id).eq('restaurant_id', cafe));

  Future<String?> _write(String what, Future<void> Function(SupabaseClient client, String cafe) run) async {
    final client = _client;
    final cafe = _cafeId;
    if (_db.isLocal || client == null || cafe == null) return ErrorCodes.notConfigured;
    try {
      await run(client, cafe);
      return null;
    } catch (error, stack) {
      reportError(what, error, stack);
      return _code(error);
    }
  }

  static String _code(Object error) {
    if (error is PostgrestException && error.code == '23505') return duplicateName;
    return isNetworkError(error) ? ErrorCodes.network : ErrorCodes.failed;
  }

  static double? _num(Object? value) => value is num ? value.toDouble() : (value is String ? double.tryParse(value) : null);

  static CostMaterial? _material(Map<String, dynamic> row) {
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

  static CostRecipeLine? _line(Map<String, dynamic> row) {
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
}
