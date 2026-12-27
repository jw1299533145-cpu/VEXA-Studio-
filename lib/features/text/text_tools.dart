import 'package:flutter/material.dart';
import '../../models/text_item.dart';

const _emoji = '😀 😂 😍 😎 🥰 😘 😭 😡 🤔 🥳 😴 🤩 ❤️ 💔 🔥 ✨ ⭐ 🌙 ☀️ 🌹 '
    '🌸 🎉 🎂 🎁 🎵 👍 👏 🙏 💪 👀 ✅ ❌ ❗ ❓ 💯 🚀 👑 💎 📍 🇸🇩';

Future<String?> askSticker(BuildContext context) => showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: const Text('الملصقات'),
        content: Wrap(children: [
          for (final e in _emoji.split(' '))
            InkWell(
              onTap: () => Navigator.pop(c, e),
              child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(e, style: const TextStyle(fontSize: 30))),
            ),
        ]),
      ),
    );

/// The text lane: add buttons, then one bar per layer.
class TextTrack extends StatelessWidget {
  const TextTrack({
    super.key,
    required this.items,
    required this.total,
    required this.selected,
    required this.onSelect,
    required this.onText,
    required this.onSticker,
  });
  final List<TextItem> items;
  final int total, selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onText, onSticker;

  Widget _add(String label, VoidCallback onTap) => InkWell(
      onTap: onTap,
      child: Container(
        color: Colors.orange.shade800,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(label, style: const TextStyle(fontSize: 11)),
      ));

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 24,
        child: Row(children: [
          _add('+ نص', onText),
          const SizedBox(width: 2),
          _add('+ ملصق', onSticker),
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) => Stack(children: [
                const Positioned.fill(
                    child: ColoredBox(color: Color(0x33FF9500))),
                for (var i = 0; i < items.length; i++)
                  Positioned(
                    left: box.maxWidth * (items[i].start / total).clamp(0, 1),
                    width: (box.maxWidth *
                            (items[i].end - items[i].start) /
                            total)
                        .clamp(16, box.maxWidth),
                    top: 2,
                    bottom: 2,
                    child: GestureDetector(
                      onTap: () => onSelect(i),
                      child: Container(
                        color: i == selected
                            ? const Color(0xFF38D9FF)
                            : Colors.orange,
                        child: Text(items[i].text,
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            style: const TextStyle(
                                fontSize: 10, color: Colors.black)),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      );
}
