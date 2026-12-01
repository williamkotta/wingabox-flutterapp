import 'dart:io';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

enum _Step { type, identity, income, card, photos, payout, review }

/// Web /app/apply (WingaBox steps 2–3): amount + account type → NIDA & face → TIN & income → vehicle e-card →
/// 12 guided live photos → payout account in the NIDA name → submit to the vehicle value engine.
class ApplyScreen extends StatefulWidget {
  const ApplyScreen({super.key});

  @override
  State<ApplyScreen> createState() => _ApplyScreenState();
}

class _ApplyScreenState extends State<ApplyScreen> {
  final _picker = ImagePicker();
  final s = Session.instance;
  _Step _step = _Step.type;
  bool _busy = false;
  String? _uploading;
  String _accountType = 'employee';
  String? _region;
  File? _selfiePreview;
  Map<String, dynamic>? _preCheck;

  int _amountVal = 4200000;
  String _channel = 'mpesa';
  final _winga = TextEditingController();
  final _payAccount = TextEditingController();
  final _payName = TextEditingController();
  final _payBank = TextEditingController();
  final _nida = TextEditingController();
  final _nidaName = TextEditingController();
  final _employer = TextEditingController();
  final _company = TextEditingController();
  final _tin = TextEditingController();
  final _v = {
    for (final k in ['plate_number', 'make', 'model', 'year', 'engine_number', 'chassis_number', 'colour', 'mileage_km', 'owner_name', 'location'])
      k: TextEditingController(),
  };

  static const _steps = [
    (_Step.type, 'Amount'),
    (_Step.identity, 'NIDA & face'),
    (_Step.income, 'TIN & income'),
    (_Step.card, 'Vehicle e-card'),
    (_Step.photos, '12 photos'),
    (_Step.payout, 'Payout'),
    (_Step.review, 'Submit'),
  ];
  static const _accountTypes = [
    ('employee', 'Employee', 'TIN + employment letter or payslip', Icons.badge_outlined),
    ('business', 'Business individual', 'TIN + business licence', Icons.storefront_outlined),
    ('corporate', 'Corporate', 'TIN + BRELA certificate', Icons.apartment_rounded),
  ];
  static const _regions = [
    'Dar es Salaam', 'Arusha', 'Dodoma', 'Mwanza', 'Mbeya', 'Morogoro', 'Tanga', 'Kilimanjaro', 'Pwani', 'Iringa', 'Tabora', 'Kigoma', 'Shinyanga', //
    'Mtwara', 'Lindi', 'Ruvuma', 'Kagera', 'Mara', 'Singida', 'Rukwa', 'Geita', 'Simiyu', 'Njombe', 'Katavi', 'Songwe', 'Manyara', 'Zanzibar',
  ];
  static const _makes = [
    'Toyota', 'Nissan', 'Honda', 'Mazda', 'Mitsubishi', 'Subaru', 'Suzuki', 'Isuzu', 'Mercedes-Benz', 'BMW', 'Volkswagen', 'Land Rover', 'Hyundai', //
    'Kia', 'Ford',
  ];

  Map<String, dynamic>? get app => s.application;

  // Same maths as the API's LoanCalculator: flat interest, equal instalments, fees deducted at payout.
  num get _rate => num.tryParse('${s.product?['monthly_rate'] ?? 6.5}') ?? 6.5;
  int get _term => asInt(s.product?['term_months'] ?? 6);
  int get _fees => asInt(s.product?['fees'] ?? 330000);
  int get _maxLoan => asInt(s.product?['max_loan'] ?? 10000000);
  int get _instalment => ((_amountVal + (_amountVal * _rate * _term / 100).round()) / _term).ceil();
  int get _net => (_amountVal - _fees).clamp(0, _amountVal);
  String get _expectedName => '${(app?['account_type'] ?? _accountType) == 'corporate' ? s.profile['company_name'] ?? '' : s.profile['nida_name'] ?? ''}'.trim().toUpperCase();
  bool get _editable => app == null || ['draft', 'info_requested'].contains(app!['stage']);
  Map<String, dynamic> get _shots => (s.product?['vehicle_shots'] as Map<String, dynamic>?) ?? {};
  Map<String, dynamic> get _incomeDocs =>
      ((s.product?['income_documents'] as Map<String, dynamic>?)?[app?['account_type'] ?? _accountType] as Map<String, dynamic>?) ?? {};

  @override
  void initState() {
    super.initState();
    final a = app;
    if (a != null && ['closed', 'rejected'].contains(a['stage'])) s.application = null; // a new application starts fresh
    final p = s.profile;
    _accountType = '${app?['account_type'] ?? p['account_type'] ?? 'employee'}';
    if (app?['requested_amount'] != null) _amountVal = asInt(app!['requested_amount']);
    _channel = '${app?['payout_channel'] ?? 'mpesa'}';
    _payAccount.text = '${app?['payout_account'] ?? '${s.user?['phone'] ?? ''}'.replaceFirst('+255', '0')}';
    _payName.text = '${app?['payout_name'] ?? p['nida_name'] ?? ''}';
    _payBank.text = '${app?['payout_bank'] ?? ''}';
    for (final c in [_payAccount, _payName, _payBank]) {
      c.addListener(() => setState(() {}));
    }
    _nida.text = '${p['nida_number'] ?? ''}';
    _nidaName.text = '${p['nida_name'] ?? s.user?['name'] ?? ''}';
    _employer.text = '${p['employer_name'] ?? ''}';
    _company.text = '${p['company_name'] ?? ''}';
    _tin.text = '${p['tin'] ?? ''}';
    _region = _regions.contains(p['region']) ? p['region'] as String : null;
    final v = app?['vehicle'] as Map<String, dynamic>?;
    _v.forEach((k, c) => c.text = v?[k] == null ? (k == 'owner_name' ? '${p['nida_name'] ?? ''}' : '') : '${v![k]}');
    _preCheck = v?['pre_check'] as Map<String, dynamic>?;
    if (app != null) {
      _step = !_done(_Step.identity)
          ? _Step.identity
          : !_incomeDone
          ? _Step.income
          : v == null
          ? _Step.card
          : _shotsDone < _shots.length
          ? _Step.photos
          : app!['payout_account'] == null
          ? _Step.payout
          : _Step.review;
    }
  }

  Map<String, dynamic>? _doc(String type) =>
      (app?['documents'] as List?)?.whereType<Map>().map((m) => m.cast<String, dynamic>()).where((d) => d['type'] == type).firstOrNull;
  bool get _incomeDone => _incomeDocs.keys.every((k) => _doc(k) != null);
  int get _shotsDone => _shots.keys.where((k) => _doc(k) != null).length;
  bool get _hasSelfie => s.profile['selfie_path'] != null;

  bool _done(_Step step) => switch (step) {
    _Step.type => app != null,
    _Step.identity => s.profile['nida_number'] != null && _hasSelfie,
    _Step.income => app != null && _incomeDone,
    _Step.card => app?['vehicle'] != null && _doc('card_front') != null && _doc('card_back') != null,
    _Step.photos => _shots.isNotEmpty && _shotsDone == _shots.length,
    _Step.payout => app?['payout_account'] != null,
    _Step.review => false,
  };

  void _go(_Step step) {
    if (app == null && step != _Step.type) return;
    setState(() => _step = step);
  }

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

  /// Upload popup (web media picker): device, front camera or rear camera; the preferred one is highlighted.
  Future<XFile?> _pick(String title, {bool video = false, String prefer = 'file'}) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) {
        Widget option(String id, IconData icon, String label, String hint) => ListTile(
          leading: CircleAvatar(
            backgroundColor: prefer == id ? Kz.yellow : Kz.brand100,
            child: Icon(icon, color: prefer == id ? Colors.white : Kz.blueDeep),
          ),
          title: Text(
            t(label),
            style: TextStyle(fontWeight: prefer == id ? FontWeight.w900 : FontWeight.w700, color: Kz.ink),
          ),
          subtitle: Text(t(hint)),
          onTap: () => Navigator.pop(c, id),
        );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                  child: Text(t(title), style: Theme.of(context).textTheme.titleLarge),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(t(video ? 'Add video' : 'Add photo'), style: const TextStyle(color: Kz.muted)),
                ),
                option('file', Icons.folder_open_rounded, 'Upload from device', video ? 'A video from your gallery' : 'A photo from your gallery'),
                option('user', Icons.camera_front_rounded, 'Front camera', video ? 'Record with the selfie camera' : 'Selfie camera, facing you'),
                option(
                  'environment',
                  Icons.camera_rear_rounded,
                  'Rear camera',
                  video ? 'Record with the main camera' : 'Main camera on the back of the phone',
                ),
              ],
            ),
          ),
        );
      },
    );
    if (choice == null) return null;
    final source = choice == 'file' ? ImageSource.gallery : ImageSource.camera;
    final device = choice == 'user' ? CameraDevice.front : CameraDevice.rear;
    return video
        ? _picker.pickVideo(source: source, preferredCameraDevice: device, maxDuration: const Duration(seconds: 30))
        : _picker.pickImage(source: source, preferredCameraDevice: device, imageQuality: 82, maxWidth: 2400);
  }

  Future<void> _upload(String type, String title, {bool video = false, String prefer = 'file'}) async {
    if (app == null) return;
    final file = await _pick(title, video: video, prefer: prefer);
    if (file == null) return;
    setState(() => _uploading = type);
    try {
      final pos = await _position();
      final r = await s.api.upload(
        'me/applications/${app!['id']}/documents',
        field: 'file',
        file: File(file.path),
        fields: {
          'type': type,
          'captured_at': DateTime.now().toUtc().toIso8601String(),
          if (pos != null) 'latitude': '${pos.latitude}',
          if (pos != null) 'longitude': '${pos.longitude}',
        },
      );
      s.setApplication(r['application'] as Map<String, dynamic>);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _takeSelfie() async {
    final file = await _pick('Live selfie', prefer: 'user');
    if (file == null) return;
    setState(() {
      _selfiePreview = File(file.path);
      _uploading = 'selfie';
    });
    try {
      final r = await s.api.upload('me/profile/selfie', field: 'selfie', file: File(file.path));
      s.setUser(r['user'] as Map<String, dynamic>);
      if (mounted) toast(context, t('Selfie saved'));
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _saveType() => _run(() async {
    final winga = _winga.text.trim().toUpperCase();
    final r = app == null
        ? await s.api.post('me/applications', {'account_type': _accountType, 'requested_amount': _amountVal, 'winga_code': winga.isEmpty ? null : winga})
        : await s.api.patch('me/applications/${app!['id']}', {'requested_amount': _amountVal});
    s.setApplication(r['application'] as Map<String, dynamic>);
    setState(() => _step = _Step.identity);
  });

  Future<void> _saveProfile() => _run(() async {
    final body = <String, dynamic>{
      'nida_number': _nida.text.trim(),
      'nida_name': _nidaName.text.trim().toUpperCase(),
      'employer_name': _accountType == 'employee' ? _employer.text.trim() : '',
      'company_name': _accountType == 'corporate' ? _company.text.trim().toUpperCase() : '',
      'tin': _accountType != 'employee' ? _tin.text.trim() : '',
      'region': _region,
    }..removeWhere((_, v) => v == null || v == '');
    final r = await s.api.patch('me/profile', body);
    s.setUser(r['user'] as Map<String, dynamic>);
    if (!_hasSelfie) {
      if (mounted) toast(context, t('Please take your live selfie.'), error: true);
      return;
    }
    setState(() => _step = _Step.income);
  });

  Future<void> _saveVehicle() => _run(() async {
    String? val(String k) => _v[k]!.text.trim().isEmpty ? null : _v[k]!.text.trim();
    final r = await s.api.patch('me/applications/${app!['id']}', {
      'vehicle': {
        for (final k in ['plate_number', 'engine_number', 'chassis_number', 'owner_name']) k: val(k)?.toUpperCase(),
        for (final k in ['make', 'model', 'colour', 'location']) k: val(k),
        'year': int.tryParse(val('year') ?? ''),
        'mileage_km': int.tryParse((val('mileage_km') ?? '').replaceAll(RegExp(r'\D'), '')),
      },
    });
    s.setApplication(r['application'] as Map<String, dynamic>);
    setState(() => _step = _Step.photos);
  });

  Future<void> _savePayout() => _run(() async {
    final r = await s.api.patch('me/applications/${app!['id']}', {
      'payout': {
        'channel': _channel,
        'account': _payAccount.text.trim(),
        'name': _payName.text.trim().toUpperCase(),
        'bank': _channel == 'bank' ? _payBank.text.trim() : null,
      },
    });
    s.setApplication(r['application'] as Map<String, dynamic>);
    setState(() => _step = _Step.review);
  });

  Future<void> _submit() => _run(() async {
    final r = await s.api.post('me/applications/${app!['id']}/submit');
    s.setApplication(r['application'] as Map<String, dynamic>);
    if (!mounted) return;
    if (r['resubmitted'] == true || r['passed'] == true) {
      toast(
        context,
        r['resubmitted'] == true ? t('Resubmitted to the WingaBox document team') : t('Submitted. WingaBox is verifying your documents.'),
      );
      Navigator.pop(context);
    } else {
      setState(() => _preCheck = r);
    }
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: kzAppBar(
        title: Text(t('Your application')),
        actions: [
          if (app != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Pill('${app!['reference']}', bg: Colors.white.withValues(alpha: .14), fg: Colors.white),
              ),
            ),
        ],
      ),
      body: !_editable ? _submitted() : _wizard(),
    );
  }

  Widget _submitted() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      KzCard(
        edge: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.task_alt_rounded, color: Kz.ok, size: 40),
            const SizedBox(height: 10),
            Text(t('Your application has been submitted.'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(t("It's now at the {stage} stage. You can't change uploads at this point.", {'stage': stageLabel('${app!['stage']}')})),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(context), child: Text(t('Back to home'))),
          ],
        ),
      ),
    ],
  );

  Widget _wizard() => Column(
    children: [
      Container(
        color: Colors.white,
        height: 56,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          itemCount: _steps.length,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (_, i) {
            final (id, label) = _steps[i];
            final current = _step == id;
            final done = _done(id) && !current;
            final enabled = app != null || id == _Step.type;
            return Opacity(
              opacity: enabled ? 1 : .4,
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: enabled ? () => _go(id) : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: current ? Kz.blue : (done ? const Color(0xFFD1FAE5) : Kz.brand50),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (done)
                        const Icon(Icons.check_rounded, size: 15, color: Color(0xFF065F46))
                      else
                        Text(
                          '${i + 1}',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: current ? Colors.white : Kz.muted),
                        ),
                      const SizedBox(width: 6),
                      Text(
                        t(label),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: current ? Colors.white : (done ? const Color(0xFF065F46) : Kz.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
      const Divider(),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            if (app?['stage'] == 'info_requested') ...[
              Notice(
                tone: Tone.warn,
                icon: Icons.info_outline_rounded,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${t('Requested by the WingaBox document team:')} ',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      TextSpan(text: t('${app!['info_request'] ?? ''}')),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            KzCard(child: _body()),
          ],
        ),
      ),
    ],
  );

  Widget _heading(String title, [String? subtitle]) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t(title), style: Theme.of(context).textTheme.titleLarge),
        if (subtitle != null) ...[const SizedBox(height: 2), Text(t(subtitle), style: const TextStyle(color: Kz.muted))],
      ],
    ),
  );

  Widget _nav({_Step? back, required Widget next}) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Row(
      children: [
        if (back != null) ...[OutlinedButton(onPressed: () => _go(back), child: Text(t('Back'))), const SizedBox(width: 10)],
        Expanded(child: next),
      ],
    ),
  );

  Widget _input(
    String key,
    String label, {
    TextInputType? keyboard,
    bool upper = false,
    String? hint,
    List<TextInputFormatter>? formatters,
    TextEditingController? controller,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Field(
      label: t(label),
      child: TextField(
        controller: controller ?? _v[key],
        keyboardType: keyboard,
        inputFormatters: formatters,
        textCapitalization: upper ? TextCapitalization.characters : TextCapitalization.sentences,
        decoration: InputDecoration(hintText: hint == null ? null : t(hint)),
      ),
    ),
  );

  Widget _body() {
    switch (_step) {
      case _Step.type:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _calculator(),
            const SizedBox(height: 18),
            _heading('Choose account type', 'This decides which income document we ask for (everyone gives a TIN).'),
            for (final (v, title, desc, icon) in _accountTypes)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: app == null ? () => setState(() => _accountType = v) : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _accountType == v ? Kz.brand50 : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(width: 2, color: _accountType == v ? Kz.blue : Kz.line),
                    ),
                    child: Row(
                      children: [
                        Icon(icon, color: _accountType == v ? Kz.blue : Kz.brand400),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t(title),
                                style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink),
                              ),
                              Text(t(desc), style: const TextStyle(fontSize: 12, color: Kz.muted)),
                            ],
                          ),
                        ),
                        if (_accountType == v) const Icon(Icons.check_circle_rounded, color: Kz.blue),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            if (app == null) _input('', 'Winga code (if a yard agent referred you)', controller: _winga, hint: 'WG-017'),
            _nav(
              next: FilledButton(onPressed: _busy ? null : _saveType, child: Text(t(app == null ? 'Start application' : 'Save & continue'))),
            ),
          ],
        );

      case _Step.identity:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading('NIDA and selfie', 'Your live selfie is matched to your NIDA photo.'),
            _input(
              '',
              'NIDA number (20 digits)',
              controller: _nida,
              keyboard: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(20)],
            ),
            _input('', 'Name exactly as on NIDA', controller: _nidaName, upper: true),
            if (_accountType == 'employee') _input('', 'Employer', controller: _employer),
            if (_accountType == 'corporate') _input('', 'Company name (as on BRELA)', controller: _company, upper: true),
            if (_accountType != 'employee') _input('', 'TIN', controller: _tin, keyboard: TextInputType.number),
            Field(
              label: t('Region'),
              child: DropdownButtonFormField<String>(
                initialValue: _region,
                isExpanded: true,
                hint: Text(t('Select…')),
                items: [for (final r in _regions) DropdownMenuItem(value: r, child: Text(r))],
                onChanged: (v) => setState(() => _region = v),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Kz.brand50, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(color: _hasSelfie ? Kz.ok : Kz.blue, width: 2),
                      image: _selfiePreview != null ? DecorationImage(image: FileImage(_selfiePreview!), fit: BoxFit.cover) : null,
                    ),
                    child: _uploading == 'selfie'
                        ? const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(strokeWidth: 2.5))
                        : _selfiePreview == null
                        ? Icon(_hasSelfie ? Icons.verified_user_rounded : Icons.face_rounded, color: _hasSelfie ? Kz.ok : Kz.brand300, size: 34)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t('Live selfie'),
                          style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink),
                        ),
                        Text(
                          t('Face the camera in good light. On your phone this opens the front camera.'),
                          style: const TextStyle(fontSize: 12, color: Kz.muted),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.photo_camera_front_rounded, size: 18),
                          label: Text(t(_hasSelfie ? 'Retake' : 'Take selfie')),
                          onPressed: _uploading != null ? null : _takeSelfie,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _nav(
              back: _Step.type,
              next: FilledButton(onPressed: _busy ? null : _saveProfile, child: Text(t('Save & continue'))),
            ),
          ],
        );

      case _Step.income:
        final upload = app?['checklist']?['statement_method'] == 'customer_upload';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading('Income documents', 'Camera or file upload (JPG, PNG or PDF).'),
            for (final e in _incomeDocs.entries) _docRow(e.key, '${e.value}'),
            const SizedBox(height: 6),
            if (upload)
              _docRow(
                'bank_statement',
                'Bank statement (last 6 months)',
                hint: 'PDF or photo of every page. Only WingaBox staff can open it.',
                highlight: true,
                viewable: false,
              )
            else
              Notice(
                tone: Tone.sun,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('Bank statement — sent directly by your bank'), style: const TextStyle(fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text(
                      t(
                        "Ask your bank to email a 6-month statement to {inbox} quoting reference {ref}. We'll notify you when it arrives. Uploaded statements are rejected.",
                        {'inbox': app?['checklist']?['statements_inbox'], 'ref': app?['reference']},
                      ),
                    ),
                  ],
                ),
              ),
            _nav(
              back: _Step.identity,
              next: FilledButton(onPressed: () => _go(_Step.card), child: Text(t('Continue'))),
            ),
          ],
        );

      case _Step.card:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading(
              'Vehicle registration card',
              _accountType == 'corporate'
                  ? 'Owner name must match your NIDA name (or company). Legal collects the original card later.'
                  : 'Owner name must match your NIDA name. Legal collects the original card later.',
            ),
            Row(
              children: [
                Expanded(child: _shotTile('card_front', 'Card front', aspect: 16 / 10)),
                const SizedBox(width: 10),
                Expanded(child: _shotTile('card_back', 'Card back', aspect: 16 / 10)),
              ],
            ),
            const SizedBox(height: 18),
            _input('plate_number', 'Plate number', upper: true, hint: 'T 123 ABC'),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Field(
                label: t('Make'),
                child: Autocomplete<String>(
                  initialValue: TextEditingValue(text: _v['make']!.text),
                  optionsBuilder: (v) => _makes.where((m) => m.toLowerCase().startsWith(v.text.toLowerCase())),
                  onSelected: (m) => _v['make']!.text = m,
                  fieldViewBuilder: (context, c, focus, submit) => TextField(
                    controller: c,
                    focusNode: focus,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(hintText: 'Toyota'),
                    onChanged: (v) => _v['make']!.text = v,
                  ),
                ),
              ),
            ),
            _input('model', 'Model', hint: 'IST'),
            _input(
              'year',
              'Year of manufacture',
              keyboard: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
            ),
            _input('engine_number', 'Engine number', upper: true),
            _input('chassis_number', 'Chassis number', upper: true),
            _input('colour', 'Colour'),
            _input('mileage_km', 'Mileage (km)', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
            _input('owner_name', 'Owner name on card', upper: true),
            _input('location', 'Where is the vehicle? (for inspection)', hint: 'e.g. Mikocheni B, Dar es Salaam'),
            ListenableBuilder(
              listenable: _v['plate_number']!,
              builder: (_, _) => _nav(
                back: _Step.income,
                next: FilledButton(
                  onPressed: _busy || _v['plate_number']!.text.trim().isEmpty ? null : _saveVehicle,
                  child: Text(t('Save & continue')),
                ),
              ),
            ),
          ],
        );

      case _Step.photos:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading(
              'Live vehicle photos, guided',
              t(
                'Take {n} live photos, including the engine and chassis number plates. Fit the whole car and plate in the frame. Each photo carries GPS and time; edited or old photos are flagged.',
                {'n': _shots.length},
              ),
            ),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 4 / 3,
              children: [for (final e in _shots.entries) _shotTile(e.key, '${e.value}')],
            ),
            const SizedBox(height: 12),
            Text(
              t('{done} / {total} captured', {'done': _shotsDone, 'total': _shots.length}),
              style: const TextStyle(fontWeight: FontWeight.w800, color: Kz.ink),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: LinearProgressIndicator(value: _shots.isEmpty ? 0 : _shotsDone / _shots.length, minHeight: 6, backgroundColor: Kz.brand100),
            ),
            _nav(
              back: _Step.card,
              next: FilledButton(onPressed: () => _go(_Step.payout), child: Text(t('Continue'))),
            ),
          ],
        );

      case _Step.payout:
        final nameOk = _payName.text.trim().toUpperCase() == _expectedName;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading('Payout account', t('Where WingaBox sends your cash. It must be in your NIDA name ({name}).', {'name': _expectedName})),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in payoutChannels.entries.where((e) => e.key != 'employer_deduction'))
                  ChoiceChip(
                    label: Text(t(c.value)),
                    selected: _channel == c.key,
                    onSelected: (_) => setState(() => _channel = c.key),
                    selectedColor: Kz.brand100,
                    labelStyle: TextStyle(fontWeight: FontWeight.w800, color: _channel == c.key ? Kz.blue700 : Kz.muted),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _input('', _channel == 'bank' ? 'Account number' : 'Mobile money number', controller: _payAccount, keyboard: TextInputType.number, hint: '0712 345 678'),
            if (_channel == 'bank') _input('', 'Bank', controller: _payBank, hint: 'CRDB'),
            _input('', 'Account name', controller: _payName, upper: true),
            if (_payName.text.trim().isNotEmpty && !nameOk)
              Text(t('The name must match your NIDA name exactly.'), style: const TextStyle(color: Kz.bad, fontWeight: FontWeight.w700, fontSize: 12)),
            _nav(
              back: _Step.photos,
              next: FilledButton(
                onPressed: _busy || _payAccount.text.trim().isEmpty || _payName.text.trim().isEmpty || (_channel == 'bank' && _payBank.text.trim().isEmpty)
                    ? null
                    : _savePayout,
                child: Text(t('Save & continue')),
              ),
            ),
          ],
        );

      case _Step.review:
        final pc = _preCheck;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading('Review and submit'),
            CheckRow(_done(_Step.identity), t('NIDA + face scan')),
            CheckRow(_incomeDone, '${t('TIN and income document')} (${_incomeDocs.length})'),
            CheckRow(_doc('card_front') != null && _doc('card_back') != null, t('Vehicle e-card front and back')),
            CheckRow(app?['vehicle'] != null, t('Vehicle details')),
            CheckRow(_done(_Step.photos), '${t('Vehicle photos')} ($_shotsDone/${_shots.length})'),
            CheckRow(_done(_Step.payout), '${t('Payout account')}${app?['payout_account'] != null ? ' · ${app!['payout_account']}' : ''}'),
            Text('🔒 ${t('Title & insurance: done after you agree the amount & sign')}', style: const TextStyle(fontSize: 13, color: Kz.muted)),
            const SizedBox(height: 12),
            Text(
              t(
                'When you submit, the vehicle value engine checks the age (≤ {age} years), condition (≥ {score}) and owner name, and estimates the market value. Your loan is at most {ltv}% of the value and never above {max}.',
                {
                  'age': s.product?['max_vehicle_age'] ?? 15,
                  'score': s.product?['min_condition'] ?? 60,
                  'ltv': s.product?['ltv_percent'] ?? 50,
                  'max': tzs(_maxLoan),
                },
              ),
              style: const TextStyle(fontSize: 13),
            ),
            if (pc != null) ...[
              const SizedBox(height: 14),
              Notice(
                tone: pc['passed'] == true ? Tone.ok : Tone.bad,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      pc['passed'] == true ? '${t('Pre-approved up to')} ${tzs(pc['limit'])}' : t('Please fix the following'),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    for (final f in (pc['failures'] as List? ?? [])) Text('• ${t('$f')}', style: const TextStyle(color: Kz.body)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _stat(tzs(pc['estimated_value'], short: true), t('Est. value'))),
                        const SizedBox(width: 6),
                        Expanded(child: _stat('${pc['condition_score'] ?? '–'}/100', t('Condition'))),
                        const SizedBox(width: 6),
                        Expanded(child: _stat('${pc['age'] ?? '–'} ${t('yrs')}', t('Age'))),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            _nav(
              back: _Step.payout,
              next: FilledButton(
                style: Kz.sunButton(),
                onPressed: _busy ? null : _submit,
                child: Text(
                  t(
                    _busy
                        ? 'Checking…'
                        : app?['stage'] == 'info_requested'
                        ? 'Resubmit'
                        : 'Submit application',
                  ),
                ),
              ),
            ),
          ],
        );
    }
  }

  /// The storyboard's welcome calculator: slide the amount, see the instalment, fees and what you receive.
  Widget _calculator() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(gradient: Kz.headerGradient, borderRadius: BorderRadius.circular(18)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('Cash against your car · keep driving it · money in 24 hours'), style: const TextStyle(color: Kz.brand100, fontWeight: FontWeight.w700, fontSize: 12)),
        const SizedBox(height: 10),
        Text(t('I need'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        Text(tzs(_amountVal), style: const TextStyle(color: Kz.yellow, fontSize: 28, fontWeight: FontWeight.w900)),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(activeTrackColor: Kz.yellow, thumbColor: Kz.yellow, inactiveTrackColor: Colors.white24),
          child: Slider(
            value: _amountVal.clamp(500000, _maxLoan).toDouble(),
            min: 500000,
            max: _maxLoan.toDouble(),
            divisions: ((_maxLoan - 500000) / 100000).round(),
            onChanged: _editable ? (v) => setState(() => _amountVal = (v / 100000).round() * 100000) : null,
          ),
        ),
        _calcRow(t('Monthly instalment'), '${tzs(_instalment)} × $_term'),
        _calcRow(t('Fees (inspection, GPS, title)'), '−${tzs(_fees)}'),
        const Divider(color: Colors.white24, height: 18),
        _calcRow(t('You receive'), tzs(_net), strong: true),
      ],
    ),
  );

  Widget _calcRow(String k, String v, {bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(k, style: TextStyle(color: Colors.white, fontWeight: strong ? FontWeight.w900 : FontWeight.w500))),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(v, style: TextStyle(color: strong ? Kz.yellow : Colors.white, fontWeight: FontWeight.w900, fontSize: strong ? 20 : 14)),
          ),
        ),
      ],
    ),
  );

  Widget _stat(String value, String label) => Container(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink, fontSize: 13),
        ),
        Text(label, style: const TextStyle(fontSize: 11, color: Kz.muted)),
      ],
    ),
  );

  Widget _docRow(String type, String label, {String? hint, bool highlight = false, bool viewable = true}) {
    final d = _doc(type);
    final busy = _uploading == type;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlight ? Kz.sun100 : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: highlight ? Kz.sun400 : Kz.line),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: d != null ? const Color(0xFFD1FAE5) : Kz.brand100, borderRadius: BorderRadius.circular(12)),
            child: Icon(
              d != null ? Icons.check_rounded : (type == 'bank_statement' ? Icons.account_balance_outlined : Icons.description_outlined),
              color: d != null ? Kz.ok : Kz.blue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t(label),
                  style: const TextStyle(fontWeight: FontWeight.w800, color: Kz.ink, fontSize: 14),
                ),
                if (hint != null) Text(t(hint), style: const TextStyle(fontSize: 12, color: Kz.body)),
                if (d != null && viewable && mediaUrl(d['url']) != null)
                  GestureDetector(
                    onTap: () => _preview(mediaUrl(d['url'])!, label),
                    child: Text(
                      t('View upload'),
                      style: const TextStyle(fontSize: 12, color: Kz.blue, fontWeight: FontWeight.w700, decoration: TextDecoration.underline),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 12)),
            onPressed: _uploading != null ? null : () => _upload(type, label),
            child: busy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(t(d != null ? 'Replace' : 'Upload'), style: const TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  Widget _shotTile(String key, String label, {bool video = false, double? aspect}) {
    final d = _doc(key);
    final url = mediaUrl(d?['url']);
    final busy = _uploading == key;
    final tile = InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: _uploading != null ? null : () => _upload(key, label, video: video, prefer: 'environment'),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Kz.brand50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: d != null ? Kz.ok : Kz.brand300, width: 2),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (d != null && url != null && !video) Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
            if (d != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: Kz.brand900.withValues(alpha: .72),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    '✓ ${t(label)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    busy
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : Icon(video ? Icons.videocam_rounded : Icons.photo_camera_rounded, color: Kz.blue, size: 24),
                    const SizedBox(height: 4),
                    Text(
                      t(busy ? 'Uploading…' : label),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Kz.muted),
                    ),
                  ],
                ),
              ),
            if (d != null && video) const Center(child: Icon(Icons.play_circle_fill_rounded, color: Kz.blue, size: 40)),
          ],
        ),
      ),
    );
    return aspect == null ? tile : AspectRatio(aspectRatio: aspect, child: tile);
  }

  void _preview(String url, String label) => showDialog(
    context: context,
    builder: (c) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(t(label), style: const TextStyle(fontWeight: FontWeight.w900)),
            trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(c)),
          ),
          InteractiveViewer(
            child: Image.network(
              url,
              errorBuilder: (_, _, _) => Padding(padding: const EdgeInsets.all(24), child: Text(t('View upload'))),
            ),
          ),
        ],
      ),
    ),
  );
}
