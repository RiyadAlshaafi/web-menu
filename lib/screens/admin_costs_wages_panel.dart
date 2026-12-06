import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/profit_report.dart';
import '../l10n/l10n_ext.dart';
import '../models/models.dart';
import '../state/cafe_store.dart';
import '../theme/cafe_theme.dart';
import '../widgets/tawla_ui.dart';
import 'admin_costs_screen.dart';

/// Monthly costs → "Wages in the Profit report": Automatic takes wages from the cashier's wage
/// expense type, Manual from the owner's wage monthly costs. Until the owner picks one, the
/// report works as it always has. Only the report reads this: the drawer, the cashier, receipts
/// and the wages ledger never change.
class CostsWagesPanel extends StatefulWidget {
  const CostsWagesPanel({super.key, required this.view, required this.categories});

  final CostsView view;

  /// The café's expense types, in their order.
  final List<ExpenseCategory> categories;

  @override
  State<CostsWagesPanel> createState() => _CostsWagesPanelState();
}

class _CostsWagesPanelState extends State<CostsWagesPanel> {
  /// The type picked before a source is chosen; once saved, the saved one wins.
  String? picked;
  bool saving = false;

  CostWageChoice? get saved => widget.view.data.settings.wages;

  Future<void> _save(CostWageSource source, String categoryId) async {
    final settings = widget.view.data.settings;
    setState(() => saving = true);
    await widget.view.run(
      (repo) => repo.saveSettings(
        settings.copyWith(
          // The types left out stay as they are, the default (cash withdrawals) included.
          excludedExpenseKeys: () => settings.excludedFor(widget.categories),
          wages: () => CostWageChoice(source: source, categoryId: categoryId),
        ),
      ),
    );
    if (mounted) setState(() => saving = false);
  }

  void _pickCategory(String? id) {
    if (id == null || saving) return;
    final choice = saved;
    if (choice == null) {
      setState(() => picked = id);
    } else if (id != choice.categoryId) {
      _save(choice.source, id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = context.watch<CafeStore>().locale;
    final choice = saved;
    final categoryId = choice?.categoryId ?? picked;
    final known = widget.categories.any((category) => category.id == categoryId);
    final canChoose = categoryId != null && !saving;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.costsWagesTitle,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: CafeColors.ink),
        ),
        const SizedBox(height: 6),
        Text(l10n.costsWagesHelp, style: const TextStyle(color: TawlaTokens.muted, fontSize: 14)),
        const SizedBox(height: 10),
        TawlaPanel(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey('wage-category-${known ? categoryId : ''}'),
                  initialValue: known ? categoryId : null,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.costsWagesCategory, isDense: true),
                  items: [
                    for (final category in widget.categories)
                      DropdownMenuItem(
                        value: category.id,
                        child: Text(category.label(locale), overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: saving ? null : _pickCategory,
                ),
                if (categoryId != null && !known) ...[
                  const SizedBox(height: 6),
                  Text(l10n.costsWagesCategoryGone, style: const TextStyle(color: CafeColors.alert, fontSize: 13)),
                ],
                const SizedBox(height: 6),
                RadioGroup<CostWageSource>(
                  groupValue: choice?.source,
                  onChanged: (source) {
                    if (source == null || categoryId == null || saving || source == choice?.source) return;
                    _save(source, categoryId);
                  },
                  child: Column(
                    children: [
                      RadioListTile<CostWageSource>(
                        key: const ValueKey('wage-source-automatic'),
                        value: CostWageSource.automatic,
                        enabled: canChoose,
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.costsWagesAutomatic),
                        subtitle: Text(l10n.costsWagesAutomaticHelp),
                      ),
                      RadioListTile<CostWageSource>(
                        key: const ValueKey('wage-source-manual'),
                        value: CostWageSource.manual,
                        enabled: canChoose,
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.costsWagesManual),
                        subtitle: Text(l10n.costsWagesManualHelp),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 6),
                  child: Text(
                    choice == null ? (categoryId == null ? l10n.costsWagesPickCategory : l10n.costsWagesNotChosen) : l10n.costsWagesRange,
                    style: const TextStyle(color: TawlaTokens.muted, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// "Automatic" / "Manual" in the app's language.
String wageSourceLabel(BuildContext context, CostWageSource source) => switch (source) {
  CostWageSource.automatic => context.l10n.costsWagesAutomatic,
  CostWageSource.manual => context.l10n.costsWagesManual,
};
