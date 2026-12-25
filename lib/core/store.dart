import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/project.dart';

class Store {
  static double ratio = 0; // 0 keeps the source ratio
  static Future<Directory> _dir() => getApplicationDocumentsDirectory();
  static Future<File> _file() async => File('${(await _dir()).path}/project.json');

  static Future<String> importVideo(String source) async {
    ratio = 0;
    final name = 'video_${DateTime.now().millisecondsSinceEpoch}.mp4';
    return (await File(source).copy('${(await _dir()).path}/$name')).path;
  }

  static Future<void> save(String video, List<Clip> clips) async =>
      (await _file()).writeAsString(jsonEncode(
          {'video': video, 'ratio': ratio, 'clips': clips.map((c) => c.toJson()).toList()}));

  static Future<(String, List<Clip>)?> load() async {
    try {
      final j = jsonDecode(await (await _file()).readAsString());
      if (!await File(j['video']).exists()) return null;
      ratio = (j['ratio'] as num? ?? 0).toDouble();
      return (
        j['video'] as String,
        (j['clips'] as List).map((c) => Clip.fromJson(c)).toList()
      );
    } catch (_) {
      return null; // no readable saved project
    }
  }
}
