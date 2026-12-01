import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import 'login.dart';

/// First screen for signed-out users: the website's landing hero, plus the language choice.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  @override
  void initState() {
    super.initState();
    final s = Session.instance;
    if (s.product == null) {
      // Public endpoint: live limit, rate and term set by admins. Falls back to the defaults offline.
      s.api.get('product').then((p) {
        s.product = p;
        if (mounted) setState(() {});
      }, onError: (_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final p = s.product;
        final max = asInt(p?['max_loan'] ?? 10000000);
        final rate = num.tryParse('${p?['monthly_rate'] ?? 10}') ?? 10;
        final term = asInt(p?['term_months'] ?? 3);
        final maxShort = tzs(max, short: true).replaceFirst('TZS ', '');
        return Scaffold(
          backgroundColor: Kz.blueDeep,
          // Same scene as the splash, so splash → welcome is one continuous screen.
          body: BrandBackdrop(
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: c.maxHeight - 36),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: KzLogo(inverse: true, size: 40),
                                ),
                              ),
                              SizedBox(width: 10),
                              LangToggle(inverse: true),
                            ],
                          ),
                          const Spacer(),
                          const SizedBox(height: 28),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Pill(
                              t('WINGABOX · Vehicle cash loans'),
                              bg: Kz.yellow,
                              fg: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: '${t('Cash against your car,')} '),
                                TextSpan(
                                  text: t('up to TZS {max}', {'max': maxShort}),
                                  style: const TextStyle(color: Kz.yellow),
                                ),
                              ],
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 36,
                              fontWeight: FontWeight.w900,
                              height: 1.08,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            t(
                              "Your car is the security and you keep driving it. Apply from your phone, get a decision from WingaBox's credit team, and receive cash straight to M-Pesa or your bank.",
                            ),
                            style: const TextStyle(
                              color: Kz.brand100,
                              fontSize: 15.5,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              for (final (v, k) in [
                                (maxShort, 'Max TZS'),
                                (
                                  '${rate % 1 == 0 ? rate.toInt() : rate}%',
                                  'Per month',
                                ),
                                ('$term', 'Months'),
                              ]) ...[
                                Expanded(child: _fact(v, t(k))),
                                if (k != 'Months') const SizedBox(width: 10),
                              ],
                            ],
                          ),
                          const SizedBox(height: 26),
                          const FieldLabelInverse('Language / Lugha'),
                          const LanguagePicker(inverse: true),
                          const SizedBox(height: 18),
                          FilledButton(
                            style: Kz.sunButton(),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const LoginScreen(),
                              ),
                            ),
                            child: Text(t('Apply now')),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white30),
                            ),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const LoginScreen(),
                              ),
                            ),
                            child: Text(t('Sign in')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// `.kz-stat.kz-stat-sun` on the hero.
  Widget _fact(String v, String k) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(16),
    ),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(width: 5, color: Kz.sun400),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: Column(
                children: [
                  Text(
                    v,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Kz.yellow,
                    ),
                  ),
                  Text(
                    k,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Kz.brand100,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class FieldLabelInverse extends StatelessWidget {
  const FieldLabelInverse(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: .6,
        color: Kz.brand200,
      ),
    ),
  );
}
