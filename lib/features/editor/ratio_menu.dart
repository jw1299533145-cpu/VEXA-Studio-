import 'package:flutter/material.dart';

const ratios = <String, double>{
  'الأصلي': 0,
  '9:16 تيك توك وريلز': 9 / 16,
  '16:9 يوتيوب': 16 / 9,
  '1:1 مربع': 1,
  '4:5 إنستغرام': 4 / 5,
  '5:4': 5 / 4,
  '4:3': 4 / 3,
  '3:4': 3 / 4,
  '3:2': 3 / 2,
  '2:3': 2 / 3,
  '2:1': 2,
  '1.85:1 سينما': 1.85,
  '2.35:1 سينما عريض': 2.35,
  '21:9': 21 / 9,
};

class RatioMenu extends StatelessWidget {
  const RatioMenu({super.key, required this.onSelected});
  final ValueChanged<double> onSelected;

  Future<void> _custom(BuildContext context) async {
    var w = '', h = '';
    Widget field(String label, ValueChanged<String> set) => TextField(
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
        onChanged: set);
    final value = await showDialog<double>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: const Text('أبعاد مخصصة'),
        content: Column(children: [
          field('العرض', (v) => w = v),
          field('الارتفاع', (v) => h = v),
        ]),
        actions: [
          TextButton(
            child: const Text('تطبيق'),
            onPressed: () {
              final a = double.tryParse(w), b = double.tryParse(h);
              if (a != null && b != null && a > 0 && b > 0) {
                Navigator.pop(c, (a / b).clamp(0.2, 5.0).toDouble());
              }
            },
          ),
        ],
      ),
    );
    if (value != null) onSelected(value);
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<double>(
        icon: const Icon(Icons.aspect_ratio),
        tooltip: 'نسبة العرض',
        onSelected: (v) => v < 0 ? _custom(context) : onSelected(v),
        itemBuilder: (_) => [
          for (final e in ratios.entries)
            PopupMenuItem(value: e.value, child: Text(e.key)),
          const PopupMenuItem(value: -1.0, child: Text('مخصص…')),
        ],
      );
}
