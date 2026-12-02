import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'i18n.dart';
import 'session.dart';
import 'theme.dart';

void toast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(error ? Icons.error_outline_rounded : Icons.check_circle_rounded, color: error ? Colors.white : Kz.yellow, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        backgroundColor: error ? Kz.bad : Kz.blueDeep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
}

String errorText(Object e) => e is ApiException ? e.message : t('Cannot reach WingaBox. Check your connection.');

/// WingaBox brand lockup: the official logo tile + wordmark, as in the backend emails and web app.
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
        SizedBox(width: size * .28),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'winga'),
                const TextSpan(
                  text: 'box',
                  style: TextStyle(color: Kz.yellow),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: size * .55,
              letterSpacing: -size * .01,
              color: inverse ? Colors.white : Kz.blue,
              height: 1,
            ),
          ),
        ),
      ],
    );
  }
}

/// App bar styled like the backend's branded email header: night-navy gradient over a 5px bright-blue strip.
AppBar kzAppBar({Widget? title, List<Widget>? actions, PreferredSizeWidget? bottom}) => AppBar(
  title: title,
  actions: actions,
  backgroundColor: Colors.transparent,
  surfaceTintColor: Colors.transparent,
  systemOverlayStyle: SystemUiOverlayStyle.light,
  // SizedBox.expand: the app bar hands flexibleSpace loose constraints, so a bare DecoratedBox would be 0×0.
  flexibleSpace: const SizedBox.expand(
    child: DecoratedBox(decoration: BoxDecoration(gradient: Kz.headerGradient)),
  ),
  bottom: PreferredSize(
    preferredSize: Size.fromHeight(5 + (bottom?.preferredSize.height ?? 0)),
    child: Column(
      children: [
        ?bottom,
        const ColoredBox(
          color: Kz.yellow,
          child: SizedBox(height: 5, width: double.infinity),
        ),
      ],
    ),
  ),
);

/// Full-screen brand scene shared by the splash and welcome screens (and matching the native
/// launch screen): night-navy gradient, two soft glows like the website hero, bright-blue strip at
/// the bottom. [drift] (0..1, looping) slowly moves the glows; leave it at 0 for a still scene.
class BrandBackdrop extends StatelessWidget {
  const BrandBackdrop({super.key, required this.child, this.drift = 0});
  final Widget child;
  final double drift;

  @override
  Widget build(BuildContext context) {
    final a = drift * 2 * math.pi;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: Kz.headerGradient,
        border: Border(bottom: BorderSide(color: Kz.yellow, width: 5)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(top: -90 + 14 * math.cos(a), right: -90 + 18 * math.sin(a), child: _Glow(Kz.yellow.withValues(alpha: .18), 300)),
          Positioned(bottom: 60 + 16 * math.sin(a), left: -110 + 14 * math.cos(a), child: _Glow(Kz.brand500.withValues(alpha: .45), 280)),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow(this.color, this.size);
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    ),
  );
}

/// `.card` (+ `.kz-edge`): white, 16px radius, brand-200 border, optional gradient bar on top.
class KzCard extends StatelessWidget {
  const KzCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color, this.edge = false, this.borderColor});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final bool edge;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: color ?? Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: borderColor ?? (color == null ? Kz.line : Colors.transparent)),
      boxShadow: [BoxShadow(color: Kz.blueDeep.withValues(alpha: .06), blurRadius: 2, offset: const Offset(0, 1))],
    ),
    child: edge
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(gradient: Kz.edgeGradient),
                child: SizedBox(height: 5),
              ),
              Padding(padding: padding, child: child),
            ],
          )
        : Padding(padding: padding, child: child),
  );
}

/// Kept for older call sites.
class Section extends KzCard {
  const Section({super.key, required super.child, super.padding, super.color});
}

/// `.chip`: small rounded label.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.bg = Kz.tint, this.fg = Kz.blue700, this.icon});
  final String text;
  final Color bg;
  final Color fg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
        Flexible(
          child: Text(
            text,
            style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ),
      ],
    ),
  );
}

/// `.label`: small bold uppercase field label.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: .6, color: Kz.muted),
    ),
  );
}

/// Label above an input, as on the website.
class Field extends StatelessWidget {
  const Field({super.key, required this.label, required this.child, this.hint});
  final String label;
  final Widget child;
  final String? hint;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FieldLabel(label),
      child,
      if (hint != null)
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(hint!, style: const TextStyle(fontSize: 12, color: Kz.muted)),
        ),
    ],
  );
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        Expanded(child: Text(text, style: Theme.of(context).textTheme.headlineMedium)),
        ?trailing,
      ],
    ),
  );
}

enum Tone { info, ok, bad, warn, sun }

/// Coloured notice box (`rounded-2xl bg-*-50 p-4`).
class Notice extends StatelessWidget {
  const Notice({super.key, required this.child, this.tone = Tone.info, this.icon});
  final Widget child;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (tone) {
      Tone.ok => (Kz.okSoft, Kz.ok, const Color(0xFFA7F3D0)),
      Tone.bad => (Kz.badSoft, Kz.bad, const Color(0xFFFECACA)),
      Tone.warn => (Kz.warnSoft, Kz.warn, const Color(0xFFFCD34D)),
      Tone.sun => (Kz.sun100, Kz.blueDeep, Kz.sun400),
      Tone.info => (Kz.brand50, Kz.blueDeep, Kz.brand200),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: tone == Tone.info ? Kz.body : fg, height: 1.4),
        child: icon == null
            ? child
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: fg, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: child),
                ],
              ),
      ),
    );
  }
}

/// Inline error under a form, like the web's red box.
class ErrorNote extends StatelessWidget {
  const ErrorNote(this.message, {super.key});
  final String? message;

  @override
  Widget build(BuildContext context) => message == null || message!.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Notice(
            tone: Tone.bad,
            icon: Icons.error_outline_rounded,
            child: Text(message!, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        );
}

/// `.kz-stat`: tile with a coloured bar down the left.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.edge = Kz.blue, this.bg = Kz.brand50});
  final String label;
  final String value;
  final Color edge;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(width: 5, color: edge),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 12, color: Kz.muted)),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(fontWeight: FontWeight.w900, color: Kz.ink, fontSize: 15),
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

/// EN | SW switch used in every header and on the sign-in screens (web `kz-lang-toggle`).
class LangToggle extends StatelessWidget {
  const LangToggle({super.key, this.inverse = false});
  final bool inverse;

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: inverse ? Colors.white.withValues(alpha: .1) : Kz.brand100, borderRadius: BorderRadius.circular(9)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (code, label, name) in const [('en', 'EN', 'English'), ('sw', 'SW', 'Kiswahili')])
              Semantics(
                button: true,
                selected: s.language == code,
                label: name,
                child: InkWell(
                  borderRadius: BorderRadius.circular(7),
                  onTap: () => s.setLanguage(code),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: s.language == code ? (inverse ? Kz.yellow : Colors.white) : Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: s.language == code ? (inverse ? Colors.white : Kz.blue700) : (inverse ? Kz.brand100 : Kz.muted),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Large language cards (English / Kiswahili) for welcome, sign-in and profile.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key, this.inverse = false});
  final bool inverse;

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => Row(
        children: [
          for (final (code, name) in const [('en', 'English'), ('sw', 'Kiswahili')]) ...[
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => s.setLanguage(code),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: s.language == code ? (inverse ? Kz.yellow : Kz.brand50) : (inverse ? Colors.white.withValues(alpha: .08) : Colors.white),
                    border: Border.all(width: 2, color: s.language == code ? (inverse ? Kz.yellow : Kz.blue) : (inverse ? Colors.white24 : Kz.line)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: s.language == code ? (inverse ? Colors.white : Kz.blueDeep) : (inverse ? Colors.white : Kz.muted),
                          ),
                        ),
                      ),
                      if (s.language == code) Icon(Icons.check_circle_rounded, size: 18, color: inverse ? Colors.white : Kz.blue),
                    ],
                  ),
                ),
              ),
            ),
            if (code == 'en') const SizedBox(width: 10),
          ],
        ],
      ),
    );
  }
}

/// "We sent a 6-digit code to:" + one row per channel (web `kz-sent-to`). In on-screen test mode
/// (backend OTP_SHOW_ON_SCREEN=true) the code itself is shown too, with a button to fill it in.
class SentTo extends StatelessWidget {
  const SentTo(this.destinations, {super.key, this.inverse = false, this.testCode, this.onUse});
  final List<Map<String, dynamic>> destinations;
  final bool inverse;

  /// The code itself: only sent by the server in on-screen test mode (`test_code`).
  final String? testCode;
  final ValueChanged<String>? onUse;

  /// `sent_to` from the API, falling back to SMS to [phone].
  static List<Map<String, dynamic>> parse(dynamic raw, [String? phone]) {
    final list = (raw as List?)?.whereType<Map>().map((m) => m.cast<String, dynamic>()).toList() ?? [];
    return list.isEmpty && phone != null
        ? [
            {'channel': 'sms', 'to': phone},
          ]
        : list;
  }

  @override
  Widget build(BuildContext context) {
    final many = destinations.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t(many ? 'We sent the same 6-digit code to both:' : 'We sent a 6-digit code to:'),
          style: TextStyle(fontSize: 13.5, color: inverse ? Kz.brand100 : Kz.muted),
        ),
        const SizedBox(height: 8),
        for (final d in destinations)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: inverse ? Colors.white.withValues(alpha: .1) : Kz.brand50, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(d['channel'] == 'email' ? Icons.mail_outline_rounded : Icons.sms_outlined, size: 18, color: inverse ? Kz.yellow : Kz.blue),
                const SizedBox(width: 8),
                Text(
                  t(d['channel'] == 'email' ? 'Email' : 'SMS').toUpperCase(),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: inverse ? Kz.brand200 : Kz.muted),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${d['to']}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800, color: inverse ? Colors.white : Kz.ink),
                  ),
                ),
              ],
            ),
          ),
        if (many) Text(t('Use whichever arrives first.'), style: TextStyle(fontSize: 12, color: inverse ? Kz.brand200 : Kz.muted)),
        if (testCode != null && testCode!.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: BoxDecoration(
              color: Kz.warnSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Kz.warn, width: 2),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t('Test mode · your code').toUpperCase(),
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: Kz.warn),
                      ),
                      SelectableText(
                        testCode!,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 6, color: Kz.ink),
                      ),
                    ],
                  ),
                ),
                if (onUse != null)
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Kz.warn, foregroundColor: Colors.white, visualDensity: VisualDensity.compact),
                    onPressed: () => onUse!(testCode!),
                    child: Text(t('Use this code')),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 6-digit code input: big, spaced, numeric, auto-fills from SMS where the OS supports it.
class CodeField extends StatelessWidget {
  const CodeField({super.key, required this.controller, this.onCompleted, this.autofocus = true, this.inverse = false});
  final TextEditingController controller;
  final ValueChanged<String>? onCompleted;
  final bool autofocus;
  final bool inverse;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: TextInputType.number,
    autofillHints: const [AutofillHints.oneTimeCode],
    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
    textAlign: TextAlign.center,
    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 12, color: Kz.ink),
    decoration: const InputDecoration(hintText: '••••••', counterText: ''),
    onChanged: (v) {
      if (v.length == 6) onCompleted?.call(v);
    },
  );
}

/// Round avatar: photo when set, otherwise initials (web `kz-avatar`).
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.url, this.size = 36, this.bg = Kz.yellow, this.fg = Colors.white});
  final String name;
  final String? url;
  final double size;
  final Color bg;
  final Color fg;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }

  @override
  Widget build(BuildContext context) => ClipOval(
    child: Container(
      width: size,
      height: size,
      color: bg,
      alignment: Alignment.center,
      child: url == null || url!.isEmpty
          ? Text(
              initials,
              style: TextStyle(fontWeight: FontWeight.w900, color: fg, fontSize: size * .38),
            )
          : Image.network(
              url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Text(
                initials,
                style: TextStyle(fontWeight: FontWeight.w900, color: fg, fontSize: size * .38),
              ),
            ),
    ),
  );
}

/// Bullet/checklist row.
class CheckRow extends StatelessWidget {
  const CheckRow(this.ok, this.label, {super.key, this.pending = false});
  final bool ok;
  final bool pending;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          ok ? Icons.check_circle_rounded : (pending ? Icons.schedule_rounded : Icons.radio_button_unchecked),
          color: ok ? Kz.ok : (pending ? Kz.warn : Kz.brand300),
          size: 20,
        ),
        const SizedBox(width: 9),
        Expanded(child: Text(label)),
      ],
    ),
  );
}
