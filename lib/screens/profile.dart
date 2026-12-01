import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Profile & settings (web /app/profile): photo, personal details, language, signed-in devices.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final s = Session.instance;
  final _name = TextEditingController();
  final _email = TextEditingController();
  String? _busy;
  List<Map<String, dynamic>>? _sessions;

  @override
  void initState() {
    super.initState();
    _reset();
    _loadSessions();
  }

  void _reset() {
    _name.text = '${s.user?['name'] ?? ''}';
    _email.text = '${s.user?['email'] ?? ''}';
  }

  bool get _dirty => _name.text.trim() != '${s.user?['name'] ?? ''}' || _email.text.trim() != '${s.user?['email'] ?? ''}';

  Future<void> _loadSessions() async {
    try {
      final r = await s.api.get('auth/sessions');
      if (mounted) setState(() => _sessions = (r['sessions'] as List? ?? []).whereType<Map>().map((m) => m.cast<String, dynamic>()).toList());
    } catch (_) {}
  }

  Future<void> _run(String key, Future<void> Function() fn) async {
    setState(() => _busy = key);
    try {
      await fn();
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _save() => _run('details', () async {
    final r = await s.api.patch('auth/me', {'name': _name.text.trim(), 'email': _email.text.trim().isEmpty ? null : _email.text.trim()});
    s.setUser(r['user'] as Map<String, dynamic>);
    _reset();
    if (mounted) toast(context, t('Profile saved'));
  });

  Future<void> _photo() async {
    final hasPhoto = s.user?['avatar_url'] != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(t('Take photo')), onTap: () => Navigator.pop(c, 'camera')),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t('Choose from gallery')),
              onTap: () => Navigator.pop(c, 'gallery'),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: Kz.bad),
                title: Text(t('Remove photo'), style: const TextStyle(color: Kz.bad)),
                onTap: () => Navigator.pop(c, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null) return;
    if (choice == 'remove') {
      return _run('photo', () async => s.setUser((await s.api.delete('auth/me/avatar'))['user'] as Map<String, dynamic>));
    }
    final file = await ImagePicker().pickImage(
      source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (file == null) return;
    await _run('photo', () async {
      final r = await s.api.upload('auth/me/avatar', field: 'avatar', file: File(file.path));
      s.setUser(r['user'] as Map<String, dynamic>);
    });
  }

  Future<void> _revoke(Object id) => _run('session', () async {
    await s.api.delete('auth/sessions/$id');
    await _loadSessions();
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final u = s.user ?? {};
        final p = s.profile;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          children: [
            // identity header
            KzCard(
              edge: true,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _busy == 'photo' ? null : _photo,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: Kz.brand100, spreadRadius: 4)],
                          ),
                          child: Avatar(name: '${u['name'] ?? ''}', url: mediaUrl(u['avatar_url']), size: 72),
                        ),
                        if (_busy == 'photo') const Positioned.fill(child: CircularProgressIndicator(strokeWidth: 3)),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Kz.yellow,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(Icons.photo_camera_rounded, size: 15, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${u['name'] ?? ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Kz.ink),
                        ),
                        Text(t('Customer'), style: const TextStyle(color: Kz.muted)),
                        const SizedBox(height: 2),
                        Text(
                          [
                            '${u['phone'] ?? ''}',
                            if (u['last_login_at'] != null) '${t('Last sign-in')} ${date(u['last_login_at'], 'd MMM y, HH:mm')}',
                          ].join(' · '),
                          style: const TextStyle(fontSize: 12, color: Kz.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // personal details
            KzCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t('Personal details'), style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 14),
                  Field(
                    label: t('Full name'),
                    child: TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Field(
                    label: t('Email'),
                    child: TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Field(
                    label: t('Phone number'),
                    hint: t('Your phone number is how you sign in, so it can’t be changed here.'),
                    child: TextField(
                      controller: TextEditingController(text: '${u['phone'] ?? ''}'),
                      readOnly: true,
                      enabled: false,
                      decoration: const InputDecoration(fillColor: Kz.brand50),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Kz.brand50, borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      children: [
                        Expanded(child: _kv(t('NIDA name'), '${p['nida_name'] ?? '—'}')),
                        Expanded(child: _kv(t('NIDA number'), '${p['nida_number'] ?? '—'}', mono: true)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: _busy == 'details' || !_dirty || _name.text.trim().isEmpty ? null : _save,
                      child: Text(t(_busy == 'details' ? 'Saving…' : 'Save changes')),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // preferences
            KzCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t('Preferences'), style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 14),
                  FieldLabel(t('Language')),
                  const LanguagePicker(),
                  const SizedBox(height: 10),
                  Text(
                    t('Your language is saved to your account and used for SMS and email too.'),
                    style: const TextStyle(fontSize: 12, color: Kz.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // devices
            if (_sessions != null && _sessions!.isNotEmpty) ...[
              KzCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(t('Signed-in devices'), style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    for (final d in _sessions!)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          '${d['device']}'.contains('Android') || '${d['device']}'.contains('app')
                              ? Icons.phone_android_rounded
                              : Icons.computer_rounded,
                          color: Kz.blue,
                        ),
                        title: Text(
                          '${d['device']}',
                          style: const TextStyle(fontWeight: FontWeight.w800, color: Kz.ink, fontSize: 14),
                        ),
                        subtitle: Text(
                          d['current'] == true ? t('This device') : date(d['last_used_at'] ?? d['created_at'], 'd MMM y, HH:mm'),
                          style: TextStyle(color: d['current'] == true ? Kz.ok : Kz.muted, fontWeight: d['current'] == true ? FontWeight.w800 : null),
                        ),
                        trailing: d['current'] == true
                            ? null
                            : IconButton(
                                tooltip: t('Sign out'),
                                icon: const Icon(Icons.logout_rounded, color: Kz.bad),
                                onPressed: _busy == 'session' ? null : () => _revoke(d['id'] as Object),
                              ),
                      ),
                    if (_sessions!.where((d) => d['current'] != true).length > 1)
                      TextButton(onPressed: _busy == 'session' ? null : () => _revoke('others'), child: Text(t('Sign out other devices'))),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            OutlinedButton.icon(
              style: Kz.dangerGhost(),
              icon: const Icon(Icons.logout_rounded),
              label: Text(t('Sign out')),
              onPressed: () => s.signOut(),
            ),
          ],
        );
      },
    );
  }

  Widget _kv(String k, String v, {bool mono = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(k, style: const TextStyle(fontSize: 12, color: Kz.muted)),
      Text(
        v,
        style: TextStyle(fontWeight: FontWeight.w800, color: Kz.ink, fontFamily: mono ? 'monospace' : null),
      ),
    ],
  );
}
