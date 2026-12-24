import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/store.dart';
import '../../models/project.dart';
import '../editor/editor_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, String video, List<Clip> clips) =>
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => EditorScreen(video, clips)));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.play_circle_fill, size: 72, color: Color(0xFFB36BFF)),
            const Text('VEXA Studio',
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('مشروع جديد من فيديو'),
              onPressed: () async {
                final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
                if (x == null) return;
                final path = await Store.importVideo(x.path);
                if (context.mounted) _open(context, path, []);
              },
            ),
            TextButton(
              child: const Text('استكمال آخر مشروع'),
              onPressed: () async {
                final p = await Store.load();
                if (!context.mounted) return;
                if (p == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('لا يوجد مشروع محفوظ')));
                } else {
                  _open(context, p.$1, p.$2);
                }
              },
            ),
          ]),
        ),
      );
}
