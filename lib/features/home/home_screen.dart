import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pro_video_editor/pro_video_editor.dart' hide ColorFilter;
import '../../core/store.dart';
import '../editor/editor_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  List<Project> projects = [];
  final pictures = <String, Future<ImageProvider?>>{};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final list = await Store.list();
    if (mounted) setState(() => projects = list);
  }

  Future<ImageProvider?> _picture(String video) async {
    try {
      final frames = await ProVideoEditor.instance.getThumbnails(
          ThumbnailConfigs(
              video: EditorVideo.file(File(video)),
              outputFormat: ThumbnailFormat.jpeg,
              timestamps: const [Duration.zero],
              outputSize: const Size(320, 200),
              boxFit: ThumbnailBoxFit.cover));
      return MemoryImage(frames.first);
    } catch (_) {
      return null;
    }
  }

  Future<void> _open(String id) async {
    final p = await Store.load(id);
    if (!mounted || p == null) return;
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => EditorScreen(p.$1, p.$2)));
    _refresh();
  }

  Future<void> _new() async {
    final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (x == null) return;
    final path = await Store.importVideo(x.path);
    if (!mounted) return;
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => EditorScreen(path, const [])));
    _refresh();
  }

  Widget _card(Project p) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(p.id),
          child: Column(children: [
            Expanded(
              child: FutureBuilder<ImageProvider?>(
                future: pictures[p.video] ??= _picture(p.video),
                builder: (_, snap) => snap.data == null
                    ? const Center(child: Icon(Icons.movie, size: 40))
                    : Image(
                        image: snap.data!,
                        fit: BoxFit.cover,
                        width: double.infinity),
              ),
            ),
            Row(children: [
              const SizedBox(width: 8),
              Expanded(
                  child: Text(
                      '${p.date.year}/${p.date.month}/${p.date.day}  '
                      '${p.date.hour}:${p.date.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontSize: 11))),
              PopupMenuButton<bool>(
                onSelected: (delete) async {
                  delete ? await Store.delete(p) : await Store.duplicate(p.id);
                  _refresh();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: false, child: Text('نسخ المشروع')),
                  PopupMenuItem(value: true, child: Text('حذف')),
                ],
              ),
            ]),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('VEXA Studio — مشاريعي')),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: _new,
            icon: const Icon(Icons.add),
            label: const Text('مشروع جديد')),
        body: projects.isEmpty
            ? const Center(child: Text('لا توجد مشاريع بعد'))
            : GridView.extent(
                maxCrossAxisExtent: 220,
                padding: const EdgeInsets.all(8),
                children: [for (final p in projects) _card(p)],
              ),
      );
}
