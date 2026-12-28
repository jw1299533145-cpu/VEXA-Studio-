import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:pro_video_editor/pro_video_editor.dart' hide ColorFilter;
import '../../models/project.dart';

const groups = <String, Map<String, String>>{
  'أساسية': {'dissolve': 'تلاشي', 'fadeToBlack': 'أسود', 'fadeToWhite': 'أبيض'},
  'حركة': {
    'slide': 'انزلاق', 'push': 'دفع', 'whipPan': 'خطف', 'zoomIn': 'تقريب', //
    'zoomOut': 'إبعاد', 'spin': 'دوران', 'stretch': 'تمدد'
  },
  'أشكال': {
    'wipe': 'مسح', 'diagonalWipe': 'مسح مائل', 'clockWipe': 'ساعة', //
    'iris': 'دائرة'
  },
  'ضوء': {'flash': 'وميض', 'lightLeak': 'تسرب ضوء'},
  'تشويش وتمويه': {'glitch': 'تشويش', 'blur': 'ضبابي'},
  'ثلاثي الأبعاد': {'flip': 'قلب', 'cube': 'مكعب'},
};
const _directed = {
  'slide', 'push', 'wipe', 'whipPan', 'stretch', 'diagonalWipe', 'flip', 'cube'
};
const _ways = {'left': 'يسار', 'right': 'يمين', 'up': 'أعلى', 'down': 'أسفل'};
const _eases = {
  'linear': 'ثابتة', 'easeIn': 'تتسارع', 'easeOut': 'تتباطأ', //
  'easeInOut': 'ناعمة'
};

/// Dips keep the length; every other type overlaps the two clips.
int overlapOf(Clip c) => c.transition == null ||
        c.transition == 'fadeToBlack' ||
        c.transition == 'fadeToWhite'
    ? 0
    : c.span;

ClipTransition? transitionOf(Clip c) => c.transition == null
    ? null
    : ClipTransition(
        type: ClipTransitionType.values.byName(c.transition!),
        duration: Duration(milliseconds: c.span),
        curve: AnimationCurve.values.byName(c.ease),
        direction: ClipTransitionDirection.values.byName(c.way),
      );

/// Still-frame approximation of a transition at progress [t].
Widget transitionFrame(
    String type, double t, String way, Widget from, Widget to) {
  final d = switch (way) {
    'right' => const Offset(1, 0),
    'up' => const Offset(0, -1),
    'down' => const Offset(0, 1),
    _ => const Offset(-1, 0),
  };
  Widget move(Offset o, Widget c) =>
      FractionalTranslation(translation: o, child: c);
  Widget stack(List<Widget> c) =>
      ClipRect(child: Stack(fit: StackFit.expand, children: c));
  Widget fade(double o, Widget c) =>
      Opacity(opacity: o.clamp(0.0, 1.0), child: c);
  Widget tint(Color color, double o) => fade(o, ColoredBox(color: color));
  final half = t < 0.5 ? from : to, peak = 1 - (2 * t - 1).abs();
  return switch (type) {
    'fadeToBlack' => stack([half, tint(Colors.black, peak)]),
    'fadeToWhite' => stack([half, tint(Colors.white, peak)]),
    'flash' => stack([half, tint(Colors.white, peak * peak)]),
    'lightLeak' => stack([half, tint(const Color(0xFFFF9A3C), peak * 0.85)]),
    'slide' => stack([from, move(-d * (1 - t), to)]),
    'push' || 'whipPan' => stack([move(d * t, from), move(-d * (1 - t), to)]),
    'zoomIn' => stack([Transform.scale(scale: 1 + t, child: from), fade(t, to)]),
    'zoomOut' =>
      stack([to, fade(1 - t, Transform.scale(scale: 1 - t / 2, child: from))]),
    'spin' => stack([
        Transform.rotate(
            angle: peak * pi,
            child: Transform.scale(scale: 1 - peak / 2, child: half))
      ]),
    'flip' || 'cube' => stack([
        Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.002)
              ..rotateY((t < 0.5 ? t : t - 1) * pi),
            child: half)
      ]),
    'stretch' =>
      stack([Transform.scale(scaleX: 1 + peak * 2, scaleY: 1, child: half)]),
    'blur' => stack([
        ImageFiltered(
            imageFilter:
                ui.ImageFilter.blur(sigmaX: peak * 8, sigmaY: peak * 8),
            child: half)
      ]),
    'glitch' => stack([
        half,
        move(Offset(sin(t * 40) * 0.1 * peak, 0), fade(0.5 * peak, half))
      ]),
    'wipe' || 'diagonalWipe' || 'clockWipe' || 'iris' =>
      stack([from, ClipPath(clipper: _Reveal(type, t, d), child: to)]),
    _ => stack([from, fade(t, to)]),
  };
}

class _Reveal extends CustomClipper<Path> {
  _Reveal(this.type, this.t, this.d);
  final String type;
  final double t;
  final Offset d;

  @override
  Path getClip(Size s) {
    final c = s.center(Offset.zero);
    switch (type) {
      case 'iris':
        return Path()
          ..addOval(Rect.fromCircle(center: c, radius: s.longestSide * t));
      case 'clockWipe':
        return Path()
          ..moveTo(c.dx, c.dy)
          ..arcTo(Rect.fromCircle(center: c, radius: s.longestSide), -pi / 2,
              min(t, 0.999) * 2 * pi, false)
          ..close();
      case 'diagonalWipe':
        return Path()
          ..lineTo(s.width * 2 * t, 0)
          ..lineTo(0, s.height * 2 * t)
          ..close();
      default:
        return Path()
          ..addRect((Offset.zero & s).shift(
              Offset(-d.dx * s.width * (1 - t), -d.dy * s.height * (1 - t))));
    }
  }

  @override
  bool shouldReclip(_Reveal old) => true;
}

/// Plays a transition once, or loops it for library tiles.
class TransitionView extends StatefulWidget {
  const TransitionView(
      {super.key,
      required this.type,
      required this.way,
      required this.span,
      required this.frames,
      this.loop = true});
  final String type, way;
  final int span;
  final List<Uint8List> frames;
  final bool loop;

  @override
  State<TransitionView> createState() => _ViewState();
}

class _ViewState extends State<TransitionView>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
      vsync: this, duration: Duration(milliseconds: max(widget.span, 200)));

  @override
  void initState() {
    super.initState();
    widget.loop ? controller.repeat() : controller.forward();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget picture(int i) => widget.frames.length < 2
        ? ColoredBox(color: i == 0 ? Colors.indigo : Colors.pink)
        : Image.memory(widget.frames[i],
            fit: BoxFit.cover, gaplessPlayback: true);
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) => transitionFrame(widget.type, controller.value,
          widget.way, picture(0), picture(1)),
    );
  }
}

Future<void> showTransitions(
  BuildContext context, {
  required Clip clip,
  required int maxSpan,
  required List<Uint8List> frames,
  required ValueChanged<Clip> onChange,
  required ValueChanged<Clip> onAll,
}) {
  var current = clip;
  var group = groups.keys.first;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    barrierColor: Colors.transparent,
    builder: (_) => StatefulBuilder(builder: (c, set) {
      void apply(Map<String, dynamic> change) {
        set(() => current = Clip.fromJson({...current.toJson(), ...change}));
        onChange(current);
      }

      Widget chips(Map<String, String> items, String selected, String key) =>
          Wrap(spacing: 4, children: [
            for (final e in items.entries)
              ChoiceChip(
                  label: Text(e.value),
                  selected: selected == e.key,
                  onSelected: (_) => apply({key: e.key})),
          ]);

      return SizedBox(
        height: 260,
        child: ListView(padding: const EdgeInsets.all(8), children: [
          Row(children: [
            IconButton(
                icon: const Icon(Icons.check),
                onPressed: () => Navigator.pop(c)),
            Expanded(
              child: SizedBox(
                height: 36,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final g in groups.keys)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: ChoiceChip(
                          label: Text(g),
                          selected: g == group,
                          onSelected: (_) => set(() => group = g)),
                    ),
                ]),
              ),
            ),
          ]),
          SizedBox(
            height: 84,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final e in {
                '': 'بدون',
                for (final g in groups[group]!.entries)
                  if (_directed.contains(g.key))
                    for (final w in const {'left': '←', 'right': '→', 'up': '↑', 'down': '↓'}.entries)
                      '${g.key}:${w.key}': '${g.value} ${w.value}'
                  else
                    g.key: g.value
              }.entries)
                GestureDetector(
                  onTap: () {
                    final part = e.key.split(':');
                    apply({
                      't': e.key.isEmpty ? null : part[0],
                      if (part.length > 1) 'd': part[1],
                    });
                  },
                  child: Container(
                    width: 96,
                    margin: const EdgeInsets.all(3),
                    child: Column(children: [
                      Container(
                        height: 56,
                        width: 96,
                        foregroundDecoration: BoxDecoration(
                            border: Border.all(
                                width: 2,
                                color: (current.transition ?? '') == e.key ||
                                        '${current.transition}:${current.way}' == e.key
                                    ? const Color(0xFF38D9FF)
                                    : Colors.transparent)),
                        child: e.key.isEmpty
                            ? const Icon(Icons.block)
                            : TransitionView(
                                key: ValueKey(e.key),
                                type: e.key.split(':')[0],
                                way: e.key.split(':').last,
                                span: 1200,
                                frames: frames),
                      ),
                      Text(e.value, style: const TextStyle(fontSize: 10)),
                    ]),
                  ),
                ),
            ]),
          ),
          if (current.transition != null) ...[
            Row(children: [
              Text('المدة ${(current.span / 1000).toStringAsFixed(1)} ث'),
              Expanded(
                child: Slider(
                    min: 200,
                    max: maxSpan.toDouble(),
                    value: current.span.clamp(200, maxSpan).toDouble(),
                    onChanged: (v) => apply({'n': v.round()})),
              ),
            ]),
            if (_directed.contains(current.transition))
              chips(_ways, current.way, 'd'),
            chips(_eases, current.ease, 'c'),
          ],
          TextButton(
              onPressed: () => onAll(current),
              child: const Text('تطبيق على كل نقاط الانتقال')),
        ]),
      );
    }),
  );
}
