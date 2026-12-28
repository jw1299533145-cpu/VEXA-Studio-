import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pro_video_editor/pro_video_editor.dart';
import '../../core/store.dart';
import '../editor/crop_preview.dart';
import '../../models/project.dart';
import 'export_sheet.dart';
import '../extras/extras.dart';
import '../extras/transitions.dart';
import '../filters/filters.dart';

/// The preview's framing in source pixels, with even dimensions.
ExportTransform? cropFor(Size source) {
  final r = effectiveCrop(source);
  if (source.isEmpty || r == const Rect.fromLTWH(0, 0, 1, 1)) return null;
  return ExportTransform(
    x: (r.left * source.width).floor(),
    y: (r.top * source.height).floor(),
    width: (r.width * source.width).floor() & ~1,
    height: (r.height * source.height).floor() & ~1,
  );
}

/// Renders the timeline to MP4 (cuts and speed) and saves it to the gallery.
Future<void> exportVideo(
    BuildContext context, String video, List<Clip> clips, Size size) async {
  final crop = cropFor(size);
  final frame = canvasOf(size);
  var w = crop?.width ?? frame.width.floor() & ~1;
  var h = crop?.height ?? frame.height.floor() & ~1;
  final seconds =
      clips.fold<double>(0, (sum, c) => sum + c.length / c.speed) / 1000;
  final choice = await askQuality(context, min(w, h), seconds);
  if (choice == null || !context.mounted) return;
  final scale = choice.shortSide == 0 ? null : choice.shortSide / min(w, h);
  // With black bars the encoder pads to this size (contain), no cropping.
  final canvas = boxed;
  if (canvas && scale != null) {
    w = (w * scale).round() & ~1;
    h = (h * scale).round() & ~1;
  }
  final moved = Store.turns != 0 || Store.flipX || Store.flipY;
  final transform = !moved && (canvas || (crop == null && scale == null))
      ? null
      : ExportTransform(
          x: crop?.x,
          y: crop?.y,
          width: crop?.width,
          height: crop?.height,
          scaleX: canvas ? null : scale,
          scaleY: canvas ? null : scale,
          rotateTurns: Store.turns,
          flipX: Store.flipX,
          flipY: Store.flipY,
        );
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final task = 'vexa_${DateTime.now().millisecondsSinceEpoch}';
  var cancelled = false;
  VoidCallback cancel = () {};
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: StreamBuilder<ProgressModel>(
          stream: ProVideoEditor.instance.progressStreamById(task),
          builder: (_, snap) {
            final p = snap.data?.progress ?? 0.0;
            return Column(mainAxisSize: MainAxisSize.min, children: [
              LinearProgressIndicator(value: p == 0 ? null : p),
              const SizedBox(height: 12),
              Text(p == 0 ? 'جارٍ التجهيز…' : 'جارٍ التصدير ${(p * 100).round()}%'),
            ]);
          },
        ),
        actions: [
          TextButton(
              onPressed: () => cancel(), child: const Text('إلغاء التصدير')),
        ],
      ),
    ),
  );
  cancel = () {
    cancelled = true;
    ProVideoEditor.instance.cancel(task).catchError((_) {});
  };
  var message = 'تم حفظ الفيديو في المعرض';
  try {
    final dir = await getTemporaryDirectory();
    final out = '${dir.path}/vexa_${DateTime.now().millisecondsSinceEpoch}.mp4';
    // Filter times are positions on the exported timeline (after speed).
    var at = 0.0;
    final looks = <ColorFilter>[];
    for (final c in clips) {
      final end = at + c.length / c.speed;
      if (c.matrix != null) {
        looks.add(ColorFilter(
          matrix: blend(c.matrix!, c.strength),
          startTime: Duration(milliseconds: at.round()),
          endTime: Duration(milliseconds: end.round()),
        ));
      }
      if (c.adjusted) {
        looks.add(ColorFilter(
          matrix: matrixOf(c.adjust),
          startTime: Duration(milliseconds: at.round()),
          endTime: Duration(milliseconds: end.round()),
        ));
      }
      at = end - (c == clips.last ? 0 : overlapOf(c));
    }
    // Timeline time -> time in the exported video (speed changes it).
    Duration outTime(int time) {
      var before = 0, result = 0.0;
      for (final c in clips) {
        final part = min(max(time - before, 0), c.length);
        result += part / c.speed;
        // Overlapping transitions pull everything after them earlier.
        if (time > before + c.length && c != clips.last) {
          result -= overlapOf(c);
        }
        before += c.length;
      }
      return Duration(milliseconds: result.round());
    }

    final layers = <ImageLayer>[];
    for (final t in Store.texts) {
      if (outTime(t.end) <= outTime(t.start)) continue;
      Future<void> add(double p, Duration from, Duration to) async {
        final recorder = ui.PictureRecorder();
        final time = t.start + (from - outTime(t.start)).inMilliseconds;
        t
            .at(time)
            .paint(Canvas(recorder), Size(w.toDouble(), h.toDouble()), p);
        final image = await recorder.endRecording().toImage(w, h);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        layers.add(ImageLayer(
          image: EditorLayerImage.memory(png!.buffer.asUint8List()),
          startTime: from,
          endTime: to,
        ));
      }

      var from = outTime(t.start);
      final to = outTime(t.end);
      // The entrance animation is baked as short timed frames.
      if (t.motion != 'none') {
        const step = Duration(milliseconds: 50);
        for (var k = 0; k < 10 && from + step < to; k++) {
          await add(k / 10, from, from + step);
          from += step;
        }
      }
      // Keyframed layers are baked in small steps (at most 80 pictures).
      if (t.keys.length > 1) {
        final total = (to - from).inMilliseconds;
        final step = Duration(milliseconds: max(100, total ~/ 80));
        while (from + step < to) {
          await add(1, from, from + step);
          from += step;
        }
      }
      await add(1, from, to);
    }
    final data = VideoRenderData(
      id: task,
      imageLayers: layers,
      effects: [
        for (final e in Store.effects)
          if (outTime(e['z']) > outTime(e['a']))
            effectOf(e['k'], outTime(e['a']), outTime(e['z']))
      ],
      audioTracks: [
        if (Store.music != null)
          VideoAudioTrack(
            path: Store.music!['path'],
            volume: (Store.music!['volume'] as num).toDouble(),
            fadeOutDuration: const Duration(seconds: 1),
          )
      ],
      colorFilters: looks,
      transform: transform,
      bitrate: choice.bitrate,
      qualityConfig: canvas
          ? VideoQualityConfig.custom(
              bitrate: choice.bitrate,
              resolution: Size(w.toDouble(), h.toDouble()))
          : null,
      videoSegments: [
        for (final c in clips)
          VideoSegment(
            video: EditorVideo.file(File(video)),
            startTime: Duration(milliseconds: c.start),
            endTime: Duration(milliseconds: c.end),
            playbackSpeed: c.speed,
            reverseVideo: c.reverse,
            volume: c.volume,
            transition: transitionOf(c),
          ),
      ],
    );
    if (cancelled) throw StateError('cancelled');
    await ProVideoEditor.instance.renderVideoToFile(out, data);
    await Gal.putVideo(out);
    await File(out).delete();
  } catch (e) {
    message = cancelled ? 'أُلغي التصدير' : 'فشل التصدير: $e';
  }
  navigator.pop();
  messenger.showSnackBar(SnackBar(content: Text(message)));
}
