import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;
import 'package:path_provider/path_provider.dart';
import '../models/project.dart';
import '../models/text_item.dart';

typedef Project = ({String id, String video, DateTime date});

class Store {
  static String id = '';
  static int turns = 0;
  static bool flipX = false, flipY = false;

  static Future<Directory> _projects() async =>
      Directory('${(await _dir()).path}/projects').create(recursive: true);
  static Future<File> _file([String? of]) async =>
      File('${(await _projects()).path}/${of ?? id}.json');

  static Future<List<Project>> list() async {
    final result = <Project>[];
    await for (final f in (await _projects()).list()) {
      try {
        final j = jsonDecode(await File(f.path).readAsString());
        result.add((
          id: f.uri.pathSegments.last.replaceAll('.json', ''),
          video: j['video'] as String,
          date: (await f.stat()).modified,
        ));
      } catch (_) {
        // Skip a damaged project file.
      }
    }
    return result..sort((a, b) => b.date.compareTo(a.date));
  }

  static Future<void> duplicate(String of) async => (await _file(of))
      .copy((await _file('${DateTime.now().millisecondsSinceEpoch}')).path);

  static Future<void> delete(Project p) async {
    await (await _file(p.id)).delete();
    if (!(await list()).any((o) => o.video == p.video)) {
      final video = File(p.video);
      if (await video.exists()) await video.delete();
    }
  }

  static List<TextItem> texts = [];
  static Map<String, dynamic>? music; // path, name, volume
  static List<Map<String, dynamic>> effects = []; // k, a, z
  static bool fit = true; // whole picture inside the ratio, black bars
  static double ratio = 0; // 0 keeps the source ratio
  static Rect? crop; // free framing, as fractions of the source
  static Future<Directory> _dir() => getApplicationDocumentsDirectory();
  static Future<String> importVideo(String source) async {
    ratio = 0;
    crop = null;
    texts = [];
    music = null;
    effects = [];
    id = '${DateTime.now().millisecondsSinceEpoch}';
    turns = 0;
    flipX = flipY = false;
    final name = 'video_${DateTime.now().millisecondsSinceEpoch}.mp4';
    return (await File(source).copy('${(await _dir()).path}/$name')).path;
  }

  static Future<void> save(String video, List<Clip> clips) async =>
      (await _file()).writeAsString(jsonEncode(
          {'video': video, 'ratio': ratio,
        'fit': fit,
        'turns': turns,
        'flipX': flipX,
        'flipY': flipY,
        'music': music,
        'effects': effects,
        'texts': texts.map((t) => t.data).toList(),
        'crop': crop == null
            ? null
            : [crop!.left, crop!.top, crop!.width, crop!.height], 'clips': clips.map((c) => c.toJson()).toList()}));

  static Future<(String, List<Clip>)?> load(String of) async {
    id = of;
    try {
      final j = jsonDecode(await (await _file()).readAsString());
      if (!await File(j['video']).exists()) return null;
      ratio = (j['ratio'] as num? ?? 0).toDouble();
      final r = (j['crop'] as List?)?.map((v) => (v as num).toDouble()).toList();
      crop = r == null ? null : Rect.fromLTWH(r[0], r[1], r[2], r[3]);
      texts = (j['texts'] as List? ?? [])
          .map((t) => TextItem(t as Map<String, dynamic>))
          .toList();
      fit = j['fit'] as bool? ?? true;
      music = j['music'] as Map<String, dynamic>?;
      effects = [
        for (final e in j['effects'] as List? ?? []) e as Map<String, dynamic>
      ];
      turns = j['turns'] as int? ?? 0;
      flipX = j['flipX'] == true;
      flipY = j['flipY'] == true;
      return (
        j['video'] as String,
        (j['clips'] as List).map((c) => Clip.fromJson(c)).toList()
      );
    } catch (_) {
      return null; // no readable saved project
    }
  }
}
