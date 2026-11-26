import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../widgets/signature_pad.dart';

/// Web /app/contract: read the loan + vehicle security agreement, sign with a finger,
/// confirm with a one-time code.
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
  List<Map<String, dynamic>> _sentTo = [];
  bool _busy = false;

  Future<void> _sendOtp() async {
    setState(() => _busy = true);
    try {
      final r = await s.api.post('me/applications/${s.application!['id']}/contract/otp');
      setState(() {
        _sentTo = SentTo.parse(r['sent_to'], '${s.user?['phone'] ?? ''}');
        _otpSent = true;
      });
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Position?> _position() async {
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(timeLimit: Duration(seconds: 8)));
    } catch (_) {
      return null;
    }
  }

  Future<void> _sign() async {
    if (_code.text.length != 6 || _busy) return;
    setState(() => _busy = true);
    try {
      final size = (_padKey.currentContext!.findRenderObject() as RenderBox).size;
      final image = await _sig.toDataUrl(size);
      final pos = await _position();
      final r = await s.api.post('me/applications/${s.application!['id']}/contract/sign', {
        'signature_image': image,
        'code': _code.text,
        'agree': true,
        'device': 'KUZA app (Android)',
        if (pos != null) 'latitude': pos.latitude,
        if (pos != null) 'longitude': pos.longitude,
      });
      s.setApplication(r['application'] as Map<String, dynamic>);
      if (mounted) {
        toast(context, t('Contract signed. A copy has been sent to you.'));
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
    final a = s.application;
    final c = a?['contract'] as Map<String, dynamic>?;
    return Scaffold(
      appBar: kzAppBar(title: Text(t('Contract'))),
      body: a == null || c == null
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [KzCard(child: Text(t('No contract yet.')))],
            )
          : _contract(a, c),
    );
  }

  Widget _contract(Map<String, dynamic> a, Map<String, dynamic> c) {
    final v = a['vehicle'] as Map<String, dynamic>? ?? {};
    final rate = num.tryParse('${c['monthly_rate']}') ?? 10;
    final rateText = rate % 1 == 0 ? '${rate.toInt()}' : '$rate';
    final term = asInt(c['term_months']);
    final clauses = [
      (
        'Parties.',
        t('This agreement is between Kuza Capital ("Kuza") and {name} (NIDA {nida}), the "Borrower", for application {ref}.', {
          'name': s.user?['name'],
          'nida': s.profile['nida_number'],
          'ref': a['reference'],
        }),
      ),
      (
        '1. Credit limit.',
        t('Kuza grants a revolving limit of {limit}. Each cash request is a separate loan within this limit and never exceeds TZS 10,000,000.', {
          'limit': tzs(c['limit_amount']),
        }),
      ),
      (
        '2. Cost.',
        t(
          'Each loan carries interest of {rate}% per month flat for {term} months, repaid in {term} equal monthly instalments. The full cost is shown before every request.',
          {'rate': rateText, 'term': term},
        ),
      ),
      (
        '3. Security.',
        t(
          'The Borrower pledges the vehicle {vehicle}, plate {plate}, chassis {chassis}. The Borrower agrees that Kuza is registered on the TRA title, that the original registration card is held by Kuza, and that a GPS tracker is fitted and kept working. The Borrower keeps possession and use of the vehicle.',
          {'vehicle': '${v['make'] ?? ''} ${v['model'] ?? ''}'.trim(), 'plate': v['plate_number'], 'chassis': v['chassis_number']},
        ),
      ),
      ('4. Insurance.', t('The vehicle must remain comprehensively insured with Kuza noted as an interested party.')),
      ('5. Payouts.', t("Cash is paid only to a mobile money wallet or bank account in the Borrower's NIDA name.")),
      (
        '6. Late payment.',
        t(
          'Kuza sends reminders before and on each due date. Arrears may lead to calls, employer deduction where consented, a formal 14-day notice and, only after that notice ends, lawful recovery of the vehicle.',
        ),
      ),
      (
        '7. Release.',
        t(
          'When all loans are repaid, the Borrower may keep the security for repeat loans or request release; Kuza then starts the TRA title release and removes the GPS tracker, and issues a clearance letter.',
        ),
      ),
      (
        '8. Electronic signature.',
        t(
          "The Borrower's signature, confirmed by a one-time SMS code, is binding. Kuza records time, phone, device, location, OTP reference and a document hash.",
        ),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Text(t('Loan and vehicle security agreement'), style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 14),
        Column(
          children: [
            for (final pair in [
              [
                StatTile(label: t('Credit limit'), value: tzs(c['limit_amount'])),
                StatTile(label: t('Interest'), value: '$rateText% ${t('/ month flat')}'),
              ],
              [StatTile(label: t('Term'), value: '$term ${t('months')}'), StatTile(label: t('Instalments'), value: '$term ${t('equal')}')],
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: pair[0]),
                      const SizedBox(width: 8),
                      Expanded(child: pair[1]),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        KzCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (title, body) in clauses)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${t(title)} ',
                          style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink),
                        ),
                        TextSpan(text: body),
                      ],
                    ),
                    style: const TextStyle(fontSize: 13.5, height: 1.5),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (c['signed_at'] != null)
          Notice(
            tone: Tone.ok,
            icon: Icons.verified_rounded,
            child: Text(
              '${t('Signed')} ${date(c['signed_at'], 'd MMM y, HH:mm')} · ${c['otp_reference'] ?? ''}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          )
        else ...[
          SignaturePad(key: _padKey, controller: _sig),
          const SizedBox(height: 6),
          CheckboxListTile(
            value: _agree,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: _otpSent ? null : (v) => setState(() => _agree = v ?? false),
            title: Text(
              t('I have read and agree to the loan and vehicle security agreement, including Kuza on the title and the GPS tracker.'),
              style: const TextStyle(fontSize: 13.5),
            ),
          ),
          const SizedBox(height: 8),
          if (!_otpSent)
            ListenableBuilder(
              listenable: _sig,
              builder: (_, _) => FilledButton(
                onPressed: _busy || !_agree || _sig.isEmpty ? null : _sendOtp,
                child: Text(t(_busy ? 'Sending…' : 'Confirm with SMS code')),
              ),
            )
          else ...[
            SentTo(_sentTo),
            const SizedBox(height: 10),
            CodeField(controller: _code, onCompleted: (_) => _sign()),
            const SizedBox(height: 10),
            ListenableBuilder(
              listenable: _code,
              builder: (_, _) => FilledButton(
                style: Kz.sunButton(),
                onPressed: _busy || _code.text.length != 6 ? null : _sign,
                child: Text(t(_busy ? 'Signing…' : 'Sign')),
              ),
            ),
          ],
        ],
      ],
    );
  }
}
