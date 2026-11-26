import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Web /app/loans: each loan with its instalments, control numbers and paid / overdue status.
class LoansScreen extends StatefulWidget {
  const LoansScreen({super.key});

  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  List<Map<String, dynamic>>? _loans;
  String? _error;

  static const _statusLabel = {
    'requested': 'Requested',
    'ops_released': 'Approved by operations',
    'finance_made': 'Payment in progress',
    'disbursed': 'Active',
    'closed': 'Repaid',
    'rejected': 'Not paid',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Session.instance.api.get('me/loans');
      if (mounted) {
        setState(() {
          _loans = (r['loans'] as List? ?? []).whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  static bool _late(Map<String, dynamic> i) {
    final due = DateTime.tryParse('${i['due_date']}');
    final today = DateTime.now();
    return i['status'] != 'paid' && due != null && due.isBefore(DateTime(today.year, today.month, today.day));
  }

  static (Color, Color) _tone(String status) => switch (status) {
    'disbursed' => (Kz.brand100, Kz.blue700),
    'closed' => (const Color(0xFFD1FAE5), const Color(0xFF065F46)),
    'rejected' => (const Color(0xFFFEE2E2), const Color(0xFF991B1B)),
    _ => (Kz.sun200, Kz.blueDeep),
  };

  @override
  Widget build(BuildContext context) {
    final loans = _loans;
    return ListenableBuilder(
      listenable: Session.instance, // re-render on language change
      builder: (context, _) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          children: [
            PageTitle(t('My loans')),
            if (loans == null && _error == null)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null) ErrorNote(_error),
            if (loans != null && loans.isEmpty)
              KzCard(
                child: Column(
                  children: [
                    const Icon(Icons.receipt_long_outlined, size: 44, color: Kz.brand300),
                    const SizedBox(height: 8),
                    Text(
                      '${t('No loans yet.')} ${t('Request cash')} ${t('once your limit is active.')}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Kz.muted),
                    ),
                  ],
                ),
              ),
            for (final l in loans ?? <Map<String, dynamic>>[]) ...[_loan(l), const SizedBox(height: 14)],
          ],
        ),
      ),
    );
  }

  Widget _loan(Map<String, dynamic> l) {
    final status = '${l['status']}';
    final (bg, fg) = _tone(status);
    final instalments = (l['instalments'] as List? ?? []).whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
    return KzCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l['reference']} · ${date(l['created_at'])}',
                      style: const TextStyle(fontSize: 12, color: Kz.muted, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      tzs(l['principal']),
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Kz.ink),
                    ),
                    Text(
                      '${t('To')} ${t(payoutChannels['${l['payout_channel']}'] ?? '${l['payout_channel']}')} ${l['payout_account'] ?? ''} · ${t('${l['purpose'] ?? ''}')}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Pill(t(_statusLabel[status] ?? humanizeRaw(status)), bg: bg, fg: fg),
                  if (status == 'disbursed') ...[
                    const SizedBox(height: 8),
                    Text(t('Outstanding'), style: const TextStyle(fontSize: 11.5, color: Kz.muted)),
                    Text(
                      tzs(l['outstanding']),
                      style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink),
                    ),
                  ],
                ],
              ),
            ],
          ),
          if (instalments.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final i in instalments) _instalment(i),
            if (status == 'disbursed')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  t('Pay with M-Pesa, Airtel Money, Mixx by Yas or your bank using the control number. Payments are matched automatically.'),
                  style: const TextStyle(fontSize: 12, color: Kz.muted),
                ),
              ),
          ] else if (status != 'rejected') ...[
            const SizedBox(height: 10),
            Notice(
              icon: Icons.hourglass_top_rounded,
              child: Text(
                t('Your request is being processed: loan operations checks the payout gates, then finance pays (maker and checker).'),
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ] else if ('${l['blocked_reason'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 10),
            Notice(tone: Tone.bad, child: Text(t('${l['blocked_reason']}'))),
          ],
        ],
      ),
    );
  }

  Widget _instalment(Map<String, dynamic> i) {
    final paid = i['status'] == 'paid';
    final late = _late(i);
    final (bg, fg) = paid
        ? (const Color(0xFFD1FAE5), const Color(0xFF065F46))
        : late
        ? (const Color(0xFFFEE2E2), const Color(0xFF991B1B))
        : (Kz.brand100, Kz.blue700);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: late ? Kz.badSoft : Kz.brand50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: late ? const Color(0xFFFECACA) : Colors.transparent),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: paid ? Kz.ok : (late ? Kz.bad : Kz.blue),
            child: paid
                ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                : Text(
                    '${i['number']}',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tzs(i['amount']),
                  style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink),
                ),
                Text('${t('Due')} ${date(i['due_date'])}', style: const TextStyle(fontSize: 12, color: Kz.muted)),
                if ('${i['control_number'] ?? ''}'.isNotEmpty)
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: '${i['control_number']}'));
                      toast(context, '${t('Control number')}: ${i['control_number']}');
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${i['control_number']}',
                          style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w800, color: Kz.blue700, fontSize: 13),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.copy_rounded, size: 13, color: Kz.blue),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Pill(late ? t('Overdue') : humanize('${i['status']}'), bg: bg, fg: fg),
        ],
      ),
    );
  }
}
