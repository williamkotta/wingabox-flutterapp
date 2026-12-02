import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Sign in or create an account (web /login): language → phone → 6-digit code → for new
/// customers, the full name exactly as on NIDA. A new number becomes a customer account
/// when the code is confirmed (backend AuthController::verifyOtp).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.phone});

  /// Pre-filled number (e.g. from an invite).
  final String? phone;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _nameFocus = FocusNode();

  String? _phoneSent;
  List<Map<String, dynamic>> _sentTo = [];
  String? _testCode; // on-screen test mode only
  bool _isNew = false;
  bool _busy = false;
  String? _error;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _phone.text = _local(widget.phone ?? '');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  /// Digits after +255: "0712 345 678" / "255712345678" → "712345678".
  static String _local(String raw) => raw.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^(255|0)'), '');

  bool get _phoneValid => _local(_phone.text).length == 9;

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 30); // backend allows one code per 30 seconds
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _request({bool resend = false}) async {
    if (!_phoneValid) return setState(() => _error = t('Enter a valid phone number.'));
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await Session.instance.api.post('auth/otp/request', {'phone': _local(_phone.text), 'language': Session.instance.language});
      if (!mounted) return; // the screen was closed while the request was in flight
      setState(() {
        _phoneSent = '${r['phone']}';
        _sentTo = SentTo.parse(r['sent_to'], _phoneSent);
        _testCode = r['test_code']?.toString();
        _isNew = r['is_new'] == true;
        if (!resend) _code.clear();
      });
      _startCooldown();
      if (resend && mounted) toast(context, t('Code sent again.'));
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_code.text.length != 6 || _busy) return;
    if (_isNew && _name.text.trim().split(RegExp(r'\s+')).length < 2) {
      setState(() => _error = t('Enter your full name exactly as on your NIDA card.'));
      _nameFocus.requestFocus();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final s = Session.instance;
    try {
      final r = await s.api.post('auth/otp/verify', {
        'phone': _phoneSent,
        'code': _code.text,
        if (_isNew) 'name': _name.text.trim().replaceAll(RegExp(r'\s+'), ' ').toUpperCase(),
        'language': s.language,
        'device': 'WingaBox app',
      });
      await s.signIn('${r['token']}', r['user'] as Map<String, dynamic>);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Hidden helper for testing on real phones: long-press the logo to set the server address.
  Future<void> _editServer() async {
    final c = TextEditingController(text: Api.baseUrl);
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Server address')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t('The WingaBox API this app talks to, e.g. http://192.168.1.10:8000/api'), style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            TextField(controller: c, keyboardType: TextInputType.url, autocorrect: false),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, ''), child: Text(t('Reset'))),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(t('Save'))),
        ],
      ),
    );
    if (url == null) return;
    await Api.setBaseUrl(url);
    final problem = await Api.checkConnection();
    if (mounted) toast(context, '${t('Server')}: ${Api.baseUrl}\n${problem ?? t('Connected to WingaBox.')}');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        final codeStep = _phoneSent != null;
        return Scaffold(
          appBar: kzAppBar(
            title: GestureDetector(onLongPress: _editServer, child: const KzLogo(inverse: true, size: 34)),
            actions: const [
              Padding(
                padding: EdgeInsets.only(right: 12),
                child: Center(child: LangToggle(inverse: true)),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
              children: [
                KzCard(
                  edge: true,
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    alignment: Alignment.topCenter,
                    child: codeStep ? _codeStep() : _phoneStep(),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.lock_outline_rounded, size: 15, color: Kz.muted),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        t('WingaBox will never ask for your password or code by phone or email.'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12, color: Kz.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _phoneStep() => Column(
    key: const ValueKey('phone'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(t('Sign in or create account'), style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 6),
      Text(t('Use the phone number linked to your mobile money wallet. It becomes your login.'), style: const TextStyle(color: Kz.muted)),
      const SizedBox(height: 22),
      const FieldLabel('Language / Lugha'),
      const LanguagePicker(),
      const SizedBox(height: 18),
      FieldLabel(t('Phone number')),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: const BoxDecoration(
                color: Kz.brand100,
                borderRadius: BorderRadius.horizontal(left: Radius.circular(12)),
                border: Border(
                  top: BorderSide(color: Kz.line),
                  bottom: BorderSide(color: Kz.line),
                  left: BorderSide(color: Kz.line),
                ),
              ),
              child: const Text(
                '🇹🇿 +255',
                style: TextStyle(fontWeight: FontWeight.w800, color: Kz.blue700),
              ),
            ),
            Expanded(
              child: TextField(
                controller: _phone,
                autofocus: false,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')), LengthLimitingTextInputFormatter(13)],
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: 1, color: Kz.ink),
                decoration: InputDecoration(
                  hintText: '712 345 678',
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.horizontal(right: Radius.circular(12)),
                    borderSide: BorderSide(color: Kz.line),
                  ),
                  enabledBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.horizontal(right: Radius.circular(12)),
                    borderSide: BorderSide(color: Kz.line),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.horizontal(right: Radius.circular(12)),
                    borderSide: BorderSide(color: Kz.blue, width: 2),
                  ),
                ),
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _request(),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      FilledButton(onPressed: _busy || !_phoneValid ? null : _request, child: _busy ? _spinner(t('Sending…')) : Text(t('Send code'))),
      ErrorNote(_error),
    ],
  );

  Widget _codeStep() => Column(
    key: const ValueKey('code'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(t('Enter your code'), style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 10),
      SentTo(_sentTo, testCode: _testCode, onUse: (c) => setState(() => _code.text = c)),
      const SizedBox(height: 12),
      Notice(
        tone: _isNew ? Tone.sun : Tone.info,
        icon: _isNew ? Icons.person_add_alt_1_rounded : Icons.waving_hand_rounded,
        child: Text(
          t(_isNew ? 'New here? Your account is created when you confirm the code.' : 'Welcome back! Enter the code to sign in.'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ),
      const SizedBox(height: 16),
      FieldLabel(t('6-digit code')),
      CodeField(
        controller: _code,
        onCompleted: (_) {
          setState(() {});
          if (_isNew) {
            _nameFocus.requestFocus();
          } else {
            _verify();
          }
        },
      ),
      if (_isNew) ...[
        const SizedBox(height: 16),
        Field(
          label: t('Full name exactly as on NIDA'),
          hint: t('Cash is later paid only to a wallet or account in this name.'),
          child: TextField(
            controller: _name,
            focusNode: _nameFocus,
            textCapitalization: TextCapitalization.characters,
            autofillHints: const [AutofillHints.name],
            style: const TextStyle(fontWeight: FontWeight.w800, color: Kz.ink),
            decoration: const InputDecoration(hintText: 'AMINA JUMA MRISHO'),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _verify(),
          ),
        ),
      ],
      const SizedBox(height: 20),
      ListenableBuilder(
        listenable: _code,
        builder: (_, _) =>
            FilledButton(onPressed: _busy || _code.text.length != 6 ? null : _verify, child: _busy ? _spinner(t('Verifying…')) : Text(t('Continue'))),
      ),
      ErrorNote(_error),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(t('Change number')),
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _phoneSent = null;
                      _error = null;
                    }),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(_cooldown > 0 ? t('Resend in {s}s', {'s': _cooldown}) : t('Resend code'), overflow: TextOverflow.ellipsis),
              onPressed: _busy || _cooldown > 0 ? null : () => _request(resend: true),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _spinner(String label) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)),
      const SizedBox(width: 10),
      Text(label),
    ],
  );
}
