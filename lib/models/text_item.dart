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
  TextItem set(Map<String, dynamic> change) => TextItem({...data, ...change});

  static TextItem create(String text, int start, int end, double size) =>
      TextItem({
        't': text, 'x': 0.5, 'y': 0.5, 's': size, 'r': 0.0, 'o': 1.0, //
        'c': 0xFFFFFFFF, 'b': 0, 'l': 0, 'g': 0, 'a': start, 'z': end,
      });

  /// Used by both the preview and the export, so they match.
  void paint(Canvas canvas, Size frame) {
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
    canvas.save();
    canvas.translate(x * frame.width, y * frame.height);
    canvas.rotate(angle);
    canvas.saveLayer(null,
        Paint()..color = Color.fromRGBO(0, 0, 0, opacity.clamp(0.0, 1.0)));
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
  TextsPainter(this.items, this.time, this.selected);
  final List<TextItem> items;
  final int time, selected;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < items.length; i++) {
      final t = items[i];
      if (i == selected || (time >= t.start && time < t.end)) {
        t.paint(canvas, size);
      }
    }
  }

  @override
  bool shouldRepaint(TextsPainter old) => true;
}
