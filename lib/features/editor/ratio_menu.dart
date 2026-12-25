import 'package:flutter/material.dart';

const ratios = <String, double>{
  'الأصلي': 0,
  '9:16': 9 / 16,
  '16:9': 16 / 9,
  '1:1': 1,
  '4:5': 4 / 5,
  '5:4': 5 / 4,
  '4:3': 4 / 3,
  '3:4': 3 / 4,
  '3:2': 3 / 2,
  '2:3': 2 / 3,
  '2:1': 2,
  '1.85:1': 1.85,
  '2.35:1': 2.35,
  '21:9': 21 / 9,
  '1.91:1': 1.91,
  '18:9': 2,
  '9:18': 0.5,
  '19.5:9': 19.5 / 9,
  '9:19.5': 9 / 19.5,
  '4:1': 4,
  'A4': 210 / 297,
};

Future<double?> askCustomRatio(BuildContext context) {
  var w = '', h = '';
  Widget field(String label, ValueChanged<String> set) => TextField(
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
      onChanged: set);
  return showDialog<double>(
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
}
