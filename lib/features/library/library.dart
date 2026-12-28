import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../models/project.dart';
import '../../models/text_item.dart';
import '../filters/filters.dart';

const shapeNames = {
  'heart': 'قلب', 'star': 'نجمة', 'circle': 'دائرة', 'box': 'مربع', //
  'arrow': 'سهم', 'line': 'شريط', 'frame': 'إطار', 'double': 'إطار مزدوج',
  'corners': 'زوايا', 'bars': 'سينما', 'sparkle': 'بريق', 'ring': 'حلقة', 'triangle': 'مثلث', 'diamond': 'معين',
  'pentagon': 'خماسي', 'hexagon': 'سداسي', 'burst': 'انفجار', 'moon': 'هلال',
  'drop': 'قطرة', 'bolt': 'برق', 'cross': 'خطأ', 'check': 'صح',
  'bubble': 'حوار', 'cloud': 'سحابة', 'confetti': 'قصاصات',
  'neon': 'إطار نيون', 'film': 'شريط فيلم', 'polaroid': 'بولارويد',
  'rounded': 'إطار دائري',
};
const _colors = [0xFFFFFFFF, 0xFFFFD60A, 0xFFFF4D8D, 0xFF8B3DFF, 0xFF38D9FF];

Future<(String, int)?> askShape(BuildContext context) {
  var color = _colors.first;
  return showDialog<(String, int)>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        scrollable: true,
        title: const Text('مكتبة العناصر'),
        content: Column(children: [
          Wrap(children: [
            for (final v in _colors)
              IconButton(
                  onPressed: () => set(() => color = v),
                  icon: Icon(v == color ? Icons.check_circle : Icons.circle,
                      color: Color(v))),
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in shapeNames.entries)
              InkWell(
                onTap: () => Navigator.pop(c, (e.key, color)),
                child: Column(children: [
                  Container(
                    width: 74,
                    height: 56,
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: const LinearGradient(
                            colors: [Color(0xFF23264A), Color(0xFF14152B)])),
                    child: ClipRect(
                      child: CustomPaint(
                          painter: _Layers([
                        TextItem.create('', 0, 1, 0.55)
                            .set({'p': e.key, 'c': color})
                      ])),
                    ),
                  ),
                  Text(e.value, style: const TextStyle(fontSize: 10)),
                ]),
              ),
          ]),
        ]),
      ),
    ),
  );
}

typedef Template = ({
  String title,
  String sub,
  List<num> look,
  String transition,
  String shape,
  int color,
  String? effect,
});

const templates = <String, Template>{
  'زفاف ذهبي': (title: 'ليلة العمر', sub: 'العريس و العروس', look: [8, 1.05, 1.05, 18, 0, 6], transition: 'lightLeak', shape: 'double', color: 0xFFFFD60A, effect: 'glow'),
  'خطوبة': (title: 'تمت الخطوبة', sub: 'فرحتنا بكم تكمل', look: [8, 1, 1.15, 6, -14, 8], transition: 'dissolve', shape: 'corners', color: 0xFFFF4D8D, effect: null),
  'عيد ميلاد': (title: 'عيد ميلاد سعيد', sub: 'عقبال مية سنة', look: [8, 1.1, 1.35, 12, -8, 0], transition: 'zoomIn', shape: 'frame', color: 0xFFFF4D8D, effect: 'zoomPulse'),
  'تخرج': (title: 'مبروك التخرج', sub: 'إلى قمة جديدة', look: [6, 1.12, 1.1, 8, 0, 4], transition: 'cube', shape: 'double', color: 0xFF38D9FF, effect: null),
  'دعوة': (title: 'يسرنا دعوتكم', sub: 'التاريخ و المكان', look: [6, 1.02, 0.95, 14, 0, 10], transition: 'iris', shape: 'corners', color: 0xFFFFFFFF, effect: null),
  'تهنئة عيد': (title: 'عيد مبارك', sub: 'كل عام وأنتم بخير', look: [-6, 1.14, 1.15, 26, 6, 0], transition: 'fadeToWhite', shape: 'frame', color: 0xFFFFD60A, effect: 'glow'),
  'عائلي': (title: 'لمة العائلة', sub: 'أجمل الذكريات', look: [4, 1.04, 1.1, 20, 0, 6], transition: 'slide', shape: 'corners', color: 0xFFFFFFFF, effect: null),
  'سينمائي': (title: 'الفصل الأول', sub: 'قصة تبدأ', look: [-4, 1.18, 1.05, 8, -4, 0], transition: 'fadeToBlack', shape: 'bars', color: 0xFF000000, effect: 'filmGrain'),
  'زفاف فضي': (title: 'معاً للأبد', sub: 'بداية الحكاية', look: [14, 1, 0.8, -6, 0, 10], transition: 'dissolve', shape: 'neon', color: 0xFFFFFFFF, effect: 'glow'),
  'حنّة': (title: 'ليلة الحنة', sub: 'أفراحنا تبدأ', look: [4, 1.1, 1.25, 22, -6, 0], transition: 'clockWipe', shape: 'corners', color: 0xFFFF9500, effect: null),
  'مولود': (title: 'أهلاً بالمولود', sub: 'نورت دنيتنا', look: [16, 0.92, 1, 6, -10, 14], transition: 'iris', shape: 'rounded', color: 0xFF38D9FF, effect: null),
  'رمضان': (title: 'رمضان كريم', sub: 'تقبل الله منا ومنكم', look: [-6, 1.14, 1.15, 26, 6, 0], transition: 'fadeToBlack', shape: 'neon', color: 0xFFFFD60A, effect: 'glow'),
  'سفر': (title: 'رحلة العمر', sub: 'ذكريات لا تنسى', look: [6, 1.12, 1.4, -10, 6, 0], transition: 'whipPan', shape: 'polaroid', color: 0xFFFFFFFF, effect: null),
  'ذكريات': (title: 'أيام جميلة', sub: 'من ألبومنا', look: [2, 0.95, 0.85, 20, 4, 24], transition: 'slide', shape: 'polaroid', color: 0xFFF2E8D5, effect: 'filmGrain'),
  'إعلان': (title: 'عرض خاص', sub: 'لفترة محدودة', look: [4, 1.2, 1.5, 0, 0, 0], transition: 'zoomIn', shape: 'frame', color: 0xFFFF3B30, effect: 'zoomPulse'),
  'رياضة': (title: 'لحظة الانتصار', sub: 'قوة وحماس', look: [-4, 1.3, 1.3, -6, 0, 0], transition: 'glitch', shape: 'bars', color: 0xFF000000, effect: 'shake'),
  'ريترو': (title: 'زمن جميل', sub: '1990', look: [6, 0.9, 1.2, -8, -10, 28], transition: 'flash', shape: 'film', color: 0xFFFFFFFF, effect: 'vhs'),
  'نيون': (title: 'ليل المدينة', sub: 'VEXA', look: [-10, 1.3, 1.4, -14, -12, 0], transition: 'cube', shape: 'neon', color: 0xFFFF2BD6, effect: 'rgbSplit'),
};

const _icons = {
  'زفاف ذهبي': '👰',
  'خطوبة': '💞',
  'عيد ميلاد': '🎂',
  'تخرج': '🎓',
  'دعوة': '💌',
  'تهنئة عيد': '🌟',
  'عائلي': '👨‍👩‍👧',
  'سينمائي': '🎬',
  'زفاف فضي': '💍',
  'حنّة': '🌿',
  'مولود': '👶',
  'رمضان': '🌙',
  'سفر': '✈️',
  'ذكريات': '📸',
  'إعلان': '📣',
  'رياضة': '⚽',
  'ريترو': '📼',
  'نيون': '🌃',
};

/// Every card shows the template applied to a frame of the user's own video.
Future<Template?> askTemplate(BuildContext context, Uint8List? picture) =>
    showDialog<Template>(
      context: context,
      builder: (c) => Dialog(
        child: SizedBox(
          width: 640,
          child: GridView.extent(
            maxCrossAxisExtent: 160,
            childAspectRatio: 1.35,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            padding: const EdgeInsets.all(12),
            children: [
              for (final e in templates.entries)
                InkWell(
                  onTap: () => Navigator.pop(c, e.value),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(fit: StackFit.expand, children: [
                      ColorFiltered(
                        colorFilter: ColorFilter.matrix(matrixOf(e.value.look)),
                        child: picture == null
                            ? const ColoredBox(color: Color(0xFF3D3A6B))
                            : Image.memory(picture, fit: BoxFit.cover),
                      ),
                      CustomPaint(painter: _Layers(layersOf(e.value, 1000))),
                      Align(
                        alignment: Alignment.center,
                        child: Text(_icons[e.key] ?? '✨',
                            style: const TextStyle(fontSize: 26)),
                      ),
                      Align(
                        alignment: Alignment.bottomRight,
                        child: Container(
                          color: Colors.black87,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child:
                              Text(e.key, style: const TextStyle(fontSize: 11)),
                        ),
                      ),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

class _Layers extends CustomPainter {
  _Layers(this.items);
  final List<TextItem> items;
  @override
  void paint(Canvas canvas, Size size) {
    for (final t in items) {
      t.paint(canvas, size);
    }
  }

  @override
  bool shouldRepaint(_Layers old) => true;
}

List<Clip> styled(List<Clip> clips, Template t) => [
      for (final c in clips)
        c
            .withLook('قالب', matrixOf(t.look), 1)
            .withTransition(t.transition)
    ];

List<TextItem> layersOf(Template t, int total) => [
      TextItem.create('', 0, total, 1).set({'p': t.shape, 'c': t.color}),
      TextItem.create(t.title, 0, total, 0.11)
          .set({'y': 0.2, 'c': t.color == 0xFF000000 ? 0xFFFFFFFF : t.color, 'l': 0xFF000000, 'm': 'zoom'}),
      TextItem.create(t.sub, 0, total, 0.06)
          .set({'y': 0.82, 'b': 0x99000000, 'm': 'up'}),
    ];
