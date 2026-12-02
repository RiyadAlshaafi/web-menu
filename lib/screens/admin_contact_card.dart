import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/report_error.dart';
import '../l10n/l10n_ext.dart';
import '../state/cafe_store.dart';
import '../widgets/tawla_ui.dart';

/// One contact box: its key in the contact_info column, its label, and its keyboard.
typedef _ContactField = ({String key, String Function(AppLocalizations) label, TextInputType keyboard, bool social});

final List<_ContactField> _fields = [
  (key: 'phone', label: (l) => l.contactPhone, keyboard: TextInputType.phone, social: false),
  (key: 'whatsapp', label: (l) => l.contactWhatsapp, keyboard: TextInputType.phone, social: false),
  (key: 'address', label: (l) => l.contactAddress, keyboard: TextInputType.streetAddress, social: false),
  (key: 'map_url', label: (l) => l.contactMapUrl, keyboard: TextInputType.url, social: false),
  (key: 'instagram', label: (l) => l.contactInstagram, keyboard: TextInputType.url, social: true),
  (key: 'facebook', label: (l) => l.contactFacebook, keyboard: TextInputType.url, social: true),
  (key: 'tiktok', label: (l) => l.contactTiktok, keyboard: TextInputType.url, social: true),
  (key: 'snapchat', label: (l) => l.contactSnapchat, keyboard: TextInputType.url, social: true),
];

/// Phone, address, map link and social accounts shown at the bottom of the guest QR menu.
class ContactInfoCard extends StatefulWidget {
  const ContactInfoCard({super.key});

  @override
  State<ContactInfoCard> createState() => _ContactInfoCardState();
}

class _ContactInfoCardState extends State<ContactInfoCard> {
  late final Map<String, TextEditingController> _controllers;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final saved = context.read<CafeStore>().contactInfo;
    _controllers = {for (final field in _fields) field.key: TextEditingController(text: saved[field.key] ?? '')};
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save(CafeStore store) async {
    final l10n = context.l10n;
    setState(() => _saving = true);
    String message;
    try {
      await store.saveContactInfo({for (final MapEntry(:key, :value) in _controllers.entries) key: value.text});
      message = l10n.contactSaved;
    } on Exception catch (error, stackTrace) {
      reportError('contact info', error, stackTrace);
      message = l10n.contactSaveFailed;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<CafeStore>();
    final l10n = context.l10n;
    return TawlaPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PanelTitle(l10n.contactInfoTitle, size: 18),
          const SizedBox(height: 4),
          Text(l10n.contactInfoHint, style: const TextStyle(color: TawlaTokens.muted, fontSize: 12)),
          const SizedBox(height: 14),
          for (final field in _fields) ...[
            LabeledField(
              label: field.label(l10n),
              child: TextField(
                controller: _controllers[field.key],
                keyboardType: field.keyboard,
                maxLength: 300,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: field.social ? l10n.contactSocialHint : null,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: NavyButton(
              label: l10n.contactSave,
              height: 44,
              onPressed: _saving ? null : () => _save(store),
            ),
          ),
        ],
      ),
    );
  }
}
