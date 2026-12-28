import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// A text or emoji layer. Position and size are fractions of the output frame,
/// times are milliseconds on the timeline.
class TextItem {
  const TextItem(this.data);
  final Map<String, dynamic> data;
  String get text => data['t'];
  double get x => (data['x'] as num).toDouble();
  double get y => (data['y'] as num).toDouble();
  double get size => (data['s'] as num).toDouble();
  double get angle => (data['r'] as num).toDouble();
  double get opacity => (data['o'] as num).toDouble();
  int get color => data['c'];
  int get back => data['b'];
  int get outline => data['l'];
  int get glow => data['g'];
  int get start => data['a'];
  int get end => data['z'];
  String? get image => data['i'];
  String get motion => data['m'] ?? 'none';

  static final images = <String, ui.Image>{};
  static Future<void> load(String path) async {
    if (images.containsKey(path)) return;
    final codec = await ui.instantiateImageCodec(
        await File(path).readAsBytes(),
        targetWidth: 1080);
    images[path] = (await codec.getNextFrame()).image;
  }

  String? get shape => data['p'];
  List<Map<String, dynamic>> get keys =>
      [for (final k in data['k'] as List? ?? []) k as Map<String, dynamic>];

  /// The item with keyframed values applied at a timeline [time].
  TextItem at(int time) {
    final list = keys;
    if (list.isEmpty) return this;
    final now = time - start;
    var a = list.first, b = list.last;
    for (final k in list) {
      if (k['t'] <= now) a = k;
    }
    for (final k in list.reversed) {
      if (k['t'] >= now) b = k;
    }
    final span = (b['t'] as int) - (a['t'] as int);
    final p = span <= 0
        ? 0.0
        : Curves.easeInOut.transform(((now - a['t']) / span).clamp(0.0, 1.0));
    return set({
      for (final n in const ['x', 'y', 's', 'r', 'o'])
        n: (a[n] as num) + ((b[n] as num) - (a[n] as num)) * p,
    });
  }

  /// Records the current values as a keyframe at [time].
  TextItem keyed(int time) {
    final now = (time - start).clamp(0, end - start);
    final list = keys..removeWhere((k) => ((k['t'] as int) - now).abs() < 150);
    list.add({
      't': now,
      for (final n in const ['x', 'y', 's', 'r', 'o']) n: data[n],
    });
    list.sort((a, b) => (a['t'] as int).compareTo(b['t'] as int));
    return set({'k': list});
  }

  void _shape(Canvas canvas, Size frame, Paint fade) {
    final line = Paint()
      ..color = Color(color).withAlpha((fade.color.a * 255).round())
      ..style = PaintingStyle.stroke
      ..strokeWidth = frame.shortestSide * 0.012;
    final full = Paint()..color = line.color;
    final r = size * frame.height / 2;
    final border = (Offset.zero & frame).deflate(frame.shortestSide * 0.04);
    switch (shape) {
      case 'neon':
        for (var i = 3; i > 0; i--) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(border, Radius.circular(r / 4)),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = line.strokeWidth * i * i / 2
                ..color = line.color.withAlpha(255 ~/ (i * i)));
        }
      case 'film':
        final h = frame.height * 0.09;
        for (final top in [0.0, frame.height - h]) {
          canvas.drawRect(Rect.fromLTWH(0, top, frame.width, h),
              Paint()..color = const Color(0xFF000000));
          for (var x = 0.0; x < frame.width; x += h) {
            canvas.drawRect(
                Rect.fromLTWH(x + h / 4, top + h / 4, h / 2, h / 2), full);
          }
        }
      case 'polaroid':
        final side = frame.shortestSide * 0.05;
        canvas.drawPath(
            Path()
              ..fillType = PathFillType.evenOdd
              ..addRect(Offset.zero & frame)
              ..addRect(Rect.fromLTRB(side, side, frame.width - side,
                  frame.height - side * 3.5)),
            full);
      case 'rounded':
        canvas.drawPath(
            Path()
              ..fillType = PathFillType.evenOdd
              ..addRect(Offset.zero & frame)
              ..addRRect(RRect.fromRectAndRadius(
                  border, Radius.circular(frame.shortestSide * 0.12))),
            full);
      case 'frame':
        canvas.drawRect(border, line);
      case 'double':
        canvas.drawRect(border, line);
        canvas.drawRect(border.deflate(frame.shortestSide * 0.025), line);
      case 'corners':
        final l = frame.shortestSide * 0.15;
        for (final (p, dx, dy) in [
          (border.topLeft, l, l),
          (border.topRight, -l, l),
          (border.bottomLeft, l, -l),
          (border.bottomRight, -l, -l)
        ]) {
          canvas.drawLine(p, p.translate(dx, 0), line);
          canvas.drawLine(p, p.translate(0, dy), line);
        }
      case 'bars':
        final h = frame.height * 0.11;
        canvas.drawRect(Rect.fromLTWH(0, 0, frame.width, h), full);
        canvas.drawRect(
            Rect.fromLTWH(0, frame.height - h, frame.width, h), full);
      default:
        canvas.translate(x * frame.width, y * frame.height);
        canvas.rotate(angle);
        final path = Path();
        if (shape == 'circle') {
          canvas.drawCircle(Offset.zero, r, full);
        } else if (shape == 'ring') {
          canvas.drawCircle(Offset.zero, r, line);
        } else if (shape == 'box') {
          canvas.drawRect(
              Rect.fromCircle(center: Offset.zero, radius: r), full);
        } else if (shape == 'line') {
          canvas.drawRect(
              Rect.fromCenter(
                  center: Offset.zero, width: r * 6, height: r / 2),
              full);
        } else if (shape == 'heart') {
          path
            ..moveTo(0, r)
            ..cubicTo(-r * 2, -r * 0.3, -r * 0.6, -r * 1.4, 0, -r * 0.4)
            ..cubicTo(r * 0.6, -r * 1.4, r * 2, -r * 0.3, 0, r);
          canvas.drawPath(path, full);
        } else if (const ['triangle', 'diamond', 'pentagon', 'hexagon']
            .contains(shape)) {
          final n = {'triangle': 3, 'diamond': 4, 'pentagon': 5}[shape] ?? 6;
          path.addPolygon([
            for (var i = 0; i < n; i++)
              Offset.fromDirection(i * 6.28318 / n - 1.5708, r)
          ], true);
          canvas.drawPath(path, full);
        } else if (shape == 'burst') {
          path.addPolygon([
            for (var i = 0; i < 32; i++)
              Offset.fromDirection(i * 6.28318 / 32, i.isEven ? r : r * 0.72)
          ], true);
          canvas.drawPath(path, full);
        } else if (shape == 'moon') {
          canvas.drawPath(
              Path.combine(
                  PathOperation.difference,
                  Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)),
                  Path()
                    ..addOval(Rect.fromCircle(
                        center: Offset(r * 0.45, -r * 0.25), radius: r * 0.85))),
              full);
        } else if (shape == 'drop') {
          path
            ..moveTo(0, -r)
            ..cubicTo(r * 1.2, r * 0.3, r * 0.6, r, 0, r)
            ..cubicTo(-r * 0.6, r, -r * 1.2, r * 0.3, 0, -r);
          canvas.drawPath(path, full);
        } else if (shape == 'bolt') {
          path.addPolygon([
            Offset(r * 0.2, -r), Offset(-r * 0.6, r * 0.15), //
            Offset(0, r * 0.15), Offset(-r * 0.2, r),
            Offset(r * 0.6, -r * 0.15), Offset(0, -r * 0.15)
          ], true);
          canvas.drawPath(path, full);
        } else if (shape == 'cross' || shape == 'check') {
          path.addPolygon(
              shape == 'check'
                  ? [Offset(-r, 0), Offset(-r / 3, r * 0.7), Offset(r, -r * 0.7)]
                  : [Offset(-r, -r), Offset(r, r)],
              false);
          if (shape == 'cross') {
            path
              ..moveTo(r, -r)
              ..lineTo(-r, r);
          }
          canvas.drawPath(
              path,
              line
                ..strokeWidth = r / 3
                ..strokeCap = StrokeCap.round);
        } else if (shape == 'bubble') {
          path
            ..addRRect(RRect.fromRectAndRadius(
                Rect.fromLTRB(-r * 1.3, -r, r * 1.3, r * 0.5),
                Radius.circular(r / 2)))
            ..addPolygon([
              Offset(-r / 2, r * 0.4),
              Offset(-r * 0.8, r),
              Offset(0, r * 0.4)
            ], true);
          canvas.drawPath(path, full);
        } else if (shape == 'cloud') {
          for (final (x, y, s) in const [
            (-0.6, 0.15, 0.55),
            (0.0, -0.2, 0.75),
            (0.65, 0.15, 0.55),
            (0.0, 0.3, 0.6)
          ]) {
            canvas.drawCircle(Offset(x * r, y * r), s * r, full);
          }
        } else if (shape == 'confetti') {
          for (var i = 0; i < 40; i++) {
            canvas.drawCircle(
                Offset.fromDirection(i * 2.4, r * 2 * (i % 9 + 1) / 9),
                r * (i % 3 + 1) / 16,
                Paint()
                  ..color = HSVColor.fromAHSV(1, (i * 47 % 360).toDouble(), 0.8, 1).toColor());
          }
        } else if (shape == 'arrow') {
          path.addPolygon([
            Offset(-r, -r / 3), Offset(0, -r / 3), Offset(0, -r), //
            Offset(r * 1.2, 0), Offset(0, r), Offset(0, r / 3),
            Offset(-r, r / 3)
          ], true);
          canvas.drawPath(path, full);
        } else {
          final points = shape == 'sparkle' ? 8 : 10;
          final inner = shape == 'sparkle' ? r * 0.2 : r * 0.45;
          path.addPolygon([
            for (var i = 0; i < points; i++)
              Offset.fromDirection(
                  i * 6.28318 / points - 1.5708, i.isEven ? r : inner)
          ], true);
          canvas.drawPath(path, full);
        }
    }
  }

  TextItem set(Map<String, dynamic> change) => TextItem({...data, ...change});

  static TextItem create(String text, int start, int end, double size) =>
      TextItem({
        't': text, 'x': 0.5, 'y': 0.5, 's': size, 'r': 0.0, 'o': 1.0, //
        'c': 0xFFFFFFFF, 'b': 0, 'l': 0, 'g': 0, 'a': start, 'z': end,
      });

  /// Used by both the preview and the export, so they match.
  /// [p] is the entrance animation progress, 0 to 1.
  void paint(Canvas canvas, Size frame, [double p = 1]) {
    final entering = motion != 'none' && p < 1;
    final eased = Curves.easeOut.transform(p);
    var dx = 0.0, dy = 0.0, scale = 1.0, alpha = opacity;
    if (entering) {
      if (motion == 'fade') alpha *= p;
      if (motion == 'up') dy = (1 - eased) * 0.2;
      if (motion == 'side') dx = (1 - eased) * 0.6;
      if (motion == 'zoom') scale = 0.2 + 0.8 * eased;
      if (motion == 'bounce') scale = 0.3 + 0.7 * Curves.elasticOut.transform(p);
    }
    if (shape != null) {
      canvas.save();
      _shape(canvas, frame,
          Paint()..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0)));
      canvas.restore();
      return;
    }
    canvas.save();
    canvas.translate((x + dx) * frame.width, (y + dy) * frame.height);
    canvas.rotate(angle);
    canvas.scale(scale);
    final fade = Paint()
      ..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0));
    if (image != null) {
      final picture = images[image];
      if (picture != null) {
        final h = size * frame.height;
        final w = h * picture.width / picture.height;
        canvas.drawImageRect(
            picture,
            Rect.fromLTWH(
                0, 0, picture.width.toDouble(), picture.height.toDouble()),
            Rect.fromCenter(center: Offset.zero, width: w, height: h),
            fade..filterQuality = FilterQuality.medium);
      }
      canvas.restore();
      return;
    }
    final font = size * frame.height;
    TextPainter make(Paint? stroke) => TextPainter(
          text: TextSpan(
              text: text,
              style: TextStyle(
                fontSize: font,
                fontWeight: FontWeight.bold,
                color: stroke == null ? Color(color) : null,
                foreground: stroke,
                shadows: stroke == null && glow != 0
                    ? [Shadow(color: Color(glow), blurRadius: font / 4)]
                    : null,
              )),
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
        )..layout(maxWidth: frame.width * 0.95);
    final main = make(null);
    final rect = Rect.fromCenter(
        center: Offset.zero, width: main.width, height: main.height);
    canvas.saveLayer(null, fade);
    if (back != 0) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              rect.inflate(font * 0.2), Radius.circular(font * 0.2)),
          Paint()..color = Color(back));
    }
    if (outline != 0) {
      make(Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = font / 8
            ..color = Color(outline))
          .paint(canvas, rect.topLeft);
    }
    main.paint(canvas, rect.topLeft);
    canvas.restore();
    canvas.restore();
  }
}

class TextsPainter extends CustomPainter {
  TextsPainter(this.items, this.time, this.selected, this.playing);
  final bool playing;
  final List<TextItem> items;
  final int time, selected;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < items.length; i++) {
      final t = items[i].at(time);
      if (i == selected || (time >= t.start && time < t.end)) {
        t.paint(canvas, size,
            playing ? ((time - t.start) / 500).clamp(0.0, 1.0) : 1);
      }
    }
  }

  @override
  bool shouldRepaint(TextsPainter old) => true;
}
