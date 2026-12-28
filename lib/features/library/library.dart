import 'package:flutter/material.dart';
import '../../models/project.dart';
import '../../models/text_item.dart';
import '../filters/filters.dart';

const shapeNames = {
  'heart': 'قلب', 'star': 'نجمة', 'circle': 'دائرة', 'box': 'مربع', //
  'arrow': 'سهم', 'line': 'شريط', 'frame': 'إطار', 'double': 'إطار مزدوج',
  'corners': 'زوايا', 'bars': 'سينما', 'sparkle': 'بريق', 'ring': 'حلقة',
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
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in shapeNames.entries)
              ActionChip(
                  label: Text(e.value),
                  onPressed: () => Navigator.pop(c, (e.key, color))),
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
};

Future<Template?> askTemplate(BuildContext context) => showDialog<Template>(
      context: context,
      builder: (c) => SimpleDialog(title: const Text('قوالب المناسبات'), children: [
        for (final e in templates.entries)
          SimpleDialogOption(
              onPressed: () => Navigator.pop(c, e.value), child: Text(e.key)),
      ]),
    );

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
