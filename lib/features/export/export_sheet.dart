import 'dart:math';
import 'package:flutter/material.dart';

typedef ExportChoice = ({int shortSide, int bitrate});

/// Offers only resolutions the source can fill (no upscaling).
Future<ExportChoice?> askQuality(
    BuildContext context, int sourceShort, double seconds) {
  // 720p by default: much faster to encode on a phone.
  var side = sourceShort > 720 ? 720 : 0, rate = 5000000;
  return showDialog<ExportChoice>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      Widget chip(String text, bool on, VoidCallback tap) => ChoiceChip(
          label: Text(text), selected: on, onSelected: (_) => set(tap));
      return AlertDialog(
        scrollable: true,
        title: const Text('جودة التصدير (MP4)'),
        content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('الدقة'),
          Wrap(spacing: 8, children: [
            chip('الأصلية', side == 0, () => side = 0),
            for (final s in [2160, 1440, 1080, 720, 480])
              if (s < sourceShort) chip('${s}p', side == s, () => side = s),
          ]),
          const SizedBox(height: 8),
          const Text('معدل البت'),
          Wrap(spacing: 8, children: [
            for (final e in {'عالية': 10, 'متوسطة': 5, 'صغيرة': 2}.entries)
              chip(e.key, rate == e.value * 1000000,
                  () => rate = e.value * 1000000),
          ]),
          const SizedBox(height: 8),
          Text('الحجم التقريبي: ${max(1, (rate * seconds / 8e6).round())} MB'),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(c, (shortSide: side, bitrate: rate)),
              child: const Text('تصدير')),
        ],
      );
    }),
  );
}
