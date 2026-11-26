import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'core/session.dart';
import 'core/theme.dart';
import 'screens/home.dart';
import 'screens/splash.dart';
import 'screens/welcome.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  initializeDateFormatting(); // month and day names in English and Kiswahili
  Session.instance.restore();
  runApp(const KuzaApp());
}

class KuzaApp extends StatefulWidget {
  const KuzaApp({super.key});

  @override
  State<KuzaApp> createState() => _KuzaAppState();
}

class _KuzaAppState extends State<KuzaApp> {
  /// Keep the splash up long enough for its intro animation to land.
  bool _minSplashElapsed = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _minSplashElapsed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KUZA Vehicle',
      debugShowCheckedModeBanner: false,
      theme: Kz.theme(),
      home: ListenableBuilder(
        listenable: Session.instance,
        builder: (context, _) {
          final s = Session.instance;
          final Widget page = !s.ready || !_minSplashElapsed
              ? const SplashScreen(key: ValueKey('splash'))
              : s.signedIn
              ? const HomeScreen(key: ValueKey('home'))
              : const WelcomeScreen(key: ValueKey('welcome'));
          return AnimatedSwitcher(duration: const Duration(milliseconds: 500), child: page);
        },
      ),
    );
  }
}
