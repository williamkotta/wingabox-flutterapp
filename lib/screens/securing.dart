import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Web /app/securing (WingaBox step 9, after signing): WINGABOX on the TRA title, the insurer names
/// WINGABOX beneficiary, a GPS tracker is fitted. Cash is released only when all three are confirmed.
class SecuringScreen extends StatefulWidget {
  const SecuringScreen({super.key});

  @override
  State<SecuringScreen> createState() => _SecuringScreenState();
}

class _SecuringScreenState extends State<SecuringScreen> {
  final s = Session.instance;
  final _picker = ImagePicker();
  String? _uploading;

  static const _insuranceDocs = [
    ('insurance_policy', 'Insurance policy', 'Upload insurance policy'),
    ('insurance_endorsement', 'Insurer endorsement letter', 'Upload insurer endorsement letter'),
  ];

  Map<String, dynamic>? get a => s.application;

  Map<String, dynamic>? _doc(String type) =>
      (a?['documents'] as List?)?.whereType<Map>().map((m) => m.cast<String, dynamic>()).where((d) => d['type'] == type).firstOrNull;

  Future<void> _upload(String type, String title) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(t(title), style: const TextStyle(fontWeight: FontWeight.w900))),
            ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(t('Take a photo')), onTap: () => Navigator.pop(ctx, ImageSource.camera)),
            ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text(t('Choose from gallery')), onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
          ],
        ),
      ),
    );
    if (source == null) return;
    final file = await _picker.pickImage(source: source, imageQuality: 85, maxWidth: 2400);
    if (file == null) return;
    setState(() => _uploading = type);
    try {
      final r = await s.api.upload('me/applications/${a!['id']}/documents', field: 'file', file: File(file.path), fields: {'type': type});
      s.setApplication(r['application'] as Map<String, dynamic>);
      if (mounted) toast(context, t('Uploaded. The WingaBox document team will check it.'));
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: kzAppBar(title: Text(t('Securing your car'))),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final app = a;
          final contract = app?['contract'] as Map<String, dynamic>?;
          if (app == null || contract?['signed_at'] == null) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                KzCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('This starts after you agree the amount and sign.'), style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink)),
                      const SizedBox(height: 4),
                      Text(t('Nothing changes on your car before you commit.')),
                    ],
                  ),
                ),
              ],
            );
          }
          final locks = (app['locks'] as Map?)?.cast<String, dynamic>() ?? {};
          final done = ['title', 'insurance', 'gps'].where((k) => locks[k] == true).length;
          return RefreshIndicator(
            onRefresh: () => s.refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Notice(
                  tone: Tone.ok,
                  icon: Icons.verified_rounded,
                  child: Text(
                    '${t('Contract signed')} · ${date(contract!['signed_at'], 'd MMM, HH:mm')}\n${t('You agreed: receive {net}', {'net': tzs(contract['net_amount'])})}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 12),
                KzCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('🛡️ ${t('Why WingaBox is added')}', style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink)),
                      const SizedBox(height: 4),
                      Text(t('If the car is stolen or written off, the insurer pays WINGABOX to clear your loan. Any amount left is paid to you.')),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _lock(1, locks['title'] == true, '1 · Title (TRA)', 'Hand over your vehicle e-card to WingaBox; TRA then adds WINGABOX on the title.', 'WINGABOX added on TRA.'),
                _lock(
                  2,
                  locks['insurance'] == true,
                  '2 · Insurance beneficiary',
                  'Upload your policy and ask your insurer to endorse WINGABOX as beneficiary.',
                  'Your insurer names WINGABOX beneficiary.',
                  actions: locks['insurance'] == true
                      ? null
                      : [
                          for (final (type, label, action) in _insuranceDocs)
                            OutlinedButton.icon(
                              onPressed: _uploading == null ? () => _upload(type, label) : null,
                              icon: Icon(_doc(type) != null ? Icons.check_circle_rounded : Icons.upload_file_rounded, size: 18),
                              label: Text(
                                _uploading == type
                                    ? t('Uploading…')
                                    : _doc(type) != null
                                    ? t('{doc}: replace', {'doc': t(label)})
                                    : t(action),
                              ),
                            ),
                        ],
                ),
                _lock(3, locks['gps'] == true, '3 · GPS tracker', 'A WingaBox installer will call you to fit the tracker (about 30 minutes).', 'GPS tracker fitted and live.'),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(gradient: Kz.headerGradient, borderRadius: BorderRadius.circular(18)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(t('Before cash is released'), style: const TextStyle(color: Kz.brand200, fontWeight: FontWeight.w800)),
                      Text('$done ${t('of 3 done')}', style: const TextStyle(color: Kz.yellow, fontSize: 30, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: LinearProgressIndicator(value: done / 3, minHeight: 7, color: Kz.yellow, backgroundColor: Colors.white24),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${t('Payout to')}: ${t(payoutChannels[app['payout_channel']] ?? '${app['payout_channel'] ?? ''}')} · ${app['payout_account'] ?? ''}',
                        style: const TextStyle(color: Colors.white),
                      ),
                      if (app['stage'] == 'active') ...[
                        const SizedBox(height: 10),
                        Text('✓ ${t('All locks are green. Your cash is on its way.')}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _lock(int n, bool done, String title, String todo, String doneText, {List<Widget>? actions}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: KzCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: done ? Kz.ok : Kz.sun100, borderRadius: BorderRadius.circular(12)),
            child: Text(done ? '✓' : '$n', style: TextStyle(fontWeight: FontWeight.w900, color: done ? Colors.white : Kz.sun500, fontSize: 16)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t(title), style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink)),
                const SizedBox(height: 2),
                Text(t(done ? doneText : todo)),
                if (actions != null) ...[const SizedBox(height: 10), Wrap(spacing: 8, runSpacing: 8, children: actions)],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
