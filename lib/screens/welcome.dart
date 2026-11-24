import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import 'login.dart';

/// Flow phase 2: welcome explains the product and lets the customer choose English or Kiswahili.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    return Scaffold(
      backgroundColor: Kz.blueDeep,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: Kz.headerGradient,
          border: Border(bottom: BorderSide(color: Kz.yellow, width: 5)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const KzLogo(inverse: true, size: 48),
                const Spacer(),
                Text(
                  t('tagline'),
                  style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900, height: 1.1),
                ),
                const SizedBox(height: 14),
                Text(t('keep_driving'), style: const TextStyle(color: Kz.tint, fontSize: 16)),
                const SizedBox(height: 28),
                Row(
                  children: [
                    for (final l in const [('en', 'English'), ('sw', 'Kiswahili')])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            l.$2,
                            style: TextStyle(fontWeight: FontWeight.w800, color: s.language == l.$1 ? Kz.blueDeep : Colors.white),
                          ),
                          selected: s.language == l.$1,
                          selectedColor: Kz.yellow,
                          backgroundColor: Colors.white.withValues(alpha: .12),
                          side: BorderSide.none,
                          showCheckmark: false,
                          onSelected: (_) => s.setLanguage(l.$1),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton(
                  style: Kz.sunButton(),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
                  child: Text(t('get_started')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
