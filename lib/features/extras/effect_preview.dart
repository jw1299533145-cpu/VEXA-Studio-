import 'dart:math';
import 'package:flutter/material.dart';

/// Live, approximate look of the active effects. The export renders the real ones.
class EffectPreview extends StatefulWidget {
  const EffectPreview({super.key, required this.keys_, required this.child});
  final List<String> keys_;
  final Widget child;
  @override
  State<EffectPreview> createState() => _EffectState();
}

class _EffectState extends State<EffectPreview>
    with SingleTickerProviderStateMixin {
  late final clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat();

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  Widget _apply(String key, double t, Widget c) {
    final wave = sin(t * 2 * pi), fast = sin(t * 40);
    Widget all(List<Widget> list) =>
        ClipRect(child: Stack(fit: StackFit.expand, children: list));
    Widget over(Widget layer) => all([c, IgnorePointer(child: layer)]);
    Widget tint(Widget w, Color color, [BlendMode mode = BlendMode.modulate]) =>
        ColorFiltered(colorFilter: ColorFilter.mode(color, mode), child: w);
    Widget move(double x, double y, Widget w) =>
        FractionalTranslation(translation: Offset(x, y), child: w);
    Widget half(Widget w, Alignment a) => FractionallySizedBox(
        alignment: a, widthFactor: 0.5, heightFactor: 0.5, child: w);
    Widget split(double o) => all([
          c,
          Opacity(opacity: 0.45, child: move(o, 0, tint(c, Colors.red))),
          Opacity(opacity: 0.35, child: move(-o, 0, tint(c, Colors.cyan))),
        ]);
    return switch (key) {
      'glow' => over(ColoredBox(
          color: Colors.white.withAlpha((40 + 35 * wave).round()))),
      'glitch' => fast > 0.3 ? move(fast * 0.03, 0, split(0.05)) : c,
      'rgbSplit' => split(0.02),
      'vhs' => all([split(0.012), CustomPaint(painter: _Noise(t, lines: true))]),
      'oldFilm' => all([
          tint(c, const Color(0xFFD8B078)),
          CustomPaint(painter: _Noise(t))
        ]),
      'filmGrain' => over(CustomPaint(painter: _Noise(t))),
      'shake' => ClipRect(
          child: Transform.scale(
              scale: 1.08, child: move(fast * 0.02, sin(t * 53) * 0.02, c))),
      'zoomPulse' => ClipRect(
          child: Transform.scale(scale: 1 + 0.12 * sin(t * 4 * pi).abs(), child: c)),
      'vignette' => over(const DecoratedBox(
          decoration: BoxDecoration(
              gradient: RadialGradient(
                  radius: 0.8,
                  colors: [Colors.transparent, Colors.black87])))),
      'pixelate' => over(const CustomPaint(painter: _Grid())),
      'mirror' => all([
          c,
          ClipRect(
              clipper: const _RightHalf(),
              child: Transform.flip(flipX: true, child: c)),
        ]),
      'kaleidoscope' => all([
          for (final (a, x, y) in const [
            (Alignment.topLeft, false, false),
            (Alignment.topRight, true, false),
            (Alignment.bottomLeft, false, true),
            (Alignment.bottomRight, true, true)
          ])
            half(Transform.flip(flipX: x, flipY: y, child: c), a)
        ]),
      'splitScreen' => all([
          for (final a in const [
            Alignment.topLeft,
            Alignment.topRight,
            Alignment.bottomLeft,
            Alignment.bottomRight
          ])
            half(c, a)
        ]),
      'wave' => ClipRect(
          child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.skewX(0.06 * wave),
              child: c)),
      'strobe' => (t * 16).floor().isEven
          ? c
          : over(const ColoredBox(color: Colors.white54)),
      _ => c,
    };
  }

  @override
  Widget build(BuildContext context) => widget.keys_.isEmpty
      ? widget.child
      : AnimatedBuilder(
          animation: clock,
          builder: (_, __) => widget.keys_
              .fold(widget.child, (c, key) => _apply(key, clock.value, c)),
        );
}

class _RightHalf extends CustomClipper<Rect> {
  const _RightHalf();
  @override
  Rect getClip(Size s) => Rect.fromLTWH(s.width / 2, 0, s.width / 2, s.height);
  @override
  bool shouldReclip(_RightHalf old) => false;
}

class _Noise extends CustomPainter {
  _Noise(this.t, {this.lines = false});
  final double t;
  final bool lines;
  @override
  void paint(Canvas canvas, Size s) {
    final random = Random((t * 60).floor());
    final dot = Paint()..color = Colors.white38;
    for (var i = 0; i < 250; i++) {
      canvas.drawRect(
          Rect.fromLTWH(random.nextDouble() * s.width,
              random.nextDouble() * s.height, s.width / 300, s.width / 300),
          dot);
    }
    if (lines) {
      for (var y = 0.0; y < s.height; y += s.height / 60) {
        canvas.drawRect(Rect.fromLTWH(0, y, s.width, s.height / 240),
            Paint()..color = Colors.black26);
      }
    }
  }

  @override
  bool shouldRepaint(_Noise old) => true;
}

class _Grid extends CustomPainter {
  const _Grid();
  @override
  void paint(Canvas canvas, Size s) {
    final line = Paint()
      ..color = Colors.black45
      ..strokeWidth = s.width / 200;
    for (var x = 0.0; x < s.width; x += s.width / 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), line);
    }
    for (var y = 0.0; y < s.height; y += s.width / 32) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), line);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => false;
}
