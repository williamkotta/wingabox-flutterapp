import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Flow phase 6: amount within limit, purpose, payout account in the NIDA name, full cost preview, OTP confirmation.
class CashScreen extends StatefulWidget {
  const CashScreen({super.key});

  @override
  State<CashScreen> createState() => _CashScreenState();
}

class _CashScreenState extends State<CashScreen> {
  final s = Session.instance;
  late double _amount;
  String _channel = 'mpesa';
  String _purpose = 'Business stock';
  final _account = TextEditingController();
  final _name = TextEditingController();
  final _bank = TextEditingController();
  final _code = TextEditingController();
  bool _otpSent = false;
  bool _busy = false;
  String? _devCode;

  static const channels = {'mpesa': 'M-Pesa', 'airtel_money': 'Airtel Money', 'mixx_by_yas': 'Mixx by Yas', 'halopesa': 'HaloPesa', 'bank': 'Bank'};
  static const purposes = ['Business stock', 'School fees', 'Medical', 'Construction', 'Emergency', 'Vehicle repair', 'Other'];

  int get limit => asInt(s.application?['available_limit']);
  // Signed contract terms win over today's product settings (admins can change those at runtime).
  Map<String, dynamic>? get contract => s.application?['contract'] as Map<String, dynamic>?;
  double get rate => double.tryParse('${contract?['monthly_rate'] ?? s.product?['monthly_rate'] ?? 10}') ?? 10;
  int get term => asInt(contract?['term_months'] ?? s.product?['term_months'] ?? 3);
  int get principal => (_amount / 100000).round() * 100000;
  int get interest => (principal * rate * term / 100).round();
  int get total => principal + interest;
  int get instalment => (total / term).ceil();

  @override
  void initState() {
    super.initState();
    _amount = (limit < 1000000 ? limit : 1000000).toDouble();
    _name.text = '${s.profile['nida_name'] ?? ''}';
    _account.text = '${s.user?['phone'] ?? ''}'.replaceFirst('+255', '0');
  }

  Future<void> _sendOtp() async {
    setState(() => _busy = true);
    try {
      final r = await s.api.post('me/applications/${s.application!['id']}/cash/otp');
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

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await s.api.post('me/applications/${s.application!['id']}/cash', {
        'amount': principal,
        'purpose': _purpose,
        'payout_channel': _channel,
        'payout_account': _account.text.trim(),
        'payout_name': _name.text.trim(),
        if (_channel == 'bank') 'payout_bank': _bank.text.trim(),
        'code': _code.text,
      });
      if (mounted) {
        toast(context, 'Request sent. Loan operations checks it, then finance pays you.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        toast(context, errorText(e), error: true);
        setState(() => _otpSent = false);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: kzAppBar(title: const Text('Request cash')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Section(
            color: Kz.blue,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Available limit',
                  style: TextStyle(color: Kz.tint, fontWeight: FontWeight.w700),
                ),
                Text(
                  tzs(limit),
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Kz.yellow),
                ),
                Text(
                  '${rate.toStringAsFixed(rate % 1 == 0 ? 0 : 1)}% per month · $term months · product max ${tzs(s.product?['max_loan'], short: true)}',
                  style: const TextStyle(color: Kz.tint, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(tzs(principal), style: Theme.of(context).textTheme.headlineMedium),
          if (limit >= 100000)
            Slider(
              value: _amount.clamp(100000, limit.toDouble()),
              min: 100000,
              max: limit.toDouble(),
              divisions: limit > 100000 ? (limit - 100000) ~/ 100000 : null,
              onChanged: (v) => setState(() => _amount = v),
            ),
          DropdownButtonFormField<String>(
            initialValue: _purpose,
            decoration: const InputDecoration(labelText: 'Purpose'),
            items: [for (final p in purposes) DropdownMenuItem(value: p, child: Text(p))],
            onChanged: (v) => setState(() => _purpose = v ?? _purpose),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in channels.entries)
                ChoiceChip(
                  label: Text(
                    c.value,
                    style: TextStyle(fontWeight: FontWeight.w800, color: _channel == c.key ? Colors.white : Kz.blue),
                  ),
                  selected: _channel == c.key,
                  selectedColor: Kz.blue,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _channel = c.key),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_channel == 'bank') ...[
            TextField(
              controller: _bank,
              decoration: const InputDecoration(labelText: 'Bank (CRDB, NMB, NBC…)'),
            ),
            const SizedBox(height: 10),
          ],
          TextField(
            controller: _account,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: _channel == 'bank' ? 'Account number' : 'Wallet number'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Account name (must match NIDA)'),
          ),
          const SizedBox(height: 14),
          Section(
            color: Kz.blueDeep,
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white, fontFamily: 'Nunito'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${tzs(principal)} cash + ${tzs(interest)} interest'),
                  Text(
                    tzs(total),
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Kz.yellow),
                  ),
                  Text('$term × ${tzs(instalment)} monthly'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (!_otpSent)
            FilledButton(
              style: Kz.sunButton(),
              onPressed: _busy || principal < 100000 || principal > limit ? null : _sendOtp,
              child: const Text('Confirm request'),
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
            FilledButton(style: Kz.sunButton(), onPressed: _busy ? null : _submit, child: const Text('Send request')),
          ],
        ],
      ),
    );
  }
}
