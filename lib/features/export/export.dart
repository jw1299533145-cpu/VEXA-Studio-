import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pro_video_editor/pro_video_editor.dart';
import '../../models/project.dart';

/// Renders the timeline to MP4 (cuts and speed) and saves it to the gallery.
Future<void> exportVideo(
    BuildContext context, String video, List<Clip> clips) async {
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
    final data = VideoRenderData(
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
