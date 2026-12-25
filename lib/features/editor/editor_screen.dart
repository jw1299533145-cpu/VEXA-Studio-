import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../../core/store.dart';
import '../../models/project.dart';
import '../export/export.dart';

const panel = Color(0xFF15172A);

class EditorScreen extends StatefulWidget {
  const EditorScreen(this.video, this.clips, {super.key});
  final String video;
  final List<Clip> clips;
  @override
  State<EditorScreen> createState() => _EditorState();
}

class _EditorState extends State<EditorScreen> {
  late final VideoPlayerController player =
      VideoPlayerController.file(File(widget.video));
  late List<Clip> clips = [...widget.clips];
  final undo = <List<Clip>>[], redo = <List<Clip>>[];
  int selected = 0;
  bool ready = false, failed = false;
  Offset mini = const Offset(8, 8);

  int get position => player.value.position.inMilliseconds;
  Clip get current => clips[selected];

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    player.initialize().then((_) {
      if (!mounted) return;
      if (clips.isEmpty) clips = [Clip(0, player.value.duration.inMilliseconds)];
      player.addListener(_tick);
      setState(() => ready = true);
      _select(0);
    }).catchError((_) {
      if (mounted) setState(() => failed = true);
    });
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    player.dispose();
    super.dispose();
  }

  // Skips removed parts while playing.
  void _tick() {
    if (!player.value.isPlaying && !player.value.isCompleted) return;
    if (position < current.end - 30) return;
    if (selected + 1 < clips.length) {
      final wasPlaying = player.value.isPlaying;
      _select(selected + 1);
      if (wasPlaying) player.play();
    } else if (player.value.isPlaying) {
      player.pause();
    }
  }

  void _select(int i) {
    setState(() => selected = i);
    player.seekTo(Duration(milliseconds: current.start));
    player.setPlaybackSpeed(current.speed);
  }

  void _seek(int ms) => player.seekTo(
      Duration(milliseconds: ms.clamp(current.start, current.end).toInt()));

  void _edit(List<Clip> next) {
    if (identical(next, clips)) return;
    setState(() {
      undo.add(clips);
      redo.clear();
      clips = next;
      selected = selected.clamp(0, clips.length - 1).toInt();
    });
    player.setPlaybackSpeed(current.speed);
    _save();
  }

  void _history(List<List<Clip>> from, List<List<Clip>> to) {
    to.add(clips);
    clips = from.removeLast();
    _select(selected.clamp(0, clips.length - 1).toInt());
    _save();
  }

  Future<void> _save() => Store.save(widget.video, clips);

  Widget _button(IconData icon, String tip, VoidCallback? onTap) =>
      IconButton(icon: Icon(icon), tooltip: tip, onPressed: onTap);

  Widget _video() => Opacity(opacity: current.opacity, child: VideoPlayer(player));

  Widget _slider(String label, double value, double min, double max,
          Clip Function(double) change) =>
      Column(children: [
        Text('$label ${value.toStringAsFixed(2)}'),
        Slider(
          value: value,
          min: min,
          max: max,
          onChangeStart: (_) => undo.add([...clips]),
          onChanged: (v) {
            setState(() => clips[selected] = change(v));
            player.setPlaybackSpeed(current.speed);
          },
          onChangeEnd: (_) {
            redo.clear();
            _save();
          },
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return Scaffold(
          appBar: AppBar(),
          body: Center(
              child: failed
                  ? const Text('تعذر فتح هذا الفيديو')
                  : const CircularProgressIndicator()));
    }
    final ratio = player.value.aspectRatio;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Row(children: [
              // first child is on the right in RTL: smart mini preview
              Container(
                width: 180,
                color: panel,
                child: LayoutBuilder(
                  builder: (_, box) => Stack(children: [
                    Positioned(
                      left: mini.dx,
                      top: mini.dy,
                      child: GestureDetector(
                        onPanUpdate: (d) => setState(() => mini = Offset(
                            (mini.dx + d.delta.dx).clamp(0, 30).toDouble(),
                            (mini.dy + d.delta.dy)
                                .clamp(0, (box.maxHeight - 100).clamp(0, 999))
                                .toDouble())),
                        child: SizedBox(
                          width: 150,
                          height: 100,
                          child: Center(
                              child: AspectRatio(aspectRatio: ratio, child: _video())),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  child: Center(
                      child: AspectRatio(aspectRatio: ratio, child: _video())),
                ),
              ),
              Container(
                width: 190,
                color: panel,
                child: ListView(padding: const EdgeInsets.all(8), children: [
                  _slider('السرعة', current.speed, 0.25, 2,
                      (v) => current.copy(speed: v)),
                  _slider('الشفافية (معاينة)', current.opacity, 0, 1,
                      (v) => current.copy(opacity: v)),
                ]),
              ),
            ]),
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(children: [
              ValueListenableBuilder(
                valueListenable: player,
                builder: (_, v, __) =>
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _button(Icons.undo, 'تراجع',
                      undo.isEmpty ? null : () => _history(undo, redo)),
                  _button(Icons.redo, 'إعادة',
                      redo.isEmpty ? null : () => _history(redo, undo)),
                  _button(Icons.skip_previous, 'إطار للخلف', () => _seek(position - 33)),
                  _button(v.isPlaying ? Icons.pause : Icons.play_arrow, 'تشغيل',
                      () {
                    if (v.isPlaying) {
                      player.pause();
                    } else {
                      if (position >= current.end - 40) _select(0);
                      player.play();
                    }
                  }),
                  _button(Icons.skip_next, 'إطار للأمام', () => _seek(position + 33)),
                  _button(Icons.content_cut, 'تقسيم',
                      () => _edit(splitClip(clips, selected, position))),
                  _button(
                      Icons.delete,
                      'حذف',
                      clips.length < 2
                          ? null
                          : () {
                              _edit([...clips]..removeAt(selected));
                              _select(selected);
                            }),
                  _button(Icons.file_download, 'تصدير MP4', () async {
                    await player.pause();
                    if (context.mounted) {
                      await exportVideo(context, widget.video, clips);
                    }
                  }),
                  Text('${(v.position.inMilliseconds / 1000).toStringAsFixed(2)} / '
                      '${(v.duration.inMilliseconds / 1000).toStringAsFixed(2)}'),
                ]),
              ),
              Slider(
                min: current.start.toDouble(),
                max: current.end.toDouble(),
                value: position.clamp(current.start, current.end).toDouble(),
                onChanged: (v) => setState(() => _seek(v.round())),
              ),
              SizedBox(
                height: 48,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (var i = 0; i < clips.length; i++)
                    GestureDetector(
                      onTap: () => _select(i),
                      child: Container(
                        width: (clips[i].length / 100).clamp(48, 600).toDouble(),
                        margin: const EdgeInsets.all(2),
                        alignment: Alignment.center,
                        color: i == selected
                            ? const Color(0xFF8B3DFF)
                            : const Color(0xFF26305A),
                        child: Text('${i + 1}'),
                      ),
                    ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
