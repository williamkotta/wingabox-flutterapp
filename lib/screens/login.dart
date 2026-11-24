import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Phone number → 6-digit SMS OTP → name exactly as on NIDA (new customers).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _name = TextEditingController();
  String? _sentTo;
  bool _isNew = false;
  String? _devCode;
  bool _busy = false;

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      final r = await Session.instance.api.post('auth/otp/request', {'phone': _phone.text});
      setState(() {
        _sentTo = '${r['phone']}';
        _isNew = r['is_new'] == true;
        _devCode = r['dev_code'] as String?;
      });
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    setState(() => _busy = true);
    final s = Session.instance;
    try {
      final r = await s.api.post('auth/otp/verify', {
        'phone': _sentTo,
        'code': _code.text,
        if (_isNew) 'name': _name.text,
        'language': s.language,
        'device': 'mobile',
      });
      await s.signIn('${r['token']}', r['user'] as Map<String, dynamic>);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: kzAppBar(title: const KzLogo(inverse: true, size: 34)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(_sentTo == null ? t('phone_title') : t('enter_code'), style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(_sentTo == null ? t('phone_hint') : 'SMS → $_sentTo'),
          const SizedBox(height: 24),
          if (_sentTo == null) ...[
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(prefixText: '+255  ', labelText: 'Phone', hintText: '712 345 678'),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? '…' : t('send_code'))),
          ] else ...[
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 12),
              decoration: const InputDecoration(counterText: ''),
            ),
            if (_devCode != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Development code: $_devCode', style: const TextStyle(color: Kz.muted)),
              ),
            if (_isNew) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: t('nida_name')),
              ),
              const SizedBox(height: 6),
              const Text('Cash is later paid only to a wallet or account in this name.', style: TextStyle(color: Kz.muted, fontSize: 12)),
            ],
            const SizedBox(height: 20),
            FilledButton(onPressed: _busy ? null : _verify, child: Text(_busy ? '…' : t('continue'))),
            TextButton(onPressed: () => setState(() => _sentTo = null), child: const Text('Change number')),
          ],
        ],
      ),
    );
  }
}
