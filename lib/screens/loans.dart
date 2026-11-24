import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Flow phase 7: instalments, control numbers, paid status.
class LoansScreen extends StatefulWidget {
  const LoansScreen({super.key});

  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  List<Map<String, dynamic>>? _loans;

  static const statusLabel = {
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
      setState(() => _loans = (r['loans'] as List).cast<Map<String, dynamic>>());
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loans = _loans;
    if (loans == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('My loans', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 12),
          if (loans.isEmpty) const Section(child: Text('No loans yet. Request cash once your limit is active.')),
          for (final l in loans) ...[
            Section(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${l['reference']}',
                          style: const TextStyle(color: Kz.muted, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Pill(statusLabel['${l['status']}'] ?? '${l['status']}'),
                    ],
                  ),
                  Text(tzs(l['principal']), style: Theme.of(context).textTheme.headlineMedium),
                  if (l['status'] == 'disbursed') Text('Outstanding ${tzs(l['outstanding'])}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  for (final i in (l['instalments'] as List).cast<Map<String, dynamic>>())
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Kz.paper, borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 13,
                            backgroundColor: i['status'] == 'paid' ? Kz.ok : Kz.blue,
                            child: Text(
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
                                  '${tzs(i['amount'])} · due ${date(i['due_date'] as String?)}',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                                Text('Control no. ${i['control_number']}', style: const TextStyle(color: Kz.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          Text(
                            humanize('${i['status']}'),
                            style: TextStyle(fontWeight: FontWeight.w800, color: i['status'] == 'paid' ? Kz.ok : Kz.muted),
                          ),
                        ],
                      ),
                    ),
                  if (l['status'] == 'disbursed')
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Pay with M-Pesa, Airtel Money, Mixx by Yas or bank using the control number. Reminders arrive 7 and 3 days before and on the due date.',
                        style: TextStyle(fontSize: 12, color: Kz.muted),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
