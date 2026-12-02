import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import 'securing.dart';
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
  final _ticks = [false, false, false];
  bool get _agree => !_ticks.contains(false);
  bool _otpSent = false;
  List<Map<String, dynamic>> _sentTo = [];
  String? _testCode; // on-screen test mode only
  bool _busy = false;

  Future<void> _sendOtp() async {
    setState(() => _busy = true);
    try {
      final r = await s.api.post('me/applications/${s.application!['id']}/contract/otp');
      if (!mounted) return; // the screen was closed while the request was in flight
      setState(() {
        _sentTo = SentTo.parse(r['sent_to'], '${s.user?['phone'] ?? ''}');
        _testCode = r['test_code']?.toString();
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
        'device': 'WingaBox app (Android)',
        if (pos != null) 'latitude': pos.latitude,
        if (pos != null) 'longitude': pos.longitude,
      });
      s.setApplication(r['application'] as Map<String, dynamic>);
      if (mounted) {
        toast(context, t('Signed. WingaBox is now securing your car.'));
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SecuringScreen()));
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

  /// The storyboard's offer: loan, fees deducted, what the client receives, and the repayment plan.
  Widget _offer(Map<String, dynamic> a, Map<String, dynamic> c) {
    final o = a['offer'] as Map<String, dynamic>?;
    Widget row(String k, String v, {Color color = Kz.ink, double size = 14, bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(k, style: TextStyle(fontWeight: strong ? FontWeight.w900 : FontWeight.w500, color: Kz.body))),
          Text(v, style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: size)),
        ],
      ),
    );
    return KzCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(color: Kz.blue, borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
            child: Text(t('Approved! {amount}. Review and sign.', {'amount': tzs(c['limit_amount'])}), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                row(t('Loan amount'), tzs(c['limit_amount'])),
                row(t('Inspection · GPS · title'), '−${tzs(c['fees'])}', color: Kz.bad),
                const Divider(height: 8),
                row(t('You receive'), tzs(c['net_amount']), color: Kz.sun500, size: 22, strong: true),
                if (o != null) row(t('Repay'), '${o['term_months']} × ${tzs(o['instalment_amount'])}'),
              ],
            ),
          ),
        ],
      ),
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
        t('This agreement is between WINGABOX LTD ("WingaBox") and {name} (NIDA {nida}), the "Borrower", for application {ref}.', {
          'name': s.user?['name'],
          'nida': s.profile['nida_number'],
          'ref': a['reference'],
        }),
      ),
      (
        '1. Loan.',
        t('WingaBox lends {amount}. Fees of {fees} for inspection, GPS and title are deducted at payout, so the Borrower receives {net}.', {
          'amount': tzs(c['limit_amount']),
          'fees': tzs(c['fees']),
          'net': tzs(c['net_amount']),
        }),
      ),
      (
        '2. Cost.',
        t(
          'Interest is {rate}% per month flat for {term} months, repaid in {term} equal monthly instalments, each with its own control number.',
          {'rate': rateText, 'term': term},
        ),
      ),
      (
        '3. Security.',
        t(
          'The Borrower pledges the vehicle {vehicle}, plate {plate}, chassis {chassis}. After signing, WINGABOX is added on the TRA title, the vehicle e-card is held by WingaBox, and a GPS tracker is fitted and kept working. The Borrower keeps possession and use of the vehicle.',
          {'vehicle': '${v['make'] ?? ''} ${v['model'] ?? ''}'.trim(), 'plate': v['plate_number'], 'chassis': v['chassis_number']},
        ),
      ),
      (
        '4. Insurance.',
        t(
          'The vehicle stays comprehensively insured for the whole loan term, with WINGABOX LTD named beneficiary. If the car is stolen or written off, the insurer pays WingaBox to clear the loan and any balance is paid to the Borrower.',
        ),
      ),
      (
        '5. Payout.',
        t("Cash is paid only to {channel} {account} in the Borrower's NIDA name, and only when the title, insurance and GPS are all confirmed.", {
          'channel': t(payoutChannels[a['payout_channel']] ?? '${a['payout_channel'] ?? ''}'),
          'account': '${a['payout_account'] ?? ''}',
        }),
      ),
      (
        '6. Late payment.',
        t(
          'WingaBox sends reminders 7 and 3 days before each due date. Missed payments lead to calls and SMS, a visit and a formal 14-day notice; only after that notice, and with management approval, can the vehicle be recovered lawfully.',
        ),
      ),
      (
        '7. Release.',
        t('When the loan is fully repaid, WingaBox starts the TRA title release, removes the GPS tracker and issues a clearance letter.'),
      ),
      (
        '8. Electronic signature.',
        t(
          "The Borrower's signature, confirmed by a one-time SMS code, is binding. WingaBox records time, phone, device, location, OTP reference and a document hash.",
        ),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Text(t('Offer, contract & e-signature'), style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 14),
        _offer(a, c),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Kz.sun100, borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('After you sign, WingaBox will:'), style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.blueDeep)),
              const SizedBox(height: 6),
              Text('1. ${t('Add WINGABOX to the vehicle title')}'),
              Text('2. ${t('Ask your insurer to name WINGABOX beneficiary')}'),
              Text('3. ${t('Fit a GPS tracker, then pay you')}'),
            ],
          ),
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
          // Plain-language security terms: one tick per condition.
          for (final (i, text) in [
            'I agree that WINGABOX is added on my vehicle title until the loan is repaid.',
            'I agree that a GPS tracker is fitted and kept working until the loan is repaid.',
            'I agree that my insurer names WINGABOX beneficiary, and I have read the agreement above.',
          ].indexed)
            CheckboxListTile(
              value: _ticks[i],
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: _otpSent ? null : (v) => setState(() => _ticks[i] = v ?? false),
              title: Text(t(text), style: const TextStyle(fontSize: 13.5)),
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
            SentTo(_sentTo, testCode: _testCode, onUse: (c) => setState(() => _code.text = c)),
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
