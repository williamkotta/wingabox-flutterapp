import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'i18n.dart';
import 'theme.dart';

void toast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message, style: const TextStyle(fontWeight: FontWeight.w700)),
      backgroundColor: error ? Kz.bad : Kz.blueDeep,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

String errorText(Object e) => e is ApiException ? e.message : 'Cannot reach KUZA. Check your connection.';

/// KUZA brand lockup: the official logo tile + wordmark, as in the backend emails and web app.
class KzLogo extends StatelessWidget {
  const KzLogo({super.key, this.inverse = false, this.size = 40});
  final bool inverse;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * .27),
            border: inverse ? Border.all(color: Colors.white.withValues(alpha: .2)) : null,
            boxShadow: [
              BoxShadow(
                color: Kz.blueDeep.withValues(alpha: inverse ? .35 : .12),
                blurRadius: size * .3,
                offset: Offset(0, size * .08),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(size * .27),
            child: Image.asset(Kz.logo, width: size, height: size, filterQuality: FilterQuality.medium),
          ),
        ),
        SizedBox(width: size * .3),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'KUZA '),
                  TextSpan(
                    text: 'VEHICLE',
                    style: TextStyle(color: inverse ? Kz.yellow : Kz.blue),
                  ),
                ],
              ),
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: size * .42,
                letterSpacing: size * .06,
                color: inverse ? Colors.white : Kz.blueDeep,
                height: 1,
              ),
            ),
            SizedBox(height: size * .1),
            Text(
              t('cash_backed').toUpperCase(),
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: size * .2, letterSpacing: size * .045, color: inverse ? Kz.haze : Kz.muted),
            ),
          ],
        ),
      ],
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.bg = Kz.tint, this.fg = Kz.blue});
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
    child: Text(
      text,
      style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 12),
    ),
  );
}

class Section extends StatelessWidget {
  const Section({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Card(
    color: color,
    child: Padding(padding: padding, child: child),
  );
}

/// App bar styled like the backend's branded email header: night-navy gradient over a 5px sunshine strip.
AppBar kzAppBar({Widget? title, List<Widget>? actions}) => AppBar(
  title: title,
  actions: actions,
  backgroundColor: Colors.transparent,
  surfaceTintColor: Colors.transparent,
  flexibleSpace: const DecoratedBox(decoration: BoxDecoration(gradient: Kz.headerGradient)),
  bottom: const PreferredSize(
    preferredSize: Size.fromHeight(5),
    child: ColoredBox(
      color: Kz.yellow,
      child: SizedBox(height: 5, width: double.infinity),
    ),
  ),
);
