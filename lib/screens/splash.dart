import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart' as i18n;
import '../core/theme.dart';

/// Animated brand splash shown while the session restores.
/// Picks up from the native launch screen (same navy gradient + official KUZA logo)
/// and follows the backend's branded-email look: night-navy gradient, sunshine strip, 'KUZA VEHICLE' wordmark.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  Animation<double> _seg(double a, double b, [Curve c = Curves.easeOutCubic]) => CurvedAnimation(
    parent: _intro,
    curve: Interval(a, b, curve: c),
  );

  @override
  Widget build(BuildContext context) {
    final mark = _seg(0, .55, Curves.easeOutBack);
    final word = _seg(.3, .75);
    final tag = _seg(.55, 1);

    return Scaffold(
      backgroundColor: Kz.blueDeep,
      body: AnimatedBuilder(
        animation: Listenable.merge([_intro, _loop]),
        builder: (context, _) {
          final t = _loop.value;
          return Stack(
            fit: StackFit.expand,
            children: [
              // Deep brand gradient
              const DecoratedBox(decoration: BoxDecoration(gradient: Kz.headerGradient)),
              // Drifting soft glow orbs
              CustomPaint(painter: _OrbPainter(t)),
              // Perspective road at the bottom
              Positioned(left: 0, right: 0, bottom: 0, height: 220, child: CustomPaint(painter: _RoadPainter(t, word.value))),
              const Positioned(left: 0, right: 0, bottom: 0, height: 5, child: ColoredBox(color: Kz.yellow)),
              SafeArea(
                child: Column(
                  children: [
                    const Spacer(flex: 5),
                    // Logo mark with pulsing halo
                    Transform.scale(
                      scale: mark.value,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (final phase in [0.0, .5]) _Halo(progress: (t + phase) % 1),
                          Transform.translate(
                            offset: Offset(0, math.sin(t * math.pi * 2) * 3),
                            child: Container(
                              width: 128,
                              height: 128,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(34),
                                border: Border.all(color: Colors.white.withValues(alpha: .18), width: 1.5),
                                boxShadow: [
                                  BoxShadow(color: Kz.yellow.withValues(alpha: .28), blurRadius: 48, spreadRadius: 2),
                                  BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 30, offset: const Offset(0, 16)),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(34),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image.asset(Kz.logo, filterQuality: FilterQuality.medium),
                                    // Light sheen sweeping across the logo
                                    FractionalTranslation(
                                      translation: Offset(-1.5 + 3 * Curves.easeInOut.transform(t), 0),
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Colors.white.withValues(alpha: 0),
                                              Colors.white.withValues(alpha: .22),
                                              Colors.white.withValues(alpha: 0),
                                            ],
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
                    ),
                    const SizedBox(height: 34),
                    // Wordmark
                    Opacity(
                      opacity: word.value,
                      child: Transform.translate(
                        offset: Offset(0, 16 * (1 - word.value)),
                        child: Column(
                          children: [
                            const Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: 'KUZA '),
                                  TextSpan(
                                    text: 'VEHICLE',
                                    style: TextStyle(color: Kz.yellow),
                                  ),
                                ],
                              ),
                              style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 5, height: 1),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              i18n.t('cash_backed').toUpperCase(),
                              style: const TextStyle(color: Kz.haze, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 2.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(flex: 3),
                    // Tagline + loader
                    Opacity(
                      opacity: tag.value,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 40),
                        child: Column(
                          children: [
                            Text(
                              i18n.t('tagline'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Kz.tint, fontSize: 15, fontWeight: FontWeight.w700, height: 1.35),
                            ),
                            const SizedBox(height: 22),
                            _Loader(progress: t),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(flex: 4),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Halo extends StatelessWidget {
  const _Halo({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    final size = 128 + 96 * progress;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34 + 40 * progress),
        border: Border.all(color: Kz.yellow.withValues(alpha: .35 * (1 - progress)), width: 2),
      ),
    );
  }
}

class _Loader extends StatelessWidget {
  const _Loader({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      height: 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth * .4;
            final x = -w + (c.maxWidth + w) * Curves.easeInOut.transform(progress);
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
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    void orb(Offset c, double r, Color color) {
      canvas.drawCircle(
        c,
        r,
        Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    final a = t * 2 * math.pi;
    orb(
      Offset(size.width * (.15 + .05 * math.sin(a)), size.height * (.18 + .03 * math.cos(a))),
      size.width * .7,
      const Color(0xFF4F6BE0).withValues(alpha: .35),
    );
    orb(Offset(size.width * (.9 + .04 * math.cos(a)), size.height * (.55 + .04 * math.sin(a))), size.width * .6, Kz.yellow.withValues(alpha: .10));
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.t != t;
}

/// Converging road with moving dashed centre line — "you keep driving".
class _RoadPainter extends CustomPainter {
  _RoadPainter(this.t, this.reveal);
  final double t;
  final double reveal;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final top = size.height * .05;
    final road = Path()
      ..moveTo(cx - 14, top)
      ..lineTo(cx + 14, top)
      ..lineTo(size.width * .95, size.height)
      ..lineTo(size.width * .05, size.height)
      ..close();
    canvas.drawPath(
      road,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: .07 * reveal),
          ],
        ).createShader(Offset.zero & size),
    );

    // Edge lines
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

    // Dashes travelling toward the viewer (perspective: z in 0..1)
    const n = 7;
    for (var i = 0; i < n; i++) {
      final z = ((i + t * 2) / n) % 1;
      final y = top + (size.height - top) * z * z;
      final len = 4 + 26 * z;
      final w = 1.5 + 5 * z;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, y), width: w, height: len), Radius.circular(w)),
        Paint()..color = Kz.yellow.withValues(alpha: .85 * z * reveal),
      );
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.t != t || old.reveal != reveal;
}
