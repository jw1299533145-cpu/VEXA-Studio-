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
