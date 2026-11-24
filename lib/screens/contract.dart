import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../widgets/signature_pad.dart';

/// Flow phase 5: read the loan + vehicle security agreement, sign with a finger, confirm with an SMS OTP.
class ContractScreen extends StatefulWidget {
  const ContractScreen({super.key});

  @override
  State<ContractScreen> createState() => _ContractScreenState();
}

class _ContractScreenState extends State<ContractScreen> {
  final s = Session.instance;
  final _sig = SignatureController();
  final _code = TextEditingController();
  final _padKey = GlobalKey();
  bool _agree = false;
  bool _otpSent = false;
  bool _busy = false;
  String? _devCode;

  Future<void> _sendOtp() async {
    setState(() => _busy = true);
    try {
      final r = await s.api.post('me/applications/${s.application!['id']}/contract/otp');
      setState(() {
        _otpSent = true;
        _devCode = r['dev_code'] as String?;
      });
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sign() async {
    setState(() => _busy = true);
    try {
      final size = (_padKey.currentContext!.findRenderObject() as RenderBox).size;
      final image = await _sig.toDataUrl(size);
      final r = await s.api.post('me/applications/${s.application!['id']}/contract/sign', {
        'signature_image': image,
        'code': _code.text,
        'agree': true,
        'device': 'KUZA mobile app',
      });
      s.setApplication(r['application'] as Map<String, dynamic>);
      if (mounted) {
        toast(context, 'Contract signed. A copy has been sent by SMS and email.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = s.application!;
    final c = a['contract'] as Map<String, dynamic>;
    final v = a['vehicle'] as Map<String, dynamic>? ?? {};
    final rate = double.tryParse('${c['monthly_rate']}')?.toStringAsFixed(0) ?? '10';
    return Scaffold(
      appBar: kzAppBar(title: const Text('Your contract')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Section(
            color: Kz.blue,
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white, fontFamily: 'Nunito'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Credit limit',
                    style: TextStyle(color: Kz.tint, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    tzs(c['limit_amount']),
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Kz.yellow),
                  ),
                  Text('$rate% per month flat · ${c['term_months']} months · ${c['term_months']} instalments'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Section(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Loan and vehicle security agreement · ${a['reference']}',
                  style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.blueDeep),
                ),
                const SizedBox(height: 8),
                Text(
                  '• Each cash request is a separate loan within your limit, never above TZS 10,000,000.\n'
                  '• Interest is $rate% per month flat for ${c['term_months']} months, repaid in equal monthly instalments.\n'
                  '• You pledge ${v['make'] ?? ''} ${v['model'] ?? ''}, plate ${v['plate_number'] ?? ''}. Kuza is added to the TRA title, holds the original card and fits a GPS tracker. You keep driving the vehicle.\n'
                  '• Cash is paid only to an account in your NIDA name.\n'
                  '• Late payment: reminders, calls, employer deduction (if consented), a 14-day notice and only then lawful recovery.\n'
                  '• When repaid you may keep the security for repeat loans or ask for title release and GPS removal.\n'
                  '• Your finger signature confirmed by SMS code is binding. Kuza records time, phone, device, location, OTP reference and a document hash.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SignaturePad(key: _padKey, controller: _sig),
          CheckboxListTile(
            value: _agree,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (v) => setState(() => _agree = v ?? false),
            title: const Text('I agree, including Kuza on the TRA title and the GPS tracker.'),
          ),
          if (!_otpSent)
            ListenableBuilder(
              listenable: _sig,
              builder: (_, _) =>
                  FilledButton(onPressed: _busy || !_agree || _sig.isEmpty ? null : _sendOtp, child: const Text('Confirm with SMS code')),
            )
          else ...[
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 10),
              decoration: const InputDecoration(counterText: '', labelText: 'SMS code'),
            ),
            if (_devCode != null) Text('Development code: $_devCode', style: const TextStyle(color: Kz.muted)),
            const SizedBox(height: 10),
            FilledButton(style: Kz.sunButton(), onPressed: _busy ? null : _sign, child: const Text('Sign contract')),
          ],
        ],
      ),
    );
  }
}
