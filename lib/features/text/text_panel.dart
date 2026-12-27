import 'package:flutter/material.dart';
import '../../models/text_item.dart';

const _colors = [
  0xFFFFFFFF, 0xFF000000, 0xFFFFD60A, 0xFFFF3B30, 0xFFFF4D8D, //
  0xFF8B3DFF, 0xFF3D6BFF, 0xFF38D9FF, 0xFF34C759, 0xFFFF9500,
];
const _templates = <String, Map<String, dynamic>>{
  'عادي': {'c': 0xFFFFFFFF, 'b': 0, 'l': 0, 'g': 0},
  'محدد': {'c': 0xFFFFFFFF, 'b': 0, 'l': 0xFF000000, 'g': 0},
  'أصفر': {'c': 0xFF000000, 'b': 0xFFFFD60A, 'l': 0, 'g': 0},
  'أبيض': {'c': 0xFF000000, 'b': 0xFFFFFFFF, 'l': 0, 'g': 0},
  'عاجل': {'c': 0xFFFFFFFF, 'b': 0xFFD70015, 'l': 0, 'g': 0, 'y': 0.85},
  'ترجمة': {'c': 0xFFFFFFFF, 'b': 0x99000000, 'l': 0, 'g': 0, 'y': 0.88},
  'نيون': {'c': 0xFFFFFFFF, 'b': 0, 'l': 0, 'g': 0xFFFF2BD6},
  'سماوي': {'c': 0xFF38D9FF, 'b': 0, 'l': 0xFFFFFFFF, 'g': 0},
};

class TextPanel extends StatelessWidget {
  const TextPanel({
    super.key,
    required this.item,
    required this.time,
    required this.onStart,
    required this.onChange,
    required this.onEdit,
    required this.onDelete,
    required this.onDone,
  });
  final TextItem item;
  final int time;
  final VoidCallback onStart, onEdit, onDelete, onDone;
  final ValueChanged<TextItem> onChange;

  void _apply(Map<String, dynamic> change) {
    onStart();
    onChange(item.set(change));
  }

  Widget _row(String label, String key, {bool none = true}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 11)),
        SizedBox(
          height: 30,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final c in [if (none) 0, ..._colors])
              GestureDetector(
                onTap: () => _apply({key: c}),
                child: Container(
                  width: 24,
                  margin: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(c),
                    border: Border.all(
                        color: item.data[key] == c
                            ? const Color(0xFF38D9FF)
                            : Colors.white30,
                        width: 2),
                  ),
                  child: c == 0 ? const Icon(Icons.block, size: 14) : null,
                ),
              ),
          ]),
        ),
      ]);

  Widget _slider(
          String label, String key, double value, double min, double max) =>
      Row(children: [
        Text(label, style: const TextStyle(fontSize: 11)),
        Expanded(
          child: Slider(
            min: min,
            max: max,
            value: value.clamp(min, max),
            onChangeStart: (_) => onStart(),
            onChanged: (v) => onChange(item.set({key: v})),
          ),
        ),
      ]);

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(8), children: [
        Row(children: [
          IconButton(
              onPressed: onDone,
              icon: const Icon(Icons.check),
              tooltip: 'تم'),
          IconButton(
              onPressed: onEdit,
              icon: const Icon(Icons.edit),
              tooltip: 'تعديل النص'),
          IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
              tooltip: 'حذف'),
        ]),
        Wrap(spacing: 4, children: [
          for (final e in _templates.entries)
            ActionChip(label: Text(e.key), onPressed: () => _apply(e.value)),
        ]),
        _row('لون النص', 'c', none: false),
        _row('الخلفية', 'b'),
        _row('المحيط', 'l'),
        _row('التوهج', 'g'),
        _slider('الحجم', 's', item.size, 0.03, 0.4),
        _slider('الشفافية', 'o', item.opacity, 0.1, 1),
        _slider('الدوران', 'r', item.angle, -3.14, 3.14),
        Wrap(spacing: 4, children: [
          OutlinedButton(
              onPressed: time < item.end ? () => _apply({'a': time}) : null,
              child: const Text('يبدأ هنا')),
          OutlinedButton(
              onPressed: time > item.start ? () => _apply({'z': time}) : null,
              child: const Text('ينتهي هنا')),
        ]),
      ]);
}

Future<String?> askText(BuildContext context, [String initial = '']) {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      scrollable: true,
      content: TextFormField(
        initialValue: initial,
        autofocus: true,
        maxLines: 2,
        decoration: const InputDecoration(hintText: 'اكتب النص'),
        onChanged: (v) => value = v,
      ),
      actions: [
        FilledButton(
            onPressed: () => Navigator.pop(
                c, value.trim().isEmpty ? null : value.trim()),
            child: const Text('تم')),
      ],
    ),
  );
}
