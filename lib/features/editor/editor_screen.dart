import 'dart:async';
import 'dart:math';
import 'dart:io';
import 'dart:typed_data';
import 'package:pro_video_editor/pro_video_editor.dart' hide ColorFilter;
import 'dart:ui' as ui show Clip;
import '../filters/filters.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../../core/store.dart';
import '../../models/project.dart';
import '../export/export.dart';
import 'ratio_menu.dart';
import 'mini_screen.dart';
import '../../models/text_item.dart';
import '../text/text_panel.dart';
import '../text/text_tools.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'crop_preview.dart';
import '../extras/extras.dart';
import '../extras/transitions.dart';
import '../library/library.dart';
import '../extras/effect_preview.dart';
import '../timeline/timeline.dart';

const panel = Color(0xFF14152B);
const violet = Color(0xFF8B3DFF), cyan = Color(0xFF38D9FF);

/// One undo step: the clips and the framing together.
typedef Shot = ({
  List<Clip> clips,
  double ratio,
  Rect? crop,
  List<TextItem> texts
});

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
  final undo = <Shot>[], redo = <Shot>[];
  int selected = 0, tool = 3;
  VideoPlayerController? music;
  Widget? passing; // transition playing over the preview
  Timer? passTimer;
  bool tall = true; // expanded timeline lanes
  int text = -1; // selected text layer
  double textSize = 0, textAngle = 0;
  bool ready = false, failed = false, cropping = false;
  Offset mini = const Offset(8, 8);

  int get position => player.value.position.inMilliseconds;
  Clip get current => clips[selected];

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    player.initialize().then((_) {
      if (!mounted) return;
      if (clips.isEmpty) clips = [Clip(0, player.value.duration.inMilliseconds)];
      player.addListener(_tick);
      player.addListener(_syncMusic);
      _loadMusic();
      for (final t in Store.texts) {
        final path = t.image;
        if (path != null) {
          TextItem.load(path).then((_) {
            if (mounted) setState(() {});
          }).catchError((_) {});
        }
      }
      setState(() => ready = true);
      _select(0);
    }).catchError((_) {
      if (mounted) setState(() => failed = true);
    });
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    player.dispose();
    music?.dispose();
    passTimer?.cancel();
    super.dispose();
  }

  // Skips removed parts while playing.
  void _tick() {
    if (!player.value.isPlaying && !player.value.isCompleted) return;
    if (position < current.end - 30) return;
    if (selected + 1 < clips.length) {
      final wasPlaying = player.value.isPlaying;
      final leaving = current;
      _select(selected + 1);
      if (wasPlaying) player.play();
      if (wasPlaying && leaving.transition != null) _playTransition(leaving);
    } else if (player.value.isPlaying) {
      player.pause();
    }
  }

  void _select(int i) {
    setState(() => selected = i);
    player.seekTo(Duration(milliseconds: current.start));
    player.setPlaybackSpeed(current.speed);
    player.setVolume(current.volume);
  }

  void _seek(int ms) => player.seekTo(
      Duration(milliseconds: ms.clamp(current.start, current.end).toInt()));

  void _edit(List<Clip> next) {
    if (identical(next, clips)) return;
    setState(() {
      _remember();
      clips = next;
      selected = selected.clamp(0, clips.length - 1).toInt();
    });
    player.setPlaybackSpeed(current.speed);
    _save();
  }

  Shot _shot() => (
        clips: [...clips],
        ratio: Store.ratio,
        crop: Store.crop,
        texts: [...Store.texts]
      );

  void _remember() {
    undo.add(_shot());
    redo.clear();
  }

  void _history(List<Shot> from, List<Shot> to) {
    to.add(_shot());
    final shot = from.removeLast();
    clips = [...shot.clips];
    Store.ratio = shot.ratio;
    Store.crop = shot.crop;
    Store.texts = [...shot.texts];
    text = -1;
    _select(selected.clamp(0, clips.length - 1).toInt());
    _save();
  }

  Future<void> _save() => Store.save(widget.video, clips);

  int _before(int i) =>
      clips.take(i).fold<int>(0, (sum, c) => sum + c.length);

  int _time() =>
      _before(selected) +
      (position - current.start).clamp(0, current.length).toInt();

  void _seekTimeline(int time) {
    if (player.value.isPlaying) player.pause();
    var i = 0;
    while (i < clips.length - 1 && time >= _before(i + 1)) {
      i++;
    }
    if (i != selected) {
      setState(() => selected = i);
      player.setPlaybackSpeed(current.speed);
    }
    _seek(current.start + time - _before(i));
  }

  void _trim(bool left, int delta) {
    final c = current;
    final total = player.value.duration.inMilliseconds;
    if (c.length < 200) return;
    final next = left
        ? c.copy(start: (c.start + delta).clamp(0, c.end - 200).toInt())
        : c.copy(end: (c.end + delta).clamp(c.start + 200, total).toInt());
    setState(() => clips[selected] = next);
    _seek(left ? next.start : next.end);
  }

  Widget _button(IconData icon, String tip, VoidCallback? onTap) => IconButton(
      icon: Icon(icon),
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      onPressed: onTap);

  Widget _frame() => Opacity(
        opacity: current.opacity,
        child: ColorFiltered(
          colorFilter: ColorFilter.matrix(blend(
              current.matrix ?? matrixOf(const [0, 1, 1, 0, 0, 0]),
              current.strength)),
          child: ColorFiltered(
            colorFilter: ColorFilter.matrix(matrixOf(current.adjust)),
            child: Transform.flip(
              flipX: Store.flipX,
              flipY: Store.flipY,
              child: RotatedBox(
                  quarterTurns: Store.turns, child: VideoPlayer(player)),
            ),
          ),
        ),
      );

  Widget _video() {
    final size = source;
    final r = effectiveCrop(size);
    final canvas = canvasOf(size);
    // Where the source sits on the canvas: centred, or shifted by the crop.
    final left = boxed ? (canvas.width - size.width) / 2 : -r.left * size.width;
    final top =
        boxed ? (canvas.height - size.height) / 2 : -r.top * size.height;
    return FittedBox(
      fit: boxed ? BoxFit.contain : BoxFit.cover,
      clipBehavior: ui.Clip.hardEdge,
      child: Container(
        width: canvas.width,
        height: canvas.height,
        color: Colors.black,
        child: Stack(children: [
          Positioned(
            left: left,
            top: top,
            width: size.width,
            height: size.height,
            child: EffectPreview(keys_: [
              for (final e in Store.effects)
                if (_time() >= e['a'] && _time() < e['z']) e['k'] as String
            ], child: _frame()),
          ),
          Positioned.fill(
            child: CustomPaint(
                painter: TextsPainter(
                    Store.texts, _time(), text, player.value.isPlaying)),
          ),
        ]),
      ),
    );
  }

  Widget _slider(String label, double value, double min, double max,
          Clip Function(double) change) =>
      Column(children: [
        Text('$label ${value.toStringAsFixed(2)}'),
        Slider(
          value: value,
          min: min,
          max: max,
          activeColor: cyan,
          onChangeStart: (_) => _remember(),
          onChanged: (v) {
            setState(() => clips[selected] = change(v));
            player.setPlaybackSpeed(current.speed);
          },
          onChangeEnd: (_) {
            _save();
          },
        ),
      ]);

  Widget _card(Widget child) => Container(
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: violet.withAlpha(70)),
        ),
        child: child,
      );

  Widget _tool(int i, IconData icon, String label) => InkWell(
        onTap: () => setState(() => tool = i),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 52,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: tool == i
                ? const LinearGradient(colors: [violet, Color(0xFF3D6BFF)])
                : null,
          ),
          child: Column(children: [
            Icon(icon, size: 20),
            Text(label, style: const TextStyle(fontSize: 10)),
          ]),
        ),
      );

  Widget _clipTool(IconData icon, String label, VoidCallback? onTap) =>
      TextButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 18),
          label: Text(label, style: const TextStyle(fontSize: 11)));

  void _soon(String name) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$name: قيد التطوير، لم تُنفَّذ بعد')));

  /// Placeholder for a tool that is laid out but not implemented yet.
  Widget _later(IconData icon, String name, {bool label = true}) => InkWell(
        onTap: () => _soon(name),
        child: Opacity(
          opacity: 0.45,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 20),
              if (label) Text(name, style: const TextStyle(fontSize: 9)),
            ]),
          ),
        ),
      );

  void _delete() {
    final next = [...clips];
    if (selected > 0) {
      next[selected - 1] = next[selected - 1].withTransition(null);
    }
    _edit(next..removeAt(selected));
    _select(selected);
  }

  Widget _panel() {
    if (tool == 1) {
      return _slider('السرعة', current.speed, 0.25, 2,
          (v) => current.copy(speed: v));
    }
    if (tool == 2) {
      return _slider('شفافية المعاينة', current.opacity, 0, 1,
          (v) => current.copy(opacity: v));
    }
    return Wrap(alignment: WrapAlignment.center, children: [
      _clipTool(Icons.copy, 'تكرار', _duplicate),
      _clipTool(Icons.restart_alt, 'سرعة عادية',
          () => _edit([...clips]..[selected] = current.copy(speed: 1))),
      _clipTool(Icons.arrow_back, 'نقل لليسار',
          selected > 0 ? () => _move(-1) : null),
      _clipTool(Icons.arrow_forward, 'نقل لليمين',
          selected < clips.length - 1 ? () => _move(1) : null),
    ]);
  }

  Future<void> _openFilters() async {
    await player.pause();
    Uint8List? picture;
    try {
      picture = (await ProVideoEditor.instance.getThumbnails(ThumbnailConfigs(
        video: EditorVideo.file(File(widget.video)),
        outputFormat: ThumbnailFormat.jpeg,
        timestamps: [Duration(milliseconds: position)],
        outputSize: const Size(200, 120),
        boxFit: ThumbnailBoxFit.cover,
      )))
          .first;
    } catch (_) {
      // Without a frame the tiles stay plain.
    }
    if (!mounted) return;
    var changed = false;
    void change(VoidCallback apply) {
      if (!changed) _remember();
      changed = true;
      setState(apply);
    }

    await showFilters(
      context,
      picture: picture,
      selected: current.filter,
      strength: current.strength,
      onPick: (name, m) => change(() =>
          clips[selected] = current.withLook(name, m, current.strength)),
      onStrength: (k) => change(() => clips[selected] =
          current.withLook(current.filter, current.matrix, k)),
      onAll: () => change(() => clips = [
            for (final c in clips)
              c.withLook(current.filter, current.matrix, current.strength)
          ]),
      onCancel: () {
        if (changed) _history(undo, redo);
        changed = false;
      },
    );
    _save();
  }

  Future<void> _addText({bool sticker = false}) async {
    await player.pause();
    if (!mounted) return;
    final value =
        sticker ? await askSticker(context) : await askText(context);
    if (value == null || !mounted) return;
    final total = _before(clips.length);
    final start = _time().clamp(0, total > 500 ? total - 500 : 0).toInt();
    _remember();
    setState(() {
      cropping = false;
      Store.texts = [
        ...Store.texts,
        TextItem.create(value, start, (start + 3000).clamp(0, total).toInt(),
            sticker ? 0.2 : 0.09)
      ];
      text = Store.texts.length - 1;
    });
    _save();
  }

  Future<void> _loadMusic() async {
    final old = music;
    music = null;
    await old?.dispose();
    final m = Store.music;
    if (m == null) return;
    final next = VideoPlayerController.file(File(m['path']));
    try {
      await next.initialize();
    } catch (_) {
      await next.dispose();
      return;
    }
    if (!mounted) return next.dispose();
    await next.setVolume((m['volume'] as num).toDouble());
    music = next;
  }

  /// Keeps the music in step with the video preview.
  void _syncMusic() {
    final track = music;
    if (track == null) return;
    if (player.value.isPlaying && !track.value.isPlaying) {
      final at = Duration(milliseconds: _time());
      if (at < track.value.duration) {
        track.seekTo(at).then((_) => track.play());
      }
    } else if (!player.value.isPlaying && track.value.isPlaying) {
      track.pause();
    }
  }

  void _saveAll() {
    if (!mounted) return;
    setState(() {});
    player.setVolume(current.volume);
    _save();
  }

  Future<void> _openAudio() async {
    await player.pause();
    if (!mounted) return;
    _remember();
    await showPanel(context, (set, c) {
      final m = Store.music;
      return [
        volumeRow('صوت المقطع', current.volume, (v) {
          set(() => clips[selected] = current.withSound(v));
          _saveAll();
        }),
        if (m != null) ...[
          volumeRow(
              'الموسيقى', (m['volume'] as num).toDouble(), (v) {
            set(() => m['volume'] = v);
            music?.setVolume(v);
            _saveAll();
          }),
          Text('${m['name']}', maxLines: 1),
        ],
        Wrap(spacing: 8, children: [
          FilledButton.icon(
              icon: const Icon(Icons.library_music),
              label: const Text('اختيار موسيقى'),
              onPressed: () async {
                await pickMusic();
                await _loadMusic();
                _saveAll();
                if (c.mounted) set(() {});
              }),
          if (m != null)
            OutlinedButton(
                onPressed: () async {
                  set(() => Store.music = null);
                  await _loadMusic();
                  _saveAll();
                },
                child: const Text('حذف الموسيقى')),
        ]),
      ];
    });
  }

  Future<void> _openEffects() async {
    await player.pause();
    if (!mounted) return;
    await showPanel(context, (set, c) {
      final total = _before(clips.length);
      return [
        const Text('المؤثر يبدأ من موضع التشغيل لمدة 3 ثوانٍ، '
            'ويظهر في المعاينة بشكل تقريبي'),
        Wrap(spacing: 6, children: [
          for (final e in effectNames.entries)
            effectTile(e.key, () {
                  final a = _time();
                  set(() => Store.effects.add({
                        'k': e.key,
                        'a': a,
                        'z': (a + 3000).clamp(0, total).toInt()
                      }));
                  _saveAll();
                  Navigator.pop(c);
                  player.play();
            }),
        ]),
        for (var i = 0; i < Store.effects.length; i++)
          ListTile(
            dense: true,
            title: Text('${effectNames[Store.effects[i]['k']]}: '
                '${(Store.effects[i]['a'] / 1000).toStringAsFixed(1)} - '
                '${(Store.effects[i]['z'] / 1000).toStringAsFixed(1)} ث'),
            trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  set(() => Store.effects.removeAt(i));
                  _saveAll();
                }),
          ),
      ];
    });
  }

  Future<void> _openColors() async {
    await player.pause();
    if (!mounted) return;
    _remember();
    const names = ['السطوع', 'التباين', 'التشبع', 'الحرارة', 'الصبغة', 'التلاشي'];
    const low = [-50.0, 0.5, 0.0, -40.0, -40.0, 0.0];
    const high = [50.0, 1.5, 2.0, 40.0, 40.0, 60.0];
    await showPanel(context, (set, c) {
      void apply(List<double> a) {
        set(() => clips[selected] = current.withAdjust(a));
        _saveAll();
      }

      return [
        for (var i = 0; i < 6; i++)
          Row(children: [
            SizedBox(width: 70, child: Text(names[i])),
            Expanded(
              child: Slider(
                  min: low[i],
                  max: high[i],
                  value: current.adjust[i],
                  onChanged: (v) => apply([...current.adjust]..[i] = v)),
            ),
          ]),
        Wrap(spacing: 8, children: [
          OutlinedButton(
              onPressed: () => apply(neutral), child: const Text('إعادة ضبط')),
          OutlinedButton(
              onPressed: () {
                set(() => clips = [
                      for (final k in clips) k.withAdjust(current.adjust)
                    ]);
                _saveAll();
              },
              child: const Text('تطبيق على الكل')),
        ]),
      ];
    });
  }

  Future<void> _openRotate() async {
    await player.pause();
    if (!mounted) return;
    _remember();
    void turn(StateSetter set, VoidCallback change) {
      set(change);
      Store.crop = null;
      _saveAll();
    }

    await showPanel(
        context,
        (set, c) => [
              Wrap(spacing: 8, children: [
                FilledButton.tonalIcon(
                    icon: const Icon(Icons.rotate_right),
                    label: const Text('تدوير 90°'),
                    onPressed: () =>
                        turn(set, () => Store.turns = (Store.turns + 1) % 4)),
                FilterChip(
                    label: const Text('قلب أفقي'),
                    selected: Store.flipX,
                    onSelected: (v) => turn(set, () => Store.flipX = v)),
                FilterChip(
                    label: const Text('قلب رأسي'),
                    selected: Store.flipY,
                    onSelected: (v) => turn(set, () => Store.flipY = v)),
                FilterChip(
                    label: const Text('عكس تشغيل المقطع'),
                    selected: current.reverse,
                    onSelected: (v) {
                      set(() => clips[selected] = current.withReverse(v));
                      _saveAll();
                    }),
              ]),
              const Text('عكس التشغيل يظهر في الملف المصدَّر فقط'),
            ]);
  }

  /// Source size after rotation.
  Size get source {
    final s = player.value.size;
    return Store.turns.isOdd ? Size(s.height, s.width) : s;
  }

  final frameCache = <String, List<Uint8List>>{};

  Future<List<Uint8List>> _frames(Clip a, Clip b) async {
    final key = '${a.start}-${a.end}-${b.start}-${b.end}';
    final cached = frameCache[key];
    if (cached != null) return cached;
    try {
      return frameCache[key] =
          await ProVideoEditor.instance.getThumbnails(ThumbnailConfigs(
        video: EditorVideo.file(File(widget.video)),
        outputFormat: ThumbnailFormat.jpeg,
        timestamps: [
          Duration(milliseconds: (a.start + a.end) ~/ 2),
          Duration(milliseconds: (b.start + b.end) ~/ 2)
        ],
        outputSize: const Size(320, 180),
        boxFit: ThumbnailBoxFit.cover,
      ));
    } catch (_) {
      return const [];
    }
  }

  Future<void> _playTransition(Clip c) async {
    final at = clips.indexOf(c);
    if (at < 0 || at >= clips.length - 1) return;
    final frames = await _frames(c, clips[at + 1]);
    if (!mounted) return;
    setState(() => passing = TransitionView(
        key: UniqueKey(),
        type: c.transition!,
        way: c.way,
        span: c.span,
        frames: frames,
        loop: false));
    passTimer?.cancel();
    passTimer = Timer(Duration(milliseconds: c.span), () {
      if (mounted) setState(() => passing = null);
    });
  }

  /// Plays from just before the joint so the transition can be seen.
  Future<void> _preview(int i) async {
    _select(i);
    final from = (current.end - 1200).clamp(current.start, current.end);
    await player.seekTo(Duration(milliseconds: from.toInt()));
    await player.play();
  }

  Future<void> _openTransitions([int? joint]) async {
    await player.pause();
    if (!mounted) return;
    final i = joint ?? selected;
    if (i >= clips.length - 1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('قسّم الفيديو أولاً، ثم اضغط المربع بين المقطعين')));
      return;
    }
    _select(i);
    final a = clips[i], b = clips[i + 1];
    final frames = await _frames(a, b);
    if (!mounted) return;
    _remember();
    final shortest = min(a.length / a.speed, b.length / b.speed);
    await showTransitions(
      context,
      clip: a,
      maxSpan: (shortest / 2).clamp(300, 2000).toInt(),
      frames: frames,
      onChange: (c) {
        setState(() => clips[i] = c);
        _save();
      },
      onAll: (c) {
        setState(() => clips = [
              for (final k in clips)
                Clip.fromJson({
                  ...k.toJson(),
                  't': c.transition,
                  'n': c.span,
                  'd': c.way,
                  'c': c.ease,
                })
            ]);
        _save();
      },
    );
    if (mounted && clips[i].transition != null) await _preview(i);
  }

  Widget _lane(IconData icon, String label, Color color, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: Container(
          height: 24,
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          color: color.withAlpha(70),
          child: Row(children: [
            Icon(icon, size: 14),
            const SizedBox(width: 6),
            Expanded(
                child: Text(label,
                    maxLines: 1, style: const TextStyle(fontSize: 11))),
          ]),
        ),
      );

  Widget _open(IconData icon, String label, VoidCallback onTap) =>
      TextButton.icon(
          onPressed: onTap,
          icon: Icon(icon, color: cyan, size: 18),
          label: Text(label, style: const TextStyle(fontSize: 11)));

  Future<void> _addImage() async {
    await player.pause();
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null) return;
    final dir = (await getApplicationDocumentsDirectory()).path;
    final path = (await File(x.path)
            .copy('$dir/layer_${DateTime.now().millisecondsSinceEpoch}'))
        .path;
    await TextItem.load(path);
    if (!mounted) return;
    final total = _before(clips.length);
    _remember();
    setState(() {
      cropping = false;
      Store.texts = [
        ...Store.texts,
        TextItem.create('صورة', _time(), total, 0.35).set({'i': path})
      ];
      text = Store.texts.length - 1;
    });
    _save();
  }

  void _moveLayer(int step) {
    final to = text + step;
    if (to < 0 || to >= Store.texts.length) return;
    _remember();
    setState(() {
      final next = [...Store.texts];
      next.insert(to, next.removeAt(text));
      Store.texts = next;
      text = to;
    });
    _save();
  }

  void _copyLayer() {
    _remember();
    setState(() {
      final copy = Store.texts[text];
      Store.texts = [
        ...Store.texts,
        copy.set({'y': (copy.y + 0.1).clamp(0.0, 1.0)})
      ];
      text = Store.texts.length - 1;
    });
    _save();
  }

  void _addEffect(String key) {
    final total = _before(clips.length), a = _time();
    Store.effects
        .add({'k': key, 'a': a, 'z': (a + 3000).clamp(0, total).toInt()});
    _saveAll();
    player.play();
  }

  Widget _nav(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(children: [
            Icon(icon, size: 20, color: cyan),
            Text(label, style: const TextStyle(fontSize: 9)),
          ]),
        ),
      );

  Future<void> _addShape() async {
    await player.pause();
    if (!mounted) return;
    final picked = await askShape(context);
    if (picked == null || !mounted) return;
    final total = _before(clips.length);
    _remember();
    setState(() {
      cropping = false;
      Store.texts = [
        ...Store.texts,
        TextItem.create(shapeNames[picked.$1]!, _time(), total, 0.15)
            .set({'p': picked.$1, 'c': picked.$2})
      ];
      text = Store.texts.length - 1;
    });
    _save();
  }

  Future<void> _applyTemplate() async {
    await player.pause();
    if (!mounted) return;
    Uint8List? picture;
    try {
      picture = (await ProVideoEditor.instance.getThumbnails(ThumbnailConfigs(
        video: EditorVideo.file(File(widget.video)),
        outputFormat: ThumbnailFormat.jpeg,
        timestamps: [Duration(milliseconds: position)],
        outputSize: const Size(320, 240),
        boxFit: ThumbnailBoxFit.cover,
      )))
          .first;
    } catch (_) {
      // The cards fall back to a plain colour.
    }
    if (!mounted) return;
    final t = await askTemplate(context, picture);
    if (t == null || !mounted) return;
    _remember();
    final total = _before(clips.length);
    setState(() {
      clips = styled(clips, t);
      text = -1;
      Store.texts = [...Store.texts, ...layersOf(t, total)];
      final effect = t.effect;
      if (effect != null) {
        Store.effects.add({'k': effect, 'a': 0, 'z': total});
      }
    });
    _save();
  }

  void _key(bool add) {
    _remember();
    final item = Store.texts[text];
    setState(() => Store.texts = [...Store.texts]
      ..[text] = add ? item.at(_time()).keyed(_time()) : item.set({'k': []}));
    _save();
  }

  void _setText(TextItem item) {
    if (item.keys.isNotEmpty) item = item.keyed(_time());
    setState(() => Store.texts = [...Store.texts]..[text] = item);
    _save();
  }

  /// While a layer is selected, fingers move, resize and rotate it.
  Widget _textGestures(Widget child) => LayoutBuilder(
        builder: (_, box) => GestureDetector(
          onScaleStart: (_) {
            _remember();
            final now = Store.texts[text].at(_time());
            textSize = now.size;
            textAngle = now.angle;
          },
          onScaleUpdate: (d) {
            final t = Store.texts[text].at(_time());
            _setText(t.set({
              'x': (t.x + d.focalPointDelta.dx / box.maxWidth).clamp(0.0, 1.0),
              'y': (t.y + d.focalPointDelta.dy / box.maxHeight).clamp(0.0, 1.0),
              if (d.pointerCount > 1)
                's': (textSize * d.scale)
                    .clamp(0.03, t.image == null ? 0.4 : 1.0),
              if (d.pointerCount > 1) 'r': textAngle + d.rotation,
            }));
          },
          child: child,
        ),
      );

  Widget _textPanel() => TextPanel(
        item: Store.texts[text].at(_time()),
        time: _time(),
        onStart: _remember,
        onChange: _setText,
        onDone: () => setState(() => text = -1),
        onLayer: _moveLayer,
        onCopy: _copyLayer,
        onKey: _key,
        onEdit: () async {
          final value = await askText(context, Store.texts[text].text);
          if (value == null || !mounted) return;
          _remember();
          _setText(Store.texts[text].set({'t': value}));
        },
        onDelete: () {
          _remember();
          setState(() {
            Store.texts = [...Store.texts]..removeAt(text);
            text = -1;
          });
          _save();
        },
      );

  void _duplicate() {
    _edit([...clips]..insert(selected + 1, current));
    _select(selected + 1);
  }

  void _move(int step) {
    final next = [...clips];
    final clip = next.removeAt(selected);
    next.insert(selected + step, clip);
    _edit(next);
    _select(selected + step);
  }

  Widget _topBar() => Row(children: [
        const Icon(Icons.play_arrow_rounded, color: violet, size: 34),
        const Text.rich(TextSpan(
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            children: [
              TextSpan(text: 'VEXA '),
              TextSpan(text: 'Studio', style: TextStyle(color: violet)),
              TextSpan(text: '  0.21.0', style: TextStyle(fontSize: 10)),
            ])),
        const Spacer(),
        _button(Icons.undo, 'تراجع',
            undo.isEmpty ? null : () => _history(undo, redo)),
        _button(Icons.redo, 'إعادة',
            redo.isEmpty ? null : () => _history(redo, undo)),
        const Spacer(),
        _later(Icons.zoom_in, '100%', label: false),
        _later(Icons.workspace_premium, 'Pro', label: false),
        _later(Icons.settings, 'الإعدادات', label: false),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: violet),
          icon: const Icon(Icons.send, size: 18),
          label: const Text('تصدير'),
          onPressed: () async {
            await player.pause();
            if (mounted) {
              await exportVideo(
                  context, widget.video, clips, source);
            }
          },
        ),
        const SizedBox(width: 6),
      ]);

  void _setRatio(double r) {
    _remember();
    setState(() {
      Store.ratio = r;
      Store.crop = null;
    });
    _save();
  }

  Widget _ratioTile(String label, double value) => InkWell(
        onTap: () => _setRatio(value),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: Store.ratio == value ? violet : const Color(0xFF23264A),
          ),
          child: Text(label,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 12)),
        ),
      );

  Widget _ratioStrip() => SizedBox(
        height: 34,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(colors: [
            Colors.transparent,
            Colors.white,
            Colors.white,
            Colors.transparent,
          ], stops: [0, 0.15, 0.85, 1]).createShader(r),
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              TextButton(onPressed: _allRatios, child: const Text('الكل')),
              TextButton(
                onPressed: () {
                  setState(() {
                    Store.fit = !Store.fit;
                    Store.crop = null;
                  });
                  _save();
                },
                child: Text(Store.fit ? 'الفيديو كامل' : 'ملء وقص'),
              ),
              for (final e in ratios.entries)
                Padding(
                  padding: const EdgeInsets.all(2),
                  child:
                      SizedBox(width: 52, child: _ratioTile(e.key, e.value)),
                ),
              TextButton(
                onPressed: () async {
                  final value = await askCustomRatio(context);
                  if (value != null && mounted) _setRatio(value);
                },
                child: const Text('مخصص…'),
              ),
            ],
          ),
        ),
      );

  Widget _transport(VideoPlayerValue v) {
    String clock(int ms) =>
        '${(ms ~/ 60000).toString().padLeft(2, '0')}:'
        '${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}';
    final total = clips.fold<int>(0, (sum, c) => sum + c.length);
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      _button(Icons.skip_previous, 'إطار للخلف', () => _seek(position - 33)),
      _button(v.isPlaying ? Icons.pause_circle : Icons.play_circle, 'تشغيل', () {
        if (v.isPlaying) {
          player.pause();
        } else {
          if (position >= current.end - 40) _select(0);
          player.play();
        }
      }),
      _button(Icons.skip_next, 'إطار للأمام', () => _seek(position + 33)),
      _later(Icons.fullscreen, 'ملء الشاشة', label: false),
      Text('${clock(_time())}\n${clock(total)}',
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: const TextStyle(color: cyan, fontSize: 11)),
    ]);
  }

  Future<void> _allRatios() => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          scrollable: true,
          title: const Text('كل المقاسات'),
          content: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in ratios.entries)
              ChoiceChip(
                label: Text(e.key, textDirection: TextDirection.ltr),
                selected: Store.ratio == e.value,
                onSelected: (_) {
                  _setRatio(e.value);
                  Navigator.pop(c);
                },
              ),
            ActionChip(
              label: const Text('مخصص…'),
              onPressed: () async {
                Navigator.pop(c);
                final value = await askCustomRatio(context);
                if (value != null && mounted) _setRatio(value);
              },
            ),
          ]),
        ),
      );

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
    return Scaffold(
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ValueListenableBuilder(
            valueListenable: player,
            builder: (_, v, __) => Column(children: [
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _card(Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        IconButton.filled(
                            style: IconButton.styleFrom(
                                backgroundColor: violet),
                            tooltip: 'المشاريع',
                            icon: const Icon(Icons.home),
                            onPressed: () => Navigator.pop(context)),
                        const Text('المشاريع', style: TextStyle(fontSize: 10)),
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(children: [
                              _nav(Icons.movie_filter, 'قوالب جاهزة', _applyTemplate),
                              _nav(Icons.star, 'مكتبة العناصر', _addShape),
                              _later(Icons.view_in_ar, 'أدوات AI'),
                              _later(Icons.cloud_upload, 'السحابة'),
                            ]),
                          ),
                        ),
                      ])),
                  Expanded(
                    child: Column(children: [
                      _topBar(),
                      Expanded(
                        child: Row(children: [
                          _card(SingleChildScrollView(
                            child: Column(children: [
                              _later(Icons.open_with, 'تحريك', label: false),
                              _button(Icons.rotate_right, 'تدوير وقلب', _openRotate),
                              _button(
                                  cropping ? Icons.check_circle : Icons.crop,
                                  'قص الإطار',
                                  () => setState(() => cropping = !cropping)),
                              _button(Icons.fit_screen, 'إعادة الإطار',
                                  () => _setRatio(0)),
                              _button(Icons.content_cut, 'تقسيم',
                                  () => _edit(splitClip(clips, selected, position))),
                              _button(Icons.delete_outline, 'حذف',
                                  clips.length < 2 ? null : _delete),
                            ]),
                          )),
                          Expanded(
                            child: CropPreview(
                              source: source,
                              cropping: cropping,
                              video: _frame(),
                              result: Stack(fit: StackFit.expand, children: [
                                text < 0 ? _video() : _textGestures(_video()),
                                if (passing != null)
                                  IgnorePointer(child: passing),
                              ]),
                              onChanged: (r) {
                                if (boxed && !cropping) return;
                                setState(() {
                                  Store.crop = r;
                                  Store.ratio = 0;
                                });
                              },
                              onStart: _remember,
                              onEnd: _save,
                            ),
                          ),
                          SingleChildScrollView(child: _transport(v)),
                        ]),
                      ),
                    ]),
                  ),
                  SizedBox(
                    width: 224,
                    child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: _card(Directionality(
                      textDirection: TextDirection.rtl,
                      child: text >= 0 ? _textPanel() : ListView(padding: const EdgeInsets.all(6), children: [
                        const Text('خصائص العنصر المحدد',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        Wrap(alignment: WrapAlignment.spaceAround, children: [
                          _tool(1, Icons.speed, 'السرعة'),
                          _tool(2, Icons.opacity, 'الشفافية'),
                          _tool(3, Icons.layers, 'المقطع'),
                          _open(Icons.volume_up, 'الصوت', _openAudio),
                          _open(Icons.tune, 'ضبط الألوان', _openColors),
                          _later(Icons.directions_run, 'الحركة'),
                          TextButton.icon(
                              onPressed: _openFilters,
                              icon: const Icon(Icons.filter_vintage, color: cyan),
                              label: const Text('الفلاتر')),
                          _open(Icons.auto_awesome, 'التأثيرات', _openEffects),
                          _open(Icons.swap_horiz, 'الانتقالات', () => _openTransitions()),
                        ]),
                        const SizedBox(height: 6),
                        MiniScreen(child: _video()),
                        _ratioStrip(),
                        _panel(),
                        _later(Icons.timeline, 'مسار الحركة'),
                        _later(Icons.tune, 'الانحراف'),
                        _later(Icons.diamond_outlined, 'إضافة مفتاح حركة'),
                      ]),
                    )),
                    ),
                  ),
                ]),
              ),
              SizedBox(
                height: tall ? 158 : 92,
                child: Row(children: [
                  SizedBox(
                    width: 56,
                    child: InkWell(
                      onTap: () => setState(() => tall = !tall),
                      child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.movie, color: violet),
                            Icon(tall
                                ? Icons.keyboard_arrow_down
                                : Icons.keyboard_arrow_up),
                            Text(tall ? 'تصغير' : 'توسيع',
                                style: const TextStyle(fontSize: 11)),
                          ]),
                    ),
                  ),
                  Expanded(
                    child: Column(children: [
                    Timeline(
                      video: widget.video,
                      duration: v.duration.inMilliseconds,
                      clips: clips,
                      selected: selected,
                      time: _time(),
                      onSeek: _seekTimeline,
                      onSelect: _select,
                      onTrimStart: () {
                        player.pause();
                        _remember();
                      },
                      onTrim: _trim,
                      onTrimEnd: _save,
                      onTransition: _openTransitions,
                    ),
                    Expanded(
                      child: ListView(padding: EdgeInsets.zero, children: [
                        LayerTrack(
                          items: Store.texts,
                          pictures: false,
                          total: _before(clips.length),
                          selected: text,
                          onSelect: (i) {
                            player.pause();
                            setState(() => text = i);
                            _seekTimeline(Store.texts[i].start);
                          },
                          buttons: {'+ نص': _addText, '+ ملصق': () => _addText(sticker: true), '+ عنصر': _addShape},
                        ),
                        LayerTrack(
                          items: Store.texts,
                          pictures: true,
                          total: _before(clips.length),
                          selected: text,
                          onSelect: (i) {
                            player.pause();
                            setState(() => text = i);
                            _seekTimeline(Store.texts[i].start);
                          },
                          buttons: {'+ صورة': _addImage},
                        ),
                        _lane(
                            Icons.music_note,
                            Store.music == null
                                ? '+ إضافة موسيقى'
                                : '${Store.music!['name']}',
                            Colors.blue,
                            _openAudio),
                        _lane(
                            Icons.auto_awesome,
                            Store.effects.isEmpty
                                ? '+ إضافة مؤثر'
                                : Store.effects
                                    .map((e) => effectNames[e['k']])
                                    .join('، '),
                            Colors.green,
                            _openEffects),
                                              ]),
                    ),
                    ]),
                  ),
                  SizedBox(
                    width: 224,
                    child: _card(GridView.count(
                      crossAxisCount: 3,
                      childAspectRatio: 1.7,
                      padding: const EdgeInsets.all(2),
                      children: [
                        _nav(Icons.auto_awesome, 'كل المؤثرات', _openEffects),
                        _nav(Icons.grid_on, 'بكسلة', () => _addEffect('pixelate')),
                        _nav(Icons.flare, 'توهج', () => _addEffect('glow')),
                        _nav(Icons.hive, 'مشكال', () => _addEffect('kaleidoscope')),
                        _nav(Icons.center_focus_strong, 'نبض زوم', () => _addEffect('zoomPulse')),
                        _nav(Icons.swap_horiz, 'انتقال', () => _openTransitions()),
                      ],
                    )),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
