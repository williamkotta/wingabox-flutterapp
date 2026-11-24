import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import 'apply.dart';
import 'cash.dart';
import 'contract.dart';
import 'loans.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: kzAppBar(
        title: const KzLogo(inverse: true, size: 34),
        actions: [IconButton(tooltip: t('sign_out'), icon: const Icon(Icons.logout_rounded), onPressed: () => Session.instance.signOut())],
      ),
      body: _tab == 0 ? const _Dashboard() : const LoansScreen(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        indicatorColor: Kz.yellow,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_rounded), label: t('home')),
          NavigationDestination(icon: const Icon(Icons.receipt_long_rounded), label: t('loans')),
        ],
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard();

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)).then((_) => Session.instance.refresh());

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        final s = Session.instance;
        final a = s.application;
        final first = '${s.user?['name'] ?? ''}'.split(' ').first;
        return RefreshIndicator(
          onRefresh: s.refresh,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text('Habari, $first 👋', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 16),
              if (a == null) _start(context) else ..._application(context, a),
            ],
          ),
        );
      },
    );
  }

  Widget _start(BuildContext context) => Section(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: Kz.blue,
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('tagline'),
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(t('keep_driving'), style: const TextStyle(color: Kz.tint)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: FilledButton(style: Kz.sunButton(), onPressed: () => _open(context, const ApplyScreen()), child: Text(t('start_application'))),
        ),
      ],
    ),
  );

  List<Widget> _application(BuildContext context, Map<String, dynamic> a) {
    final stage = '${a['stage']}';
    final idx = stage == 'info_requested' ? 1 : stageOrder.indexOf(stage);
    final pre = (a['vehicle']?['pre_check']) as Map<String, dynamic>?;
    final security = a['security'] as Map<String, dynamic>?;
    final checklist = a['checklist'] as Map<String, dynamic>?;

    return [
      Section(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('${a['reference']}', style: Theme.of(context).textTheme.titleLarge)),
                Pill(
                  stageLabels[stage] ?? stage,
                  bg: stage == 'rejected' ? const Color(0xFFFDE2DD) : Kz.tint,
                  fg: stage == 'rejected' ? Kz.bad : Kz.blue,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (var i = 0; i < stageOrder.length; i++)
                  Expanded(
                    child: Container(
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(color: i <= idx ? Kz.blue : Kz.line, borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ..._next(context, a, stage, pre, security),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (checklist != null && !['active', 'closed', 'rejected'].contains(stage))
        Section(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bank statement',
                style: TextStyle(fontWeight: FontWeight.w900, color: Kz.blueDeep),
              ),
              const SizedBox(height: 6),
              Text(
                'Ask your bank to email a 6-month statement to ${checklist['statements_inbox']} with reference ${a['reference']}. Uploaded PDFs are rejected.',
              ),
              const SizedBox(height: 8),
              Text(
                checklist['statement_received'] == true ? '✓ Statement received' : 'Waiting for your bank…',
                style: TextStyle(fontWeight: FontWeight.w800, color: checklist['statement_received'] == true ? Kz.ok : Kz.muted),
              ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      Section(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Timeline',
              style: TextStyle(fontWeight: FontWeight.w900, color: Kz.blueDeep),
            ),
            const SizedBox(height: 8),
            for (final e in (a['events'] as List? ?? []).cast<Map<String, dynamic>>())
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.circle, size: 10, color: Kz.blue),
                minLeadingWidth: 12,
                title: Text(humanize('${e['event']}'), style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('${e['message'] ?? ''}\n${date(e['created_at'] as String?, 'd MMM, HH:mm')}'),
              ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _next(BuildContext context, Map<String, dynamic> a, String stage, Map<String, dynamic>? pre, Map<String, dynamic>? security) {
    switch (stage) {
      case 'draft':
        return [
          if (pre != null && pre['passed'] == false) ...[
            const Text(
              'Pre-check needs attention',
              style: TextStyle(fontWeight: FontWeight.w900, color: Kz.bad),
            ),
            for (final f in (pre['failures'] as List)) Text('• $f'),
            const SizedBox(height: 10),
          ] else
            Text('${(a['checklist']?['missing'] as List?)?.length ?? 0} item(s) still missing.'),
          const SizedBox(height: 10),
          FilledButton(onPressed: () => _open(context, const ApplyScreen()), child: Text(t('continue_application'))),
        ];
      case 'info_requested':
        return [
          const Text(
            'Your credit officer needs more information',
            style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB45309)),
          ),
          Text('${a['info_request'] ?? ''}'),
          const SizedBox(height: 10),
          FilledButton(onPressed: () => _open(context, const ApplyScreen()), child: Text(t('continue_application'))),
        ];
      case 'contract_sent':
        return [
          Text(
            '🎉 Approved for ${tzs(a['approved_limit'])}',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Kz.blueDeep),
          ),
          const SizedBox(height: 10),
          FilledButton(style: Kz.sunButton(), onPressed: () => _open(context, const ContractScreen()), child: Text(t('sign_contract'))),
        ];
      case 'security':
        return [
          const Text(
            'Securing your vehicle',
            style: TextStyle(fontWeight: FontWeight.w900, color: Kz.blueDeep),
          ),
          Text('${security?['title_added_at'] != null ? '✅' : '⏳'} Kuza added to the TRA title'),
          Text('${security?['gps_live_at'] != null ? '✅' : '⏳'} GPS tracker fitted and live'),
        ];
      case 'active':
        return [
          Text(
            t('available_limit'),
            style: const TextStyle(color: Kz.muted, fontWeight: FontWeight.w700),
          ),
          Text(
            tzs(a['available_limit']),
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Kz.blue),
          ),
          const SizedBox(height: 10),
          FilledButton(style: Kz.sunButton(), onPressed: () => _open(context, const CashScreen()), child: Text(t('request_cash'))),
        ];
      case 'rejected':
        return [Text('${a['rejection_reason'] ?? 'Not approved.'}', style: const TextStyle(color: Kz.bad))];
      case 'closed':
        return [const Text('Closed — your title has been released and your clearance letter sent.')];
      default:
        const help = {
          'credit_review': 'A credit officer is checking your identity, credit bureau, bank statement and employer letter.',
          'inspection': 'A Kuza technician will contact you to inspect the vehicle (fee TZS 20,000).',
          'valuation': 'Our valuer is confirming the value of your vehicle.',
          'committee': 'The Loan Committee is reviewing your case. Two of three approvals are needed.',
        };
        return [
          Text(help[stage] ?? ''),
          if (a['pre_approved_limit'] != null) ...[
            const SizedBox(height: 8),
            Text('Pre-approved up to ${tzs(a['pre_approved_limit'])}', style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ];
    }
  }
}
