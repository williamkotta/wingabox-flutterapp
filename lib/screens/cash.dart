import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Web /app/cash: amount within the limit, purpose, payout account in the NIDA name,
/// repayment schedule, then confirm with a one-time code.
class CashScreen extends StatefulWidget {
  const CashScreen({super.key});

  @override
  State<CashScreen> createState() => _CashScreenState();
}

class _CashScreenState extends State<CashScreen> {
  final s = Session.instance;
  int _amount = 1000000;
  String _channel = 'mpesa';
  String _purpose = 'Business stock';
  final _amountText = TextEditingController();
  final _account = TextEditingController();
  final _name = TextEditingController();
  final _bank = TextEditingController();
  final _code = TextEditingController();
  bool _otpSent = false;
  List<Map<String, dynamic>> _sentTo = [];
  bool _busy = false;

  static const _purposes = ['Business stock', 'School fees', 'Medical', 'Construction', 'Emergency', 'Vehicle repair', 'Other'];
  static const _step = 100000;

  Map<String, dynamic>? get a => s.application;
  int get limit => asInt(a?['available_limit']);
  // Signed contract terms win over today's product settings (admins can change those at runtime).
  Map<String, dynamic>? get contract => a?['contract'] as Map<String, dynamic>?;
  num get rate => num.tryParse('${contract?['monthly_rate'] ?? s.product?['monthly_rate'] ?? 10}') ?? 10;
  int get term => asInt(contract?['term_months'] ?? s.product?['term_months'] ?? 3);
  int get interest => (_amount * rate * term / 100).round();
  int get total => _amount + interest;

  List<(int, DateTime, int)> get schedule {
    final inst = (total / term).ceil();
    final now = DateTime.now();
    return [for (var i = 0; i < term; i++) (i + 1, DateTime(now.year, now.month + i + 1, now.day), i < term - 1 ? inst : total - inst * (term - 1))];
  }

  bool get _valid =>
      _amount >= _step &&
      _amount <= limit &&
      _account.text.trim().isNotEmpty &&
      _name.text.trim().isNotEmpty &&
      (_channel != 'bank' || _bank.text.trim().isNotEmpty);

  @override
  void initState() {
    super.initState();
    _setAmount(limit < 1000000 ? limit : 1000000);
    _name.text = '${s.profile['nida_name'] ?? ''}';
    _account.text = '${s.user?['phone'] ?? ''}'.replaceFirst('+255', '0');
    for (final c in [_account, _name, _bank]) {
      c.addListener(() => setState(() {}));
    }
  }

  void _setAmount(int v, {bool fromText = false}) {
    _amount = v.clamp(0, limit);
    if (!fromText) _amountText.text = '$_amount';
    setState(() {});
  }

  Future<void> _sendOtp() async {
    setState(() => _busy = true);
    try {
      final r = await s.api.post('me/applications/${a!['id']}/cash/otp');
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

  Future<void> _submit() async {
    if (_code.text.length != 6 || _busy) return;
    setState(() => _busy = true);
    try {
      await s.api.post('me/applications/${a!['id']}/cash', {
        'amount': _amount,
        'purpose': _purpose,
        'payout_channel': _channel,
        'payout_account': _account.text.trim(),
        'payout_name': _name.text.trim().toUpperCase(),
        'payout_bank': _channel == 'bank' ? _bank.text.trim() : null,
        'code': _code.text,
      });
      if (mounted) {
        toast(context, t('Request sent. Loan operations will check it and finance will pay you.'));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        toast(context, errorText(e), error: true);
        setState(() {
          _otpSent = false;
          _code.clear();
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: kzAppBar(title: Text(t('Request cash'))),
      body: a?['stage'] != 'active' ? _notActive() : _form(),
    );
  }

  Widget _notActive() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      KzCard(
        edge: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('Cash requests open once your limit is active.'),
              style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(t('That happens after approval, contract signing, the TRA title update and GPS installation.')),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(context), child: Text(t('See my progress'))),
          ],
        ),
      ),
    ],
  );

  Widget _form() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
    children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(gradient: Kz.headerGradient, borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('Available limit'),
              style: const TextStyle(color: Kz.brand200, fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
            Text(
              tzs(limit),
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Kz.yellow),
            ),
            Text(
              '${t('Approved limit')} ${tzs(a!['approved_limit'])} · ${t('product max TZS 10M')}',
              style: const TextStyle(color: Kz.brand100, fontSize: 12),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      KzCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FieldLabel(t('Amount')),
            Text(
              tzs(_amount),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Kz.ink),
            ),
            if (limit > _step)
              Slider(
                value: _amount.clamp(_step, limit).toDouble(),
                min: _step.toDouble(),
                max: limit.toDouble(),
                divisions: (limit - _step) ~/ _step > 0 ? (limit - _step) ~/ _step : null,
                label: tzs(_amount, short: true),
                onChanged: (v) => _setAmount((v / _step).round() * _step),
              ),
            TextField(
              controller: _amountText,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(prefixText: 'TZS  '),
              onChanged: (v) => _setAmount(int.tryParse(v) ?? 0, fromText: true),
            ),
            if (_amount < _step || _amount > limit)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${tzs(_step)} – ${tzs(limit)}',
                  style: const TextStyle(color: Kz.bad, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            const SizedBox(height: 16),
            Field(
              label: t('Purpose'),
              child: DropdownButtonFormField<String>(
                initialValue: _purpose,
                isExpanded: true,
                items: [for (final p in _purposes) DropdownMenuItem(value: p, child: Text(t(p)))],
                onChanged: (v) => setState(() => _purpose = v ?? _purpose),
              ),
            ),
            const SizedBox(height: 16),
            FieldLabel(t('Send cash to')),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 3.6,
              children: [
                for (final c in payoutChannels.entries.where((e) => e.key != 'employer_deduction'))
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _channel = c.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _channel == c.key ? Kz.brand50 : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(width: 2, color: _channel == c.key ? Kz.blue : Kz.line),
                      ),
                      child: Text(
                        t(c.value),
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: _channel == c.key ? Kz.blue700 : Kz.muted),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_channel == 'bank') ...[
              Field(
                label: t('Bank'),
                child: TextField(
                  controller: _bank,
                  decoration: InputDecoration(hintText: t('CRDB, NMB, NBC…')),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Field(
              label: t(_channel == 'bank' ? 'Account number' : 'Wallet number'),
              child: TextField(controller: _account, keyboardType: TextInputType.number),
            ),
            const SizedBox(height: 14),
            Field(
              label: t('Account name'),
              hint: '${t('Must match your NIDA name')}: ${s.profile['nida_name'] ?? '—'}',
              child: TextField(controller: _name, textCapitalization: TextCapitalization.characters),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _offer(),
    ],
  );

  Widget _offer() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Kz.blueDeep, borderRadius: BorderRadius.circular(16)),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Colors.white),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('Loan offer'),
            style: const TextStyle(color: Kz.brand200, fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(t('{cash} cash + {interest} interest', {'cash': tzs(_amount), 'interest': tzs(interest)})),
          Text(
            tzs(total),
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Kz.yellow),
          ),
          const SizedBox(height: 14),
          Text(
            t('Repayment'),
            style: const TextStyle(color: Kz.brand200, fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 6),
          for (final (n, due, amount) in schedule)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                children: [
                  Expanded(child: Text('${t('Instalment')} $n · ${date(due)}', style: const TextStyle(fontSize: 13.5))),
                  Text(tzs(amount), style: const TextStyle(fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          const SizedBox(height: 16),
          if (!_otpSent)
            FilledButton(style: Kz.sunButton(), onPressed: _busy || !_valid ? null : _sendOtp, child: Text(t(_busy ? 'Sending…' : 'Confirm request')))
          else ...[
            SentTo(_sentTo, inverse: true),
            const SizedBox(height: 10),
            CodeField(controller: _code, onCompleted: (_) => _submit()),
            const SizedBox(height: 10),
            ListenableBuilder(
              listenable: _code,
              builder: (_, _) => FilledButton(
                style: Kz.sunButton(),
                onPressed: _busy || _code.text.length != 6 ? null : _submit,
                child: Text(t(_busy ? 'Sending…' : 'Send')),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
