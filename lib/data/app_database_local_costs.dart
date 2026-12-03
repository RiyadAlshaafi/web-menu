part of 'app_database.dart';

/// Offline mode: the Cost Calculator's materials and recipe lines, kept in this PC's local
/// database as two documents of rows shaped like the server's `cost_materials` and
/// `cost_recipe_lines`.
extension AppDatabaseLocalCosts on AppDatabase {
  static const _materialsDoc = 'costMaterials';
  static const _linesDoc = 'costRecipeLines';

  List<Map<String, dynamic>> _costRows(String doc) => [
        for (final row in (_localStore!.readDoc(doc) as List? ?? const []))
          if (row is Map) Map<String, dynamic>.from(row),
      ];

  List<Map<String, dynamic>> get localCostMaterials => _costRows(_materialsDoc);
  List<Map<String, dynamic>> get localCostLines => _costRows(_linesDoc);

  /// Saves both lists in one transaction, so a crash never leaves a line without its material.
  void writeLocalCosts({required List<Map<String, dynamic>> materials, required List<Map<String, dynamic>> lines}) {
    _localStore!.transaction(() {
      _localStore!.writeDoc(_materialsDoc, materials);
      _localStore!.writeDoc(_linesDoc, lines);
    });
  }
}
