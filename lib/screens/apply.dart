import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Flow phases 2–4: account type → NIDA & live selfie → income documents → vehicle card →
/// 11 live photos + engine video (camera only, gallery blocked) → submit to the value engine.
class ApplyScreen extends StatefulWidget {
  const ApplyScreen({super.key});

  @override
  State<ApplyScreen> createState() => _ApplyScreenState();
}

class _ApplyScreenState extends State<ApplyScreen> {
  final _picker = ImagePicker();
  final s = Session.instance;
  int _step = 0;
  bool _busy = false;
  String? _uploading;
  String _accountType = 'employee';

  final _amount = TextEditingController();
  final _nida = TextEditingController();
  final _nidaName = TextEditingController();
  final _employer = TextEditingController();
  final _company = TextEditingController();
  final _tin = TextEditingController();
  final _v = {
    for (final k in ['plate_number', 'make', 'model', 'year', 'engine_number', 'chassis_number', 'colour', 'mileage_km', 'owner_name', 'location'])
      k: TextEditingController(),
  };

  Map<String, dynamic>? get app => s.application;
  Map<String, dynamic> get shots => (s.product?['vehicle_shots'] as Map<String, dynamic>?) ?? {};
  Map<String, dynamic> get incomeDocs =>
      ((s.product?['income_documents'] as Map<String, dynamic>?)?[app?['account_type'] ?? _accountType] as Map<String, dynamic>?) ?? {};

  @override
  void initState() {
    super.initState();
    final p = s.profile;
    final a = app;
    if (a != null && ['closed', 'rejected'].contains(a['stage'])) s.setApplication(null);
    _accountType = '${app?['account_type'] ?? p['account_type'] ?? 'employee'}';
    _nida.text = '${p['nida_number'] ?? ''}';
    _nidaName.text = '${p['nida_name'] ?? s.user?['name'] ?? ''}';
    _employer.text = '${p['employer_name'] ?? ''}';
    _company.text = '${p['company_name'] ?? ''}';
    _tin.text = '${p['tin'] ?? ''}';
    final v = app?['vehicle'] as Map<String, dynamic>?;
    _v.forEach((k, c) => c.text = '${v?[k] ?? (k == 'owner_name' ? p['nida_name'] ?? '' : '')}');
    if (app != null) {
      _step = p['selfie_path'] == null || p['nida_number'] == null
          ? 1
          : !_incomeDone
          ? 2
          : v == null
          ? 3
          : _shotsDone < shots.length
          ? 4
          : 5;
    }
  }

  Map<String, dynamic>? _doc(String type) => (app?['documents'] as List?)?.cast<Map<String, dynamic>>().where((d) => d['type'] == type).firstOrNull;
  bool get _incomeDone => incomeDocs.keys.every((k) => _doc(k) != null);
  int get _shotsDone => shots.keys.where((k) => _doc(k) != null).length;

  Future<void> _run(Future<void> Function() fn) async {
    setState(() => _busy = true);
    try {
      await fn();
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Position?> _position() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)),
      );
    } catch (_) {
      return null;
    }
  }

  /// Live capture only — ImageSource.camera; the gallery is never offered for vehicle evidence.
  Future<void> _capture(String type, {bool video = false, bool front = false, bool allowGallery = false}) async {
    XFile? file;
    if (allowGallery) {
      final src = await showModalBottomSheet<ImageSource>(
        context: context,
        builder: (c) => SafeArea(
          child: Wrap(
            children: [
              ListTile(leading: const Icon(Icons.photo_camera), title: const Text('Camera'), onTap: () => Navigator.pop(c, ImageSource.camera)),
              ListTile(leading: const Icon(Icons.folder), title: const Text('File / gallery'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
            ],
          ),
        ),
      );
      if (src == null) return;
      file = await _picker.pickImage(source: src, imageQuality: 80);
    } else if (video) {
      file = await _picker.pickVideo(source: ImageSource.camera, maxDuration: const Duration(seconds: 30));
    } else {
      file = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        preferredCameraDevice: front ? CameraDevice.front : CameraDevice.rear,
      );
    }
    if (file == null) return;

    setState(() => _uploading = type);
    try {
      if (type == 'selfie') {
        final r = await s.api.upload('me/profile/selfie', field: 'selfie', file: File(file.path));
        s.setUser(r['user'] as Map<String, dynamic>);
      } else {
        final pos = await _position();
        final r = await s.api.upload(
          'me/applications/${app!['id']}/documents',
          field: 'file',
          file: File(file.path),
          fields: {
            'type': type,
            'captured_at': DateTime.now().toIso8601String(),
            if (pos != null) 'latitude': '${pos.latitude}',
            if (pos != null) 'longitude': '${pos.longitude}',
          },
        );
        s.setApplication(r['application'] as Map<String, dynamic>);
      }
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _saveType() => _run(() async {
    final amount = int.tryParse(_amount.text.replaceAll(RegExp(r'\D'), ''));
    final r = app == null
        ? await s.api.post('me/applications', {'account_type': _accountType, 'requested_amount': amount})
        : await s.api.patch('me/applications/${app!['id']}', {'requested_amount': amount});
    s.setApplication(r['application'] as Map<String, dynamic>);
    setState(() => _step = 1);
  });

  Future<void> _saveProfile() => _run(() async {
    final body = <String, dynamic>{
      'nida_number': _nida.text.trim(),
      'nida_name': _nidaName.text.trim(),
      if (_accountType == 'employee' && _employer.text.isNotEmpty) 'employer_name': _employer.text,
      if (_accountType == 'corporate' && _company.text.isNotEmpty) 'company_name': _company.text,
      if (_accountType != 'employee' && _tin.text.isNotEmpty) 'tin': _tin.text,
    };
    final r = await s.api.patch('me/profile', body);
    s.setUser(r['user'] as Map<String, dynamic>);
    if (s.profile['selfie_path'] == null) {
      if (mounted) toast(context, 'Please take your live selfie.', error: true);
      return;
    }
    setState(() => _step = 2);
  });

  Future<void> _saveVehicle() => _run(() async {
    final v = <String, dynamic>{for (final e in _v.entries) e.key: e.value.text.trim().isEmpty ? null : e.value.text.trim()};
    v['year'] = int.tryParse('${v['year']}');
    v['mileage_km'] = int.tryParse('${v['mileage_km']}');
    final r = await s.api.patch('me/applications/${app!['id']}', {'vehicle': v});
    s.setApplication(r['application'] as Map<String, dynamic>);
    setState(() => _step = 4);
  });

  Future<void> _submit() => _run(() async {
    final r = await s.api.post('me/applications/${app!['id']}/submit');
    s.setApplication(r['application'] as Map<String, dynamic>);
    if (!mounted) return;
    if (r['passed'] == true || r['resubmitted'] == true) {
      toast(context, r['resubmitted'] == true ? 'Resubmitted to your credit officer' : 'Pre-approved up to ${tzs(r['limit'])}');
      Navigator.pop(context);
    } else {
      setState(() {});
    }
  });

  @override
  Widget build(BuildContext context) {
    final editable = app == null || ['draft', 'info_requested'].contains(app!['stage']);
    const titles = ['Account type', 'NIDA & selfie', 'Income', 'Vehicle card', 'Photos & video', 'Submit'];
    return Scaffold(
      appBar: kzAppBar(title: Text(app == null ? 'Apply' : '${app!['reference']}')),
      body: !editable
          ? const Center(
              child: Padding(padding: EdgeInsets.all(24), child: Text('Your application is submitted and can no longer be edited.')),
            )
          : Column(
              children: [
                SizedBox(
                  height: 54,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    itemCount: titles.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, i) => ChoiceChip(
                      label: Text(
                        '${i + 1}. ${titles[i]}',
                        style: TextStyle(fontWeight: FontWeight.w800, color: _step == i ? Colors.white : Kz.muted),
                      ),
                      selected: _step == i,
                      selectedColor: Kz.blue,
                      showCheckmark: false,
                      onSelected: app == null && i > 0 ? null : (_) => setState(() => _step = i),
                    ),
                  ),
                ),
                if (app?['stage'] == 'info_requested')
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFFFF7E6), borderRadius: BorderRadius.circular(12)),
                    child: Text('Requested by your credit officer: ${app!['info_request']}'),
                  ),
                Expanded(
                  child: ListView(padding: const EdgeInsets.all(16), children: [_body()]),
                ),
              ],
            ),
    );
  }

  Widget _body() {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Choose account type', style: Theme.of(context).textTheme.titleLarge),
            const Text('This decides which income documents we ask for.'),
            const SizedBox(height: 12),
            for (final o in const [
              ('employee', 'Employee', 'Contract + employer consent letter'),
              ('business', 'Business individual', 'Licence + TIN'),
              ('corporate', 'Corporate', 'BRELA + signatory resolution'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: _accountType == o.$1 ? Kz.blue : Kz.line, width: 2),
                  ),
                  child: ListTile(
                    title: Text(o.$2, style: const TextStyle(fontWeight: FontWeight.w900)),
                    subtitle: Text(o.$3),
                    trailing: _accountType == o.$1 ? const Icon(Icons.check_circle, color: Kz.blue) : null,
                    onTap: app == null ? () => setState(() => _accountType = o.$1) : null,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'How much do you need? (optional, TZS)'),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: _busy ? null : _saveType, child: Text(app == null ? t('start_application') : t('continue'))),
          ],
        );
      case 1:
        final hasSelfie = s.profile['selfie_path'] != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('NIDA and live selfie', style: Theme.of(context).textTheme.titleLarge),
            const Text('Your selfie is matched to your NIDA photo. Blink and turn your head slightly.'),
            const SizedBox(height: 14),
            TextField(
              controller: _nida,
              keyboardType: TextInputType.number,
              maxLength: 20,
              decoration: const InputDecoration(labelText: 'NIDA number (20 digits)'),
            ),
            TextField(
              controller: _nidaName,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: t('nida_name')),
            ),
            const SizedBox(height: 12),
            if (_accountType == 'employee')
              TextField(
                controller: _employer,
                decoration: const InputDecoration(labelText: 'Employer'),
              ),
            if (_accountType == 'corporate')
              TextField(
                controller: _company,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Company name (as on BRELA)'),
              ),
            if (_accountType != 'employee') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _tin,
                decoration: const InputDecoration(labelText: 'TIN'),
              ),
            ],
            const SizedBox(height: 14),
            OutlinedButton.icon(
              icon: Icon(hasSelfie ? Icons.check_circle : Icons.face_retouching_natural, color: hasSelfie ? Kz.ok : Kz.blue),
              label: Text(
                _uploading == 'selfie'
                    ? 'Uploading…'
                    : hasSelfie
                    ? 'Selfie saved — retake'
                    : 'Take live selfie',
              ),
              onPressed: _uploading != null ? null : () => _capture('selfie', front: true),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: _busy ? null : _saveProfile, child: Text(t('continue'))),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Income documents', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            for (final e in incomeDocs.entries) _docTile(e.key, '${e.value}', allowGallery: true),
            const SizedBox(height: 10),
            Section(
              color: const Color(0xFFFFF8D1),
              child: Text(
                'Bank statement: ask your bank to email a 6-month statement to ${app?['checklist']?['statements_inbox']} quoting ${app?['reference']}. We notify you when it arrives. Uploaded PDFs are rejected.',
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: () => setState(() => _step = 3), child: Text(t('continue'))),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Vehicle registration card', style: Theme.of(context).textTheme.titleLarge),
            const Text('Owner name must match your NIDA name (or company). Legal collects the original card later.'),
            const SizedBox(height: 10),
            _docTile('card_front', 'Card front'),
            _docTile('card_back', 'Card back'),
            const SizedBox(height: 10),
            for (final f in const [
              ('plate_number', 'Plate number'),
              ('make', 'Make (e.g. Toyota)'),
              ('model', 'Model'),
              ('year', 'Year of manufacture'),
              ('engine_number', 'Engine number'),
              ('chassis_number', 'Chassis number'),
              ('colour', 'Colour'),
              ('mileage_km', 'Mileage (km)'),
              ('owner_name', 'Owner name on card'),
              ('location', 'Where is the vehicle? (for inspection)'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: _v[f.$1],
                  keyboardType: ['year', 'mileage_km'].contains(f.$1) ? TextInputType.number : TextInputType.text,
                  textCapitalization: ['plate_number', 'engine_number', 'chassis_number', 'owner_name'].contains(f.$1)
                      ? TextCapitalization.characters
                      : TextCapitalization.words,
                  decoration: InputDecoration(labelText: f.$2),
                ),
              ),
            FilledButton(onPressed: _busy ? null : _saveVehicle, child: Text(t('continue'))),
          ],
        );
      case 4:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Vehicle angles, engine plate & video', style: Theme.of(context).textTheme.titleLarge),
            Text('$_shotsDone / ${shots.length} captured. Live camera only — each capture carries GPS and time.'),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.35,
              children: [
                for (final e in shots.entries)
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _uploading != null ? null : () => _capture(e.key, video: e.key == 'engine_video'),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _doc(e.key) != null ? Kz.ok : Kz.line, width: 2),
                        image: _doc(e.key) != null && e.key != 'engine_video'
                            ? DecorationImage(image: NetworkImage('${_doc(e.key)!['url']}'), fit: BoxFit.cover, opacity: .55)
                            : null,
                      ),
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _doc(e.key) != null
                                ? Icons.check_circle
                                : e.key == 'engine_video'
                                ? Icons.videocam_rounded
                                : Icons.photo_camera_rounded,
                            color: _doc(e.key) != null ? Kz.ok : Kz.blue,
                            size: 30,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _uploading == e.key ? 'Uploading…' : '${e.value}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Kz.blueDeep),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: () => setState(() => _step = 5), child: Text(t('continue'))),
          ],
        );
      default:
        final pre = app?['vehicle']?['pre_check'] as Map<String, dynamic>?;
        final p = s.profile;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Review and submit', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            _check(p['nida_number'] != null && p['selfie_path'] != null, 'NIDA number and live selfie'),
            _check(_incomeDone, 'Income documents'),
            _check(_doc('card_front') != null && _doc('card_back') != null, 'Vehicle card front and back'),
            _check(app?['vehicle'] != null, 'Vehicle details'),
            _check(_shotsDone == shots.length, 'Vehicle photos and engine video ($_shotsDone/${shots.length})'),
            const SizedBox(height: 10),
            const Text(
              'The value engine reads the plate and engine numbers, checks age (≤ 15 years) and condition (≥ 60) and estimates the value. Limit = lower of 50% of value or TZS 10M.',
            ),
            if (pre != null) ...[
              const SizedBox(height: 12),
              Section(
                color: pre['passed'] == true ? const Color(0xFFE7F6EF) : const Color(0xFFFDECE8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pre['passed'] == true ? 'Pre-approved up to ${tzs(pre['limit'])}' : 'Please fix the following',
                      style: TextStyle(fontWeight: FontWeight.w900, color: pre['passed'] == true ? Kz.ok : Kz.bad),
                    ),
                    for (final f in (pre['failures'] as List? ?? [])) Text('• $f'),
                    const SizedBox(height: 6),
                    Text(
                      'Est. value ${tzs(pre['estimated_value'], short: true)} · condition ${pre['condition_score']}/100 · ${pre['age'] ?? '–'} yrs',
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              style: Kz.sunButton(),
              onPressed: _busy ? null : _submit,
              child: Text(
                _busy
                    ? 'Checking…'
                    : app?['stage'] == 'info_requested'
                    ? 'Resubmit'
                    : t('submit'),
              ),
            ),
          ],
        );
    }
  }

  Widget _check(bool ok, String label) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(ok ? Icons.check_circle : Icons.radio_button_unchecked, color: ok ? Kz.ok : Kz.line, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
      ],
    ),
  );

  Widget _docTile(String type, String label, {bool allowGallery = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Card(
      child: ListTile(
        leading: Icon(_doc(type) != null ? Icons.check_circle : Icons.description_outlined, color: _doc(type) != null ? Kz.ok : Kz.blue),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        trailing: TextButton(
          onPressed: _uploading != null ? null : () => _capture(type, allowGallery: allowGallery),
          child: Text(
            _uploading == type
                ? 'Uploading…'
                : _doc(type) != null
                ? 'Replace'
                : 'Capture',
          ),
        ),
      ),
    ),
  );
}
