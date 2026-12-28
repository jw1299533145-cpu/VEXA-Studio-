import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pro_video_editor/pro_video_editor.dart';
import '../../models/project.dart';

/// Scrolling timeline with a fixed centre playhead, thumbnails, trim handles
/// and pinch zoom. All times are source milliseconds laid end to end.
class Timeline extends StatefulWidget {
  const Timeline({
    super.key,
    required this.video,
    required this.duration,
    required this.clips,
    required this.selected,
    required this.time,
    required this.onSeek,
    required this.onSelect,
    required this.onTrimStart,
    required this.onTrim,
    required this.onTrimEnd,
    required this.onTransition,
  });
  final ValueChanged<int> onTransition;
  final String video;
  final int duration, selected, time;
  final List<Clip> clips;
  final ValueChanged<int> onSeek, onSelect;
  final VoidCallback onTrimStart, onTrimEnd;
  final void Function(bool left, int deltaMs) onTrim;

  @override
  State<Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<Timeline> {
  static const tile = 56.0, count = 40;
  List<Uint8List> thumbs = [];
  double pps = 40, startPps = 40, scrub = 0; // pps: pixels per second

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final result = await ProVideoEditor.instance.getThumbnails(
        ThumbnailConfigs(
          video: EditorVideo.file(File(widget.video)),
          outputFormat: ThumbnailFormat.jpeg,
          timestamps: [
            for (var i = 0; i < count; i++)
              Duration(milliseconds: widget.duration * i ~/ count)
          ],
          outputSize: const Size(112, 112),
          boxFit: ThumbnailBoxFit.cover,
        ),
      );
      if (mounted) setState(() => thumbs = result);
    } catch (_) {
      // The timeline still works without pictures.
    }
  }

  double _px(int ms) => ms * pps / 1000;
  int _ms(double px) => (px * 1000 / pps).round();

  // A slim, soft marker with a wider invisible touch area.
  Widget _handle(double x, bool left) => Positioned(
        left: x,
        top: 0,
        bottom: 0,
        width: 24,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => widget.onTrimStart(),
          onHorizontalDragUpdate: (d) => widget.onTrim(left, _ms(d.delta.dx)),
          onHorizontalDragEnd: (_) => widget.onTrimEnd(),
          child: Align(
            alignment: left ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 9,
              height: 34,
              decoration: BoxDecoration(
                  color: Colors.white54,
                  borderRadius: BorderRadius.circular(4)),
              child: Icon(left ? Icons.chevron_left : Icons.chevron_right,
                  color: Colors.black54, size: 9),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        child: LayoutBuilder(builder: (_, box) {
          final centre = box.maxWidth / 2;
          final origin = centre - _px(widget.time);
          final items = <Widget>[], handles = <Widget>[];
          var x = origin;
          final joints = <Widget>[];
          var edge = origin;
          for (var i = 0; i < widget.clips.length - 1; i++) {
            edge += _px(widget.clips[i].length);
            if (edge < -20 || edge > box.maxWidth + 20) continue;
            final on = widget.clips[i].transition != null;
            joints.add(Positioned(
              left: edge - 15,
              top: 13,
              width: 30,
              height: 30,
              child: GestureDetector(
                onTap: () => widget.onTransition(i),
                child: Container(
                  decoration: BoxDecoration(
                      color: on ? const Color(0xFF38D9FF) : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF8B3DFF), width: 2)),
                  child: Icon(on ? Icons.auto_awesome_motion : Icons.add,
                      size: 18, color: Colors.black),
                ),
              ),
            ));
          }
          for (var i = 0; i < widget.clips.length; i++) {
            final c = widget.clips[i], w = _px(c.length), left = x;
            x += w;
            if (left + w < 0 || left > box.maxWidth) continue;
            final first = left < 0 ? (-left / tile).floor() : 0;
            final pictures = <Widget>[
              for (var t = first;
                  t * tile < w && left + t * tile < box.maxWidth;
                  t++)
                if (thumbs.isNotEmpty)
                  Positioned(
                    left: t * tile,
                    top: 0,
                    bottom: 0,
                    width: tile,
                    child: Image.memory(
                      thumbs[((c.start + _ms(t * tile)) *
                              thumbs.length ~/
                              widget.duration)
                          .clamp(0, thumbs.length - 1)
                          .toInt()],
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  ),
            ];
            items.add(Positioned(
              left: left,
              top: 4,
              bottom: 4,
              width: w,
              child: GestureDetector(
                onTap: () => widget.onSelect(i),
                child: Container(
                  foregroundDecoration: BoxDecoration(
                    border: Border.all(
                        color: i == widget.selected
                            ? Colors.white
                            : Colors.black,
                        width: 2),
                  ),
                  color: const Color(0xFF26305A),
                  child: ClipRect(child: Stack(children: pictures)),
                ),
              ),
            ));
            if (i == widget.selected) {
              handles
                ..add(_handle(left - 24, true))
                ..add(_handle(left + w, false));
            }
          }
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: (_) {
              startPps = pps;
              scrub = widget.time.toDouble();
            },
            onScaleUpdate: (d) {
              if (d.pointerCount > 1) {
                setState(() =>
                    pps = (startPps * d.horizontalScale).clamp(2, 200).toDouble());
              } else {
                final total =
                    widget.clips.fold<int>(0, (sum, c) => sum + c.length);
                scrub = (scrub - d.focalPointDelta.dx * 1000 / pps)
                    .clamp(0, total)
                    .toDouble();
                widget.onSeek(scrub.round());
              }
            },
            child: ClipRect(
              child: Stack(children: [
                ...items,
                ...handles,
                ...joints,
                Positioned(
                  left: centre - 1,
                  top: 0,
                  bottom: 0,
                  width: 2,
                  child: const IgnorePointer(
                      child: ColoredBox(color: Color(0xFF38D9FF))),
                ),
              ]),
            ),
          );
        }),
      );
}
