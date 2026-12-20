import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/report_error.dart';
import '../l10n/l10n_ext.dart';
import '../state/cafe_store.dart';
import '../theme/cafe_theme.dart';
import '../widgets/tawla_ui.dart';

/// Presto (the delivery app): the switch that shows the Presto section to the cashier, and the
/// percent Presto keeps of each sale. Shown when the setup ticked "Presto delivery". A sale keeps
/// the percent it was sold at, so changing it never changes old sales.
class PrestoCard extends StatefulWidget {
  const PrestoCard({super.key});

  /// Highest percent the admin may set; anything above is a typo.
  static const maxPercent = 50;

  @override
  State<PrestoCard> createState() => _PrestoCardState();
}

class _PrestoCardState extends State<PrestoCard> {
  late final TextEditingController _percent = TextEditingController(
    text: context.read<CafeStore>().prestoRate == 0 ? '' : context.read<CafeStore>().prestoPercentLabel,
  );
  late bool _on = context.read<CafeStore>().prestoEnabled;
  var _saving = false;

  @override
  void dispose() {
    _percent.dispose();
    super.dispose();
  }

  Future<void> _save(CafeStore store, {required bool on}) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final text = _percent.text.trim().replaceAll(',', '.');
    final percent = text.isEmpty ? 0.0 : double.tryParse(text);
    if (percent == null || percent < 0 || percent > PrestoCard.maxPercent) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.prestoInvalid('${PrestoCard.maxPercent}'))));
      return;
    }
    setState(() => _saving = true);
    String message;
    try {
      // restaurants.presto_rate keeps 4 decimals; save exactly that so till and server agree.
      final error = await store.setPresto(enabled: on, rate: (percent * 100).round() / 10000);
      if (error == null) {
        _on = on;
        message = l10n.prestoSaved;
      } else {
        message = l10n.prestoSaveFailed;
      }
    } on Exception catch (error, stackTrace) {
      reportError('presto settings', error, stackTrace);
      message = l10n.prestoSaveFailed;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<CafeStore>();
    final l10n = context.l10n;
    // Until the database has Presto (its update is not applied yet) nothing can be saved.
    final ready = store.prestoReady;
    return TawlaPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: PanelTitle(l10n.prestoTitle, size: 18)),
              Switch(
                value: _on,
                onChanged: _saving || !ready ? null : (value) => _save(store, on: value),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(ready ? l10n.prestoHint : l10n.prestoNotReady, style: const TextStyle(color: CafeColors.inkMuted, fontSize: 13)),
          const SizedBox(height: 14),
          Row(
            children: [
              SizedBox(
                width: 140,
                child: TextField(
                  controller: _percent,
                  enabled: ready && !_saving,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: InputDecoration(labelText: l10n.prestoPercent, suffixText: '%'),
                  onSubmitted: (_) => _save(store, on: _on),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: _saving || !ready ? null : () => _save(store, on: _on),
                style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
                child: Text(l10n.serviceChargeSave),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
