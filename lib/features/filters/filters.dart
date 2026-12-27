import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'catalog.dart';

const _base =
    'https://raw.githubusercontent.com/jw1299533145-cpu/VEXA-Studio-/main/packs';
const _packs = {'wedding': 'أعراس', 'travel': 'سفر', 'social': 'ترند'};
const _identity = <double>[
  1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0 //
];

/// brightness, contrast, saturation, warmth, tint, fade -> 4x5 colour matrix.
List<double> matrixOf(List<num> p) {
  final s = p[2].toDouble(), c = p[1] * (1 - p[5] / 255);
  final offset = 128 * (1 - p[1]) + p[0] + p[5];
  const luma = [0.2126, 0.7152, 0.0722];
  final shift = [offset + p[3], offset + p[4], offset - p[3]];
  return [
    for (var r = 0; r < 3; r++) ...[
      for (var k = 0; k < 3; k++) c * (luma[k] * (1 - s) + (r == k ? s : 0)),
      0,
      shift[r].toDouble(),
    ],
    0, 0, 0, 1, 0, //
  ];
}

List<double> blend(List<double> m, double strength) => [
      for (var i = 0; i < 20; i++)
        _identity[i] + (m[i] - _identity[i]) * strength
    ];

typedef Pick = void Function(String? name, List<double>? matrix);

Future<void> showFilters(
  BuildContext context, {
  required String? selected,
  required double strength,
  required Pick onPick,
  required ValueChanged<double> onStrength,
  required VoidCallback onAll,
  required VoidCallback onCancel,
  Uint8List? picture,
}) async {
  final dir = Directory(
      '${(await getApplicationDocumentsDirectory()).path}/packs');
  await dir.create(recursive: true);
  final groups = <String, Map<String, List<num>>>{...builtIn};
  void read(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    groups[j['name']] = (j['filters'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as List).cast<num>()));
  }

  for (final id in _packs.keys) {
    final f = File('${dir.path}/$id.json');
    if (await f.exists()) read(await f.readAsString());
  }
  if (!context.mounted) return;
  var group = groups.keys.first;
  String? busy;

  await showModalBottomSheet<void>(
    context: context,
    barrierColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => StatefulBuilder(builder: (c, set) {
      Future<void> download(String id) async {
        set(() => busy = id);
        String? error;
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 15);
        try {
          final request = await client.getUrl(Uri.parse('$_base/$id.json'));
          final response = await request.close();
          if (response.statusCode != 200) {
            throw HttpException('${response.statusCode}');
          }
          final text = await response.transform(utf8.decoder).join();
          read(text);
          await File('${dir.path}/$id.json').writeAsString(text);
          group = _packs[id]!;
        } catch (_) {
          error = 'تعذر التنزيل، تحقق من الإنترنت';
        } finally {
          client.close();
        }
        if (!c.mounted) return;
        set(() => busy = null);
        if (error != null) {
          showDialog<void>(
              context: c,
              builder: (_) => AlertDialog(content: Text(error!)));
        }
      }

      Widget tile(String name, List<double>? m) => GestureDetector(
            onTap: () {
              set(() => selected = m == null ? null : name);
              onPick(m == null ? null : name, m);
            },
            child: Container(
              width: 76,
              margin: const EdgeInsets.all(3),
              child: Column(children: [
                Container(
                  height: 46,
                  decoration: BoxDecoration(
                      border: Border.all(
                          color: selected == (m == null ? null : name)
                              ? Colors.white
                              : Colors.transparent,
                          width: 2)),
                  child: ColorFiltered(
                    colorFilter: ColorFilter.matrix(m ?? _identity),
                    child: picture == null
                        ? const ColoredBox(
                            color: Color(0xFF8899AA), child: SizedBox.expand())
                        : Image.memory(picture,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            gaplessPlayback: true),
                  ),
                ),
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10)),
              ]),
            ),
          );

      return SizedBox(
        height: 180,
        child: Column(children: [
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final g in groups.keys)
                Padding(
                  padding: const EdgeInsets.all(3),
                  child: ChoiceChip(
                      label: Text(g),
                      selected: g == group,
                      onSelected: (_) => set(() => group = g)),
                ),
              for (final e in _packs.entries)
                if (!groups.containsKey(e.value))
                  TextButton.icon(
                      onPressed: busy == null ? () => download(e.key) : null,
                      icon: Icon(busy == e.key
                          ? Icons.hourglass_top
                          : Icons.cloud_download),
                      label: Text(e.value)),
            ]),
          ),
          SizedBox(
            height: 72,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              tile('بدون', null),
              for (final e in groups[group]!.entries)
                tile(e.key, matrixOf(e.value)),
            ]),
          ),
          Row(children: [
            IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'رجوع',
                onPressed: () => Navigator.pop(c)),
            IconButton(
                icon: const Icon(Icons.undo),
                tooltip: 'إلغاء التغيير',
                onPressed: () {
                  onCancel();
                  Navigator.pop(c);
                }),
            const Text('القوة'),
            Expanded(
              child: Slider(
                  value: strength,
                  onChanged: (v) {
                    set(() => strength = v);
                    onStrength(v);
                  }),
            ),
            TextButton(onPressed: onAll, child: const Text('تطبيق على الكل')),
          ]),
        ]),
      );
    }),
  );
}
