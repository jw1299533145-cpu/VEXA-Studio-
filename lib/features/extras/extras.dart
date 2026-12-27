import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pro_video_editor/pro_video_editor.dart' hide ColorFilter;
import '../../core/store.dart';

const effectNames = {
  'glow': 'توهج', 'glitch': 'تشويش', 'vhs': 'شريط VHS', //
  'oldFilm': 'فيلم قديم', 'rgbSplit': 'انقسام ألوان', 'shake': 'اهتزاز',
  'zoomPulse': 'نبض زوم', 'vignette': 'إطار معتم', 'filmGrain': 'حبيبات',
  'pixelate': 'بكسلة', 'mirror': 'مرآة', 'kaleidoscope': 'مشكال',
  'splitScreen': 'أربع شاشات', 'wave': 'موج', 'strobe': 'ومضات',
};

VideoEffect effectOf(String key, Duration from, Duration to) => switch (key) {
      'glow' => VideoEffect.glow(startTime: from, endTime: to),
      'glitch' => VideoEffect.glitch(startTime: from, endTime: to),
      'vhs' => VideoEffect.vhs(startTime: from, endTime: to),
      'oldFilm' => VideoEffect.oldFilm(startTime: from, endTime: to),
      'rgbSplit' => VideoEffect.rgbSplit(startTime: from, endTime: to),
      'shake' => VideoEffect.shake(startTime: from, endTime: to),
      'zoomPulse' => VideoEffect.zoomPulse(startTime: from, endTime: to),
      'vignette' => VideoEffect.vignette(startTime: from, endTime: to),
      'filmGrain' => VideoEffect.filmGrain(startTime: from, endTime: to),
      'pixelate' => VideoEffect.pixelate(startTime: from, endTime: to),
      'mirror' => VideoEffect.mirror(startTime: from, endTime: to),
      'kaleidoscope' => VideoEffect.kaleidoscope(startTime: from, endTime: to),
      'splitScreen' => VideoEffect.splitScreen(startTime: from, endTime: to),
      'wave' => VideoEffect.wave(startTime: from, endTime: to),
      _ => VideoEffect.strobe(startTime: from, endTime: to),
    };

const transitionNames = {
  'dissolve': 'تلاشي', 'fadeToBlack': 'إلى الأسود', //
  'fadeToWhite': 'إلى الأبيض', 'slide': 'انزلاق', 'push': 'دفع',
  'wipe': 'مسح', 'zoomIn': 'تقريب', 'zoomOut': 'إبعاد', 'spin': 'دوران',
  'whipPan': 'خطف', 'blur': 'ضبابي', 'glitch': 'تشويش', 'flash': 'وميض',
  'iris': 'عدسة',
};

ClipTransition? transitionOf(String? key) => key == null
    ? null
    : ClipTransition(
        type: ClipTransitionType.values.byName(key),
        duration: const Duration(milliseconds: 500),
      );

Future<void> pickMusic() async {
  final file = await openFile(acceptedTypeGroups: const [
    XTypeGroup(label: 'audio', mimeTypes: ['audio/*'])
  ]);
  if (file == null) return;
  final dir = (await getApplicationDocumentsDirectory()).path;
  final path = '$dir/music_${DateTime.now().millisecondsSinceEpoch}';
  await file.saveTo(path);
  Store.music = {'path': path, 'name': file.name, 'volume': 0.8};
}

/// A short bottom sheet that rebuilds itself after each change.
Future<void> showPanel(BuildContext context,
        List<Widget> Function(StateSetter set, BuildContext c) build) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      barrierColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (c, set) => SizedBox(
          height: 190,
          child:
              ListView(padding: const EdgeInsets.all(8), children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                  icon: const Icon(Icons.check),
                  onPressed: () => Navigator.pop(c)),
            ),
            ...build(set, c),
          ]),
        ),
      ),
    );

const _icons = {
  'glow': Icons.flare, 'glitch': Icons.broken_image, 'vhs': Icons.videocam, //
  'oldFilm': Icons.theaters, 'rgbSplit': Icons.filter_b_and_w,
  'shake': Icons.vibration, 'zoomPulse': Icons.center_focus_strong,
  'vignette': Icons.vignette, 'filmGrain': Icons.grain,
  'pixelate': Icons.grid_on, 'mirror': Icons.flip,
  'kaleidoscope': Icons.hive, 'splitScreen': Icons.grid_view,
  'wave': Icons.waves, 'strobe': Icons.bolt,
};

/// A glowing round effect button; each effect gets its own hue.
Widget effectTile(String key, VoidCallback onTap) {
  final hue = effectNames.keys.toList().indexOf(key) * 360 / effectNames.length;
  final color = HSVColor.fromAHSV(1, hue, 0.75, 1).toColor();
  return InkWell(
    onTap: onTap,
    child: SizedBox(
      width: 70,
      child: Column(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.5),
            gradient: RadialGradient(
                colors: [color.withAlpha(150), const Color(0xFF14152B)]),
            boxShadow: [BoxShadow(color: color.withAlpha(90), blurRadius: 10)],
          ),
          child: Icon(_icons[key], color: Colors.white),
        ),
        const SizedBox(height: 4),
        Text(effectNames[key]!,
            maxLines: 1, style: const TextStyle(fontSize: 10)),
      ]),
    ),
  );
}

Widget volumeRow(String label, double value, ValueChanged<double> onChanged) =>
    Row(children: [
      SizedBox(width: 90, child: Text(label)),
      Expanded(child: Slider(value: value, onChanged: onChanged)),
      Text('${(value * 100).round()}%'),
    ]);
