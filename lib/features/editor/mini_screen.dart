import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

const _frames = [0xFF8B3DFF, 0xFF38D9FF, 0xFFFF4D8D, 0xFFFFC83D];
const _backs = [
  [0xFF000000, 0xFF000000],
  [0xFF8B3DFF, 0xFF3D6BFF],
  [0xFFFF4D8D, 0xFFFFC83D],
  [0xFF0F9B8E, 0xFF38D9FF],
];

/// Fixed-size mini preview with a customisable frame and backdrop.
class MiniScreen extends StatefulWidget {
  const MiniScreen({super.key, required this.child});
  final Widget child;
  @override
  State<MiniScreen> createState() => _MiniState();
}

class _MiniState extends State<MiniScreen> {
  int frame = _frames[0], back = 0, menu = 0; // menu: closed, choose, frame, back
  String? image;

  Future<File> _file() async => File(
      '${(await getApplicationDocumentsDirectory()).path}/mini_style.json');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final j = jsonDecode(await (await _file()).readAsString());
      if (mounted) {
        setState(() {
          frame = j['frame'];
          back = j['back'];
          image = j['image'];
        });
      }
    } catch (_) {
      // First run: keep the default style.
    }
  }

  Future<void> _save() async => (await _file()).writeAsString(
      jsonEncode({'frame': frame, 'back': back, 'image': image}));

  void _change(VoidCallback change) {
    setState(change);
    _save();
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null) return;
    final dir = (await getApplicationDocumentsDirectory()).path;
    final copy = await File(x.path)
        .copy('$dir/mini_bg_${DateTime.now().millisecondsSinceEpoch}');
    if (mounted) _change(() => image = copy.path);
  }

  Future<void> _pickColor() async {
    var hsv = HSVColor.fromColor(Color(frame));
    final result = await showDialog<Color>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        void at(Offset p) => set(() => hsv = hsv
            .withSaturation((p.dx / 200).clamp(0.0, 1.0))
            .withValue(1 - (p.dy / 120).clamp(0.0, 1.0)));
        final pure = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
        return AlertDialog(
          scrollable: true,
          content: Column(children: [
            GestureDetector(
              onPanDown: (d) => at(d.localPosition),
              onPanUpdate: (d) => at(d.localPosition),
              child: Container(
                width: 200,
                height: 120,
                decoration: BoxDecoration(
                    gradient:
                        LinearGradient(colors: [Colors.white, pure])),
                foregroundDecoration: const BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black])),
              ),
            ),
            Slider(
                max: 360,
                value: hsv.hue,
                activeColor: pure,
                onChanged: (v) => set(() => hsv = hsv.withHue(v))),
          ]),
          actions: [
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: hsv.toColor()),
                onPressed: () => Navigator.pop(c, hsv.toColor()),
                child: const Text('اختيار')),
          ],
        );
      }),
    );
    if (result != null && mounted) _change(() => frame = result.toARGB32());
  }

  Widget _dot(List<int> colors, bool on, VoidCallback tap, [IconData? icon]) =>
      GestureDetector(
        onTap: tap,
        child: Container(
          width: 30,
          height: 30,
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: [for (final c in colors) Color(c)]),
            border: Border.all(
                color: on ? Colors.white : Colors.white24, width: 2),
          ),
          child: icon == null ? null : Icon(icon, size: 16),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          width: 196,
          height: 116,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Color(frame), width: 3),
            gradient: LinearGradient(
                colors: [for (final c in _backs[back]) Color(c)]),
            image: image == null
                ? null
                : DecorationImage(
                    image: FileImage(File(image!)), fit: BoxFit.cover),
          ),
          child: ClipRRect(
              borderRadius: BorderRadius.circular(8), child: widget.child),
        ),
        InkWell(
          onTap: () => setState(() => menu = menu == 0 ? 1 : 0),
          child: Icon(menu == 0 ? Icons.expand_more : Icons.expand_less),
        ),
        if (menu > 0)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final e in {2: 'البرواز', 3: 'الخلفية'}.entries)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(
                    label: Text(e.value),
                    selected: menu == e.key,
                    onSelected: (_) => setState(() => menu = e.key)),
              ),
          ]),
        if (menu == 2)
          Wrap(children: [
            for (final c in _frames)
              _dot([c, c], frame == c, () => _change(() => frame = c)),
            _dot(const [0xFF444466, 0xFF444466], !_frames.contains(frame),
                _pickColor, Icons.colorize),
          ]),
        if (menu == 3)
          Wrap(children: [
            for (var i = 0; i < _backs.length; i++)
              _dot(_backs[i], image == null && back == i, () {
                _change(() {
                  back = i;
                  image = null;
                });
              }),
            _dot(const [0xFF444466, 0xFF444466], image != null, _pickImage,
                Icons.add_photo_alternate),
          ]),
      ]);
}
