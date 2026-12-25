import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pro_video_editor/pro_video_editor.dart';
import '../../core/store.dart';
import '../../models/project.dart';
import 'export_sheet.dart';
import '../filters/filters.dart';

/// Centre crop matching the preview, with even dimensions for the encoder.
ExportTransform? cropFor(Size source, double ratio) {
  if (ratio == 0 || source.isEmpty) return null;
  var w = source.width, h = source.height;
  if (w / h > ratio) {
    w = h * ratio;
  } else {
    h = w / ratio;
  }
  final cw = w.floor() & ~1, ch = h.floor() & ~1;
  return ExportTransform(
    x: (source.width - cw) ~/ 2,
    y: (source.height - ch) ~/ 2,
    width: cw,
    height: ch,
  );
}

/// Renders the timeline to MP4 (cuts and speed) and saves it to the gallery.
Future<void> exportVideo(
    BuildContext context, String video, List<Clip> clips, Size size) async {
  final crop = cropFor(size, Store.ratio);
  final w = crop?.width ?? size.width.round();
  final h = crop?.height ?? size.height.round();
  final seconds =
      clips.fold<double>(0, (sum, c) => sum + c.length / c.speed) / 1000;
  final choice = await askQuality(context, min(w, h), seconds);
  if (choice == null || !context.mounted) return;
  final scale = choice.shortSide == 0 ? null : choice.shortSide / min(w, h);
  final transform = crop == null && scale == null
      ? null
      : ExportTransform(
          x: crop?.x,
          y: crop?.y,
          width: crop?.width,
          height: crop?.height,
          scaleX: scale,
          scaleY: scale,
        );
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          CircularProgressIndicator(),
          SizedBox(width: 20),
          Expanded(child: Text('جارٍ التصدير، لا تغلق التطبيق')),
        ]),
      ),
    ),
  );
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
      at = end;
    }
    final data = VideoRenderData(
      colorFilters: looks,
      transform: transform,
      bitrate: choice.bitrate,
      videoSegments: [
        for (final c in clips)
          VideoSegment(
            video: EditorVideo.file(File(video)),
            startTime: Duration(milliseconds: c.start),
            endTime: Duration(milliseconds: c.end),
            playbackSpeed: c.speed,
          ),
      ],
    );
    await ProVideoEditor.instance.renderVideoToFile(out, data);
    await Gal.putVideo(out);
    await File(out).delete();
  } catch (e) {
    message = 'فشل التصدير: $e';
  }
  navigator.pop();
  messenger.showSnackBar(SnackBar(content: Text(message)));
}
