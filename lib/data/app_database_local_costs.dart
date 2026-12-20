part of 'app_database.dart';

/// Offline mode: the Cost Calculator's rows, kept in this PC's local database as documents of
/// rows shaped like the server's cost tables.
class LocalCostRows {
  LocalCostRows({
    required this.materials,
    required this.lines,
    required this.purchases,
    required this.fixedCosts,
    required this.settings,
  });

  final List<Map<String, dynamic>> materials;
  final List<Map<String, dynamic>> lines;
  final List<Map<String, dynamic>> purchases;
  final List<Map<String, dynamic>> fixedCosts;

  /// The cost_settings row; null when never saved.
  Map<String, dynamic>? settings;

  /// Stock moves to add when these rows are saved (stock moves are kept one row each).
  final List<Map<String, dynamic>> newMoves = [];

  /// Materials whose stock moves go when these rows are saved (the material was deleted).
  final Set<String> droppedMoveMaterials = {};
}

extension AppDatabaseLocalCosts on AppDatabase {
  static const _materialsDoc = 'costMaterials';
  static const _linesDoc = 'costRecipeLines';
  static const _purchasesDoc = 'costPurchases';
  static const _fixedDoc = 'costFixedCosts';
  static const _settingsDoc = 'costSettings';

  /// Stock moves, one row each: a busy year makes many.
  static const _movesKind = 'costStockMoves';

  List<Map<String, dynamic>> _costRows(String doc) => [
        for (final row in (_localStore!.readDoc(doc) as List? ?? const []))
          if (row is Map) Map<String, dynamic>.from(row),
      ];

  /// Copies of every cost row saved on this PC.
  LocalCostRows readLocalCosts() {
    final settings = _localStore!.readDoc(_settingsDoc);
    return LocalCostRows(
      materials: _costRows(_materialsDoc),
      lines: _costRows(_linesDoc),
      purchases: _costRows(_purchasesDoc),
      fixedCosts: _costRows(_fixedDoc),
      settings: settings is Map ? Map<String, dynamic>.from(settings) : null,
    );
  }

  /// Saves every list in one transaction, so a crash never leaves a line or purchase without its
  /// material.
  void writeLocalCosts(LocalCostRows rows) {
    _localStore!.transaction(() {
      _localStore!.writeDoc(_materialsDoc, rows.materials);
      _localStore!.writeDoc(_linesDoc, rows.lines);
      _localStore!.writeDoc(_purchasesDoc, rows.purchases);
      _localStore!.writeDoc(_fixedDoc, rows.fixedCosts);
      _localStore!.writeDoc(_settingsDoc, rows.settings);
      if (rows.newMoves.isNotEmpty) _localStore!.putRecords(_movesKind, rows.newMoves);
      if (rows.droppedMoveMaterials.isNotEmpty) {
        for (final row in _localStore!.readRecords(_movesKind)) {
          if (rows.droppedMoveMaterials.contains(row['material_id'])) _localStore!.deleteRecord(_movesKind, row['id'] as String);
        }
      }
    });
  }

  /// Every stock move of one material saved on this PC.
  List<Map<String, dynamic>> readLocalStockMoves(String materialId) => [
        for (final row in _localStore!.readRecords(_movesKind))
          if (row['material_id'] == materialId) row,
      ];

  /// Takes the materials of the dishes in [lines] (a sale on this PC) out of their stock, like
  /// the server's take_material_stock trigger: recipe amount × qty × (1 + loss %) of each
  /// tracked material; stock may go below 0. Runs inside the sale's transaction.
  void _localTakeMaterials(List<OrderLine> lines) {
    final materials = _costRows(_materialsDoc);
    if (!materials.any((row) => row['stock_qty'] is num)) return;
    final recipe = CostRows.lines(_costRows(_linesDoc));
    final now = DateTime.now().toUtc();
    final moves = <Map<String, dynamic>>[];
    for (final line in lines) {
      if (line.qty <= 0 || line.menuItemId.isEmpty) continue;
      for (final recipeLine in recipe.where((item) => item.menuItemId == line.menuItemId)) {
        final at = materials.indexWhere((row) => row['id'] == recipeLine.materialId);
        final material = at < 0 ? null : CostRows.toMaterial(materials[at]);
        final stock = material?.stockQty;
        if (material == null || stock == null) continue;
        final used = materialUse(recipeLine, material, line.qty);
        if (used == null) continue;
        final after = clampStock(stock - used);
        materials[at] = {...materials[at], 'stock_qty': after};
        moves.add(
          CostRows.move(
            CostStockMove(
              id: Secrets.id(),
              materialId: material.id,
              kind: CostStockMoveKind.sale,
              change: -used,
              createdAt: now,
              stockAfter: after,
              orderLineId: line.id,
            ),
          ),
        );
      }
    }
    if (moves.isEmpty) return;
    _localStore!.writeDoc(_materialsDoc, materials);
    _localStore!.putRecords(_movesKind, moves);
  }
}
