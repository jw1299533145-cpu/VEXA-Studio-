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

/// A layer lane: add buttons, then one bar per layer of its kind.
class LayerTrack extends StatelessWidget {
  const LayerTrack({
    super.key,
    required this.items,
    required this.pictures,
    required this.total,
    required this.selected,
    required this.onSelect,
    required this.buttons,
  });
  final List<TextItem> items;
  final bool pictures;
  final int total, selected;
  final ValueChanged<int> onSelect;
  final Map<String, VoidCallback> buttons;

  @override
  Widget build(BuildContext context) => Container(
        height: 32,
        margin: const EdgeInsets.only(top: 2),
        child: Row(children: [
          for (final b in buttons.entries)
            InkWell(
              onTap: b.value,
              child: Container(
                color: pictures ? Colors.purple : Colors.orange.shade800,
                alignment: Alignment.center,
                margin: const EdgeInsets.only(right: 2),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(b.key, style: const TextStyle(fontSize: 12)),
              ),
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) => Stack(children: [
                Positioned.fill(
                    child: ColoredBox(
                        color: pictures
                            ? const Color(0x339C27B0)
                            : const Color(0x33FF9500))),
                for (var i = 0; i < items.length; i++)
                  if ((items[i].image != null) == pictures)
                    Positioned(
                      left: box.maxWidth * (items[i].start / total).clamp(0, 1),
                      width: (box.maxWidth *
                              (items[i].end - items[i].start) /
                              total)
                          .clamp(28, box.maxWidth),
                      top: 2,
                      bottom: 2,
                      child: GestureDetector(
                        onTap: () => onSelect(i),
                        child: Container(
                          alignment: Alignment.center,
                          color: i == selected
                              ? const Color(0xFF38D9FF)
                              : (pictures ? Colors.purpleAccent : Colors.orange),
                          child: Text(items[i].text,
                              maxLines: 1,
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.black)),
                        ),
                      ),
                    ),
              ]),
            ),
          ),
        ]),
      );
}
