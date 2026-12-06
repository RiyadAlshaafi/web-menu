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
}

extension AppDatabaseLocalCosts on AppDatabase {
  static const _materialsDoc = 'costMaterials';
  static const _linesDoc = 'costRecipeLines';
  static const _purchasesDoc = 'costPurchases';
  static const _fixedDoc = 'costFixedCosts';
  static const _settingsDoc = 'costSettings';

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
    });
  }
}
