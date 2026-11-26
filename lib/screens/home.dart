import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import 'apply.dart';
import 'cash.dart';
import 'contract.dart';
import 'loans.dart';
import 'notifications.dart';
import 'profile.dart';

/// Signed-in customer shell (web customer layout): header with language, notifications and
/// avatar; tabs for Home, My loans and Profile. Application, contract and cash open on top.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => Scaffold(
        appBar: kzAppBar(
          title: const KzLogo(inverse: true, size: 34),
          actions: [
            const LangToggle(inverse: true),
            IconButton(
              tooltip: t('Notifications'),
              onPressed: () => showNotifications(context),
              icon: Badge(
                isLabelVisible: s.unread > 0,
                label: Text('${s.unread > 9 ? '9+' : s.unread}'),
                backgroundColor: Kz.yellow,
                textColor: Kz.blueDeep,
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => setState(() => _tab = 2),
                child: Avatar(name: '${s.user?['name'] ?? ''}', url: mediaUrl(s.user?['avatar_url']), size: 34),
              ),
            ),
          ],
        ),
        body: IndexedStack(index: _tab, children: const [_Dashboard(), LoansScreen(), ProfileScreen()]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: t('Home')),
            NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              selectedIcon: const Icon(Icons.receipt_long_rounded),
              label: t('My loans'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: t('Profile'),
            ),
          ],
        ),
      ),
    );
  }
}

void openPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)).then((_) => Session.instance.refresh().catchError((_) {}));

class _Dashboard extends StatelessWidget {
  const _Dashboard();

  static const _stageHelp = {
    'credit_review': 'A credit officer is checking your identity, credit bureau, bank statement and employer letter.',
    'inspection': 'A Kuza technician will contact you to inspect the vehicle at your location (fee TZS 20,000).',
    'valuation': 'Our valuer is confirming the value of your vehicle.',
    'committee': 'The Loan Committee is reviewing your case. Two of three approvals are needed.',
  };

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    final a = s.application;
    return RefreshIndicator(
      onRefresh: () => s.refresh().catchError((e) {
        if (context.mounted) toast(context, errorText(e), error: true);
      }),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          PageTitle('${t('Hello, {name}', {'name': s.firstName})} 👋'),
          if (a == null) _start(context) else ..._application(context, a),
        ],
      ),
    );
  }

  Widget _start(BuildContext context) {
    final p = Session.instance.product;
    final rate = num.tryParse('${p?['monthly_rate'] ?? 10}') ?? 10;
    final term = asInt(p?['term_months'] ?? 3);
    return KzCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(gradient: Kz.headerGradient),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('Vehicle cash loan'),
                  style: const TextStyle(color: Kz.brand200, fontWeight: FontWeight.w800, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${t('Cash up to')} '),
                      TextSpan(
                        text: tzs(p?['max_loan'] ?? 10000000, short: true),
                        style: const TextStyle(color: Kz.yellow),
                      ),
                    ],
                  ),
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  rate == 10 && term == 3
                      ? t('10% per month · 3 months · you keep driving your vehicle.')
                      : '$rate% / ${t('month')} · $term ${t('months')}',
                  style: const TextStyle(color: Kz.brand100),
                ),
              ],
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(color: Kz.yellow),
            child: SizedBox(height: 4),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t('It takes about 15 minutes. Have your NIDA, vehicle card and income documents ready.')),
                const SizedBox(height: 14),
                FilledButton(style: Kz.sunButton(), onPressed: () => openPage(context, const ApplyScreen()), child: Text(t('Start application'))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _application(BuildContext context, Map<String, dynamic> a) {
    final stage = '${a['stage']}';
    final idx = stage == 'info_requested' ? 1 : stageOrder.indexOf(stage);
    final checklist = a['checklist'] as Map<String, dynamic>?;
    final (toneBg, toneFg) = stageTone(stage);
    final events = (a['events'] as List? ?? []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

    return [
      KzCard(
        edge: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FieldLabel(t('Application')),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${a['reference']}',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Kz.ink),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Pill(stageLabel(stage), bg: toneBg, fg: toneFg),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _Progress(index: idx),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Kz.brand50, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _next(context, a, stage)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (checklist != null && !['active', 'closed', 'rejected'].contains(stage)) ...[_statement(a, checklist), const SizedBox(height: 14)],
      if (events.isNotEmpty) _timeline(events),
    ];
  }

  Text _bold(String text, {Color color = Kz.ink, double size = 16}) => Text(
    text,
    style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: size),
  );

  List<Widget> _next(BuildContext context, Map<String, dynamic> a, String stage) {
    final pre = a['vehicle'] is Map ? (a['vehicle']['pre_check'] as Map<String, dynamic>?) : null;
    final security = a['security'] as Map<String, dynamic>?;
    switch (stage) {
      case 'draft':
        final missing = (a['checklist']?['missing'] as List?)?.length ?? 0;
        return [
          if (pre != null && pre['passed'] == false) ...[
            _bold(t('Pre-check needs attention'), color: Kz.bad),
            const SizedBox(height: 6),
            for (final f in (pre['failures'] as List? ?? [])) Text('• ${t('$f')}'),
          ] else ...[
            _bold(t('Finish uploading your information')),
            Text(t('{n} item(s) still missing.', {'n': missing})),
          ],
          const SizedBox(height: 12),
          FilledButton(onPressed: () => openPage(context, const ApplyScreen()), child: Text(t('Continue application'))),
        ];
      case 'info_requested':
        return [
          _bold(t('Your credit officer needs more information'), color: Kz.warn),
          const SizedBox(height: 4),
          Text(t('${a['info_request'] ?? ''}')),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => openPage(context, const ApplyScreen()), child: Text(t('Update and resubmit'))),
        ];
      case 'contract_sent':
        return [
          _bold('🎉 ${t('Approved for {amount}', {'amount': tzs(a['approved_limit'])})}', size: 18),
          const SizedBox(height: 4),
          Text(t('Read and sign your loan and vehicle security agreement.')),
          const SizedBox(height: 12),
          FilledButton(style: Kz.sunButton(), onPressed: () => openPage(context, const ContractScreen()), child: Text(t('Read & sign contract'))),
        ];
      case 'security':
        return [
          _bold(t('Securing your vehicle')),
          const SizedBox(height: 6),
          CheckRow(security?['title_added_at'] != null, t('Kuza added to the TRA title'), pending: true),
          CheckRow(security?['gps_live_at'] != null, t('GPS tracker fitted and live'), pending: true),
          const SizedBox(height: 6),
          Text(
            t("Legal will collect your original vehicle card. We'll SMS you when cash is ready to request."),
            style: const TextStyle(fontSize: 12, color: Kz.muted),
          ),
        ];
      case 'active':
        return [
          Text(
            t('Available to request'),
            style: const TextStyle(color: Kz.muted, fontWeight: FontWeight.w800, fontSize: 13),
          ),
          Text(
            tzs(a['available_limit']),
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Kz.blue700),
          ),
          const SizedBox(height: 12),
          FilledButton(style: Kz.sunButton(), onPressed: () => openPage(context, const CashScreen()), child: Text(t('Request cash'))),
        ];
      case 'rejected':
        return [
          _bold(t('Not approved'), color: Kz.bad),
          const SizedBox(height: 4),
          Text(t('${a['rejection_reason'] ?? ''}')),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => openPage(context, const ApplyScreen()), child: Text(t('Start a new application'))),
        ];
      case 'closed':
        return [
          _bold(t('Closed — your title has been released.')),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => openPage(context, const ApplyScreen()), child: Text(t('Start a new application'))),
        ];
      default:
        return [
          _bold(stageLabel(stage)),
          const SizedBox(height: 4),
          Text(t(_stageHelp[stage] ?? '')),
          if (a['pre_approved_limit'] != null) ...[
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${t('Pre-approved up to')} '),
                  TextSpan(
                    text: tzs(a['pre_approved_limit']),
                    style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink),
                  ),
                  TextSpan(text: ' ${t('(final limit set by the Loan Committee).')}'),
                ],
              ),
            ),
          ],
        ];
    }
  }

  Widget _statement(Map<String, dynamic> a, Map<String, dynamic> c) {
    final received = c['statement_received'] == true;
    final upload = c['statement_method'] == 'customer_upload';
    return KzCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_outlined, color: Kz.blue, size: 20),
              const SizedBox(width: 8),
              _bold(t('Bank statement')),
            ],
          ),
          const SizedBox(height: 8),
          if (upload)
            Text(t('Upload your last 6 months of statements in the Income step of your application.'))
          else ...[
            Text(t('Ask your bank to email a 6-month statement directly to:')),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(color: Kz.brand100, borderRadius: BorderRadius.circular(12)),
              child: SelectableText(
                '${c['statements_inbox'] ?? ''}',
                style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w800, color: Kz.blue700, fontSize: 13),
              ),
            ),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${t('Reference:')} '),
                  TextSpan(
                    text: '${a['reference']}',
                    style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            t(upload ? (received ? '✓ Statement uploaded' : 'Not uploaded yet') : (received ? '✓ Statement received' : 'Waiting for your bank…')),
            style: TextStyle(fontWeight: FontWeight.w800, color: received ? Kz.ok : Kz.muted),
          ),
          if (!upload) ...[
            const SizedBox(height: 6),
            Text(
              t("Uploaded PDFs are not accepted — only statements sent from your bank's own email domain."),
              style: const TextStyle(fontSize: 12, color: Kz.muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _timeline(List<Map<String, dynamic>> events) => KzCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _bold(t('Timeline')),
        const SizedBox(height: 12),
        for (var i = 0; i < events.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 18,
                  child: Column(
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: i == 0 ? Kz.blue : Kz.brand300,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: const [BoxShadow(color: Kz.brand200, spreadRadius: 1)],
                        ),
                      ),
                      if (i < events.length - 1) Expanded(child: Container(width: 2, color: Kz.brand200)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          humanize('${events[i]['event']}'),
                          style: const TextStyle(fontWeight: FontWeight.w800, color: Kz.ink),
                        ),
                        if ('${events[i]['message'] ?? ''}'.isNotEmpty) Text(t('${events[i]['message']}')),
                        Text(date(events[i]['created_at'], 'd MMM y, HH:mm'), style: const TextStyle(fontSize: 12, color: Kz.muted)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Eight-stage progress bar with labels, as on the web home page (4 per row on phones).
class _Progress extends StatelessWidget {
  const _Progress({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final perRow = c.maxWidth < 420 ? 4 : 8;
      final w = (c.maxWidth - (perRow - 1) * 6) / perRow;
      return Wrap(
        spacing: 6,
        runSpacing: 10,
        children: [
          for (var i = 0; i < stageOrder.length; i++)
            SizedBox(
              width: w,
              child: Column(
                children: [
                  Container(
                    height: 6,
                    decoration: BoxDecoration(color: i <= index ? Kz.blue : Kz.brand200, borderRadius: BorderRadius.circular(9)),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    stageLabel(stageOrder[i]),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(fontSize: 10.5, height: 1.15, fontWeight: FontWeight.w800, color: i == index ? Kz.blue700 : Kz.muted),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}
