import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/store.dart';

const _full = Rect.fromLTWH(0, 0, 1, 1);

/// True when the whole picture is shown inside a canvas of another shape.
bool get boxed => Store.fit && Store.crop == null && Store.ratio != 0;

/// Output frame in source pixels.
Size canvasOf(Size source) {
  if (boxed) {
    return Store.ratio > source.aspectRatio
        ? Size(source.height * Store.ratio, source.height)
        : Size(source.width, source.width / Store.ratio);
  }
  final r = effectiveCrop(source);
  return Size(r.width * source.width, r.height * source.height);
}

/// Visible part of the source as fractions (0..1) of its width and height.
Rect effectiveCrop(Size source) {
  if (Store.crop != null) return Store.crop!;
  if (Store.fit || Store.ratio == 0 || source.isEmpty) return _full;
  final k = Store.ratio / source.aspectRatio;
  final w = min(1.0, k), h = min(1.0, 1 / k);
  return Rect.fromLTWH((1 - w) / 2, (1 - h) / 2, w, h);
}

Rect _inside(Rect r) => Rect.fromLTWH(r.left.clamp(0.0, 1 - r.width),
    r.top.clamp(0.0, 1 - r.height), r.width, r.height);

/// Main preview. Pinch and drag reframe; in crop mode edges and corners move.
class CropPreview extends StatefulWidget {
  const CropPreview({
    super.key,
    required this.source,
    required this.cropping,
    required this.video,
    required this.result,
    required this.onChanged,
    required this.onStart,
    required this.onEnd,
  });
  final Size source;
  final bool cropping;
  final Widget video, result; // whole frame, and cropped frame
  final ValueChanged<Rect> onChanged;
  final VoidCallback onStart, onEnd;

  @override
  State<CropPreview> createState() => _CropState();
}

class _CropState extends State<CropPreview> {
  Rect start = _full;
  bool l = false, t = false, r = false, b = false;

  @override
  Widget build(BuildContext context) {
    final crop = effectiveCrop(widget.source);
    final aspect = widget.cropping
        ? widget.source.aspectRatio
        : canvasOf(widget.source).aspectRatio;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: LayoutBuilder(builder: (_, box) {
            final size = box.biggest;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (d) {
                widget.onStart();
                start = crop;
                final p = d.localFocalPoint;
                bool near(double a, double v) => (a - v).abs() < 34;
                l = near(p.dx, crop.left * size.width);
                r = !l && near(p.dx, crop.right * size.width);
                t = near(p.dy, crop.top * size.height);
                b = !t && near(p.dy, crop.bottom * size.height);
              },
              onScaleUpdate: (d) {
                final now = effectiveCrop(widget.source);
                final dx = d.focalPointDelta.dx / size.width;
                final dy = d.focalPointDelta.dy / size.height;
                if (d.pointerCount > 1) {
                  final z = (1 / d.scale).clamp(
                      0.1 / min(start.width, start.height),
                      1 / max(start.width, start.height));
                  widget.onChanged(_inside(Rect.fromCenter(
                      center: now.center,
                      width: min(1.0, start.width * z),
                      height: min(1.0, start.height * z))));
                } else if (!widget.cropping) {
                  widget.onChanged(_inside(now.shift(
                      Offset(-dx * now.width, -dy * now.height))));
                } else if (l || t || r || b) {
                  widget.onChanged(Rect.fromLTRB(
                    l ? (now.left + dx).clamp(0.0, now.right - 0.1) : now.left,
                    t ? (now.top + dy).clamp(0.0, now.bottom - 0.1) : now.top,
                    r ? (now.right + dx).clamp(now.left + 0.1, 1.0) : now.right,
                    b
                        ? (now.bottom + dy).clamp(now.top + 0.1, 1.0)
                        : now.bottom,
                  ));
                } else {
                  widget.onChanged(_inside(now.shift(Offset(dx, dy))));
                }
              },
              onScaleEnd: (_) => widget.onEnd(),
              child: widget.cropping
                  ? Stack(fit: StackFit.expand, children: [
                      widget.video,
                      CustomPaint(painter: _Frame(crop)),
                    ])
                  : widget.result,
            );
          }),
        ),
      ),
    );
  }
}

class _Frame extends CustomPainter {
  _Frame(this.crop);
  final Rect crop;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTRB(crop.left * size.width, crop.top * size.height,
        crop.right * size.width, crop.bottom * size.height);
    canvas.drawPath(
        Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size),
            Path()..addRect(r)),
        Paint()..color = Colors.black54);
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(r, line);
    for (var i = 1; i < 3; i++) {
      final x = r.left + r.width * i / 3, y = r.top + r.height * i / 3;
      line.strokeWidth = 0.5;
      canvas.drawLine(Offset(x, r.top), Offset(x, r.bottom), line);
      canvas.drawLine(Offset(r.left, y), Offset(r.right, y), line);
    }
    final dot = Paint()..color = const Color(0xFF38D9FF);
    for (final p in [
      r.topLeft, r.topCenter, r.topRight, r.centerLeft, //
      r.centerRight, r.bottomLeft, r.bottomCenter, r.bottomRight
    ]) {
      canvas.drawCircle(p, 6, dot);
    }
  }

  @override
  bool shouldRepaint(_Frame old) => old.crop != crop;
}
