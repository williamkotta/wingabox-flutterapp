import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/ui.dart';

/// Animated brand splash, shown while the session restores (see main.dart).
///
/// It is the middle of one continuous scene:
///   native launch screen (navy + logo)  →  this splash  →  welcome / home.
/// So it uses the same [BrandBackdrop] as the welcome screen, the same "WINGABOX"
/// lockup as the app header, and the same translated headline as the website hero.
///
/// Layout, top to bottom:   logo mark  ·  wordmark  ·  headline  ·  loader  ·  footer
/// Motion:  _intro plays once (mark pops in, then wordmark, then headline);
///          _loop repeats (glows drift, halo pulses, logo sheen, road dashes, loader).
/// With "remove animations" on in Android settings, everything is shown still.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
      _loop.stop();
    } else {
      if (!_intro.isCompleted && !_intro.isAnimating) _intro.forward();
      if (!_loop.isAnimating) _loop.repeat();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  /// A slice of the intro, e.g. 0.3–0.75 for the wordmark.
  Animation<double> _phase(double from, double to, [Curve curve = Curves.easeOutCubic]) => CurvedAnimation(
    parent: _intro,
    curve: Interval(from, to, curve: curve),
  );

  @override
  Widget build(BuildContext context) {
    final mark = _phase(0, .55, Curves.easeOutBack);
    final word = _phase(.3, .75);
    final headline = _phase(.55, 1);

    return Scaffold(
      backgroundColor: Kz.blueNight,
      body: Semantics(
        label: 'WingaBox',
        liveRegion: true,
        child: AnimatedBuilder(
          animation: Listenable.merge([_intro, _loop]),
          builder: (context, _) {
            final t = _loop.value;
            return BrandBackdrop(
              drift: t,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // "You keep driving": a road running toward you along the bottom.
                  Positioned(left: 0, right: 0, bottom: 5, height: 130, child: CustomPaint(painter: _RoadPainter(t, word.value))),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        children: [
                          const Spacer(flex: 5),
                          _Reveal(
                            progress: mark.value,
                            scale: true,
                            child: _LogoMark(t: t),
                          ),
                          const SizedBox(height: 30),
                          _Reveal(progress: word.value, child: const _Wordmark()),
                          const Spacer(flex: 3),
                          _Reveal(progress: headline.value, child: const _Headline()),
                          const SizedBox(height: 26),
                          _Reveal(
                            progress: headline.value,
                            child: _Loader(t: t),
                          ),
                          const Spacer(flex: 4),
                          _Reveal(progress: headline.value, child: const _Footer()),
                          const SizedBox(height: 14),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/* ------------------------------------------------------------------ parts */

/// Fades (and slides or scales) a part in as its intro phase runs.
class _Reveal extends StatelessWidget {
  const _Reveal({required this.progress, required this.child, this.scale = false});
  final double progress;
  final bool scale;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: progress.clamp(0, 1),
    child: scale ? Transform.scale(scale: progress, child: child) : Transform.translate(offset: Offset(0, 16 * (1 - progress)), child: child),
  );
}

/// The official logo tile: floats gently, with pulsing sunshine halos and a light sheen.
class _LogoMark extends StatelessWidget {
  const _LogoMark({required this.t});
  final double t;

  static const _size = 120.0;
  static const _radius = 32.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _size + 100,
    height: _size + 100,
    child: Stack(
      alignment: Alignment.center,
      children: [
        for (final phase in [0.0, .5]) _Halo(progress: (t + phase) % 1),
        Transform.translate(
          offset: Offset(0, math.sin(t * math.pi * 2) * 3),
          child: Container(
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              border: Border.all(color: Colors.white.withValues(alpha: .18), width: 1.5),
              boxShadow: [
                BoxShadow(color: Kz.yellow.withValues(alpha: .28), blurRadius: 48, spreadRadius: 2),
                BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 30, offset: const Offset(0, 16)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_radius),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(Kz.logo, filterQuality: FilterQuality.medium),
                  FractionalTranslation(
                    translation: Offset(-1.5 + 3 * Curves.easeInOut.transform(t), 0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: .22), Colors.white.withValues(alpha: 0)],
                          stops: const [.35, .5, .65],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Halo extends StatelessWidget {
  const _Halo({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    final size = _LogoMark._size + 96 * progress;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_LogoMark._radius + 40 * progress),
        border: Border.all(color: Kz.yellow.withValues(alpha: .35 * (1 - progress)), width: 2),
      ),
    );
  }
}

/// "winga" + "box" in the logo's two colours, matching the [KzLogo] lockup in the header, at hero size.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Text.rich(
        TextSpan(
          children: [
            TextSpan(text: 'winga'),
            TextSpan(text: 'box', style: TextStyle(color: Kz.yellow)),
          ],
        ),
        style: TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.w900, letterSpacing: -0.5, height: 1),
      ),
      const SizedBox(height: 12),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 26, height: 2, color: Kz.yellow.withValues(alpha: .7)),
          const SizedBox(width: 12),
          const Text(
            'VEHICLE CASH',
            style: TextStyle(color: Kz.brand200, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 5, height: 1),
          ),
          const SizedBox(width: 7), // balances the trailing letter spacing
          Container(width: 26, height: 2, color: Kz.yellow.withValues(alpha: .7)),
        ],
      ),
    ],
  );
}

/// The website hero line, translated, with the live maximum when the product is already loaded.
class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    final max = tzs(asInt(Session.instance.product?['max_loan'] ?? 10000000), short: true);
    return Column(
      children: [
        Pill(t('WINGABOX · Vehicle cash loans'), bg: Kz.yellow, fg: Colors.white),
        const SizedBox(height: 14),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${t('Cash against your car,')} '),
              TextSpan(
                text: t('up to TZS {max}', {'max': max.replaceFirst('TZS ', '')}),
                style: const TextStyle(color: Kz.yellow),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, height: 1.3),
        ),
      ],
    );
  }
}

/// Thin sunshine bar sweeping left to right.
class _Loader extends StatelessWidget {
  const _Loader({required this.t});
  final double t;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 140,
    height: 4,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth * .4;
          final x = -w + (c.maxWidth + w) * Curves.easeInOut.transform(t);
          return Stack(
            children: [
              Container(color: Colors.white.withValues(alpha: .14)),
              Positioned(
                left: x,
                width: w,
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    gradient: LinearGradient(colors: [Kz.yellow.withValues(alpha: 0), Kz.yellow, Kz.yellow.withValues(alpha: 0)]),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// "WingaBox · Dar es Salaam, Tanzania", as in the footer of the backend's emails.
class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) => Text(
    'WingaBox · ${t('Dar es Salaam, Tanzania')}',
    style: const TextStyle(color: Kz.brand300, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: .3),
  );
}

/* --------------------------------------------------------------- painters */

/// Converging road with a dashed centre line moving toward the viewer.
class _RoadPainter extends CustomPainter {
  _RoadPainter(this.t, this.reveal);
  final double t;
  final double reveal;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final top = size.height * .05;
    final shade = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withValues(alpha: 0),
        Colors.white.withValues(alpha: .07 * reveal),
      ],
    ).createShader(Offset.zero & size);
    final road = Path()
      ..moveTo(cx - 14, top)
      ..lineTo(cx + 14, top)
      ..lineTo(size.width * .95, size.height)
      ..lineTo(size.width * .05, size.height)
      ..close();
    canvas.drawPath(road, Paint()..shader = shade);

    final edge = Paint()
      ..strokeWidth = 1.5
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: .25 * reveal),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawLine(Offset(cx - 14, top), Offset(size.width * .05, size.height), edge);
    canvas.drawLine(Offset(cx + 14, top), Offset(size.width * .95, size.height), edge);

    const dashes = 7;
    for (var i = 0; i < dashes; i++) {
      final z = ((i + t * 2) / dashes) % 1; // 0 = far, 1 = near
      final y = top + (size.height - top) * z * z;
      final w = 1.5 + 5 * z;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, y), width: w, height: 4 + 26 * z), Radius.circular(w)),
        Paint()..color = Kz.yellow.withValues(alpha: .85 * z * reveal),
      );
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.t != t || old.reveal != reveal;
}
