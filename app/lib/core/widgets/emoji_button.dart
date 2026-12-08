import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// The emoji ProCap offers: homes and keys first, then the everyday ones people send on WhatsApp.
const pickableEmoji = [
  '🏠', '🏡', '🏢', '🏬', '🏗️', '🏘️', '🔑', '📍', '💰', '💸', '📈', '📉', //
  '🛋️', '🛏️', '🚿', '🏊', '🌳', '🌇', '🚗', '📅', '⏰', '📞', '✅', '❌', //
  '😀', '😊', '😂', '🤣', '😍', '🥰', '😘', '😎', '🤩', '🥳', '😇', '🙂', //
  '😉', '😅', '🤔', '🤗', '😮', '😢', '😭', '😡', '😴', '🤐', '😬', '🙄', //
  '👍', '👎', '👏', '🙌', '🙏', '🤝', '💪', '👌', '✌️', '🤞', '👋', '☝️', //
  '❤️', '💙', '💚', '💛', '🧡', '💜', '🔥', '⭐', '✨', '🎉', '🎁', '💯', //
  '🏆', '💎', '👑', '🚀', '🎯', '📸', '🎥', '📝', '📢', '☕', '🍬', '🌞', //
];

/// A smiley button for a text box: opens a grid of emoji and puts each one tapped at the cursor, like WhatsApp's
/// emoji key. The grid stays open for several. [maxLength] (in code points, as the box's own limit) stops it at the
/// box's limit; [onChanged] runs after each emoji, as typing would.
class EmojiButton extends StatelessWidget {
  const EmojiButton({super.key, required this.controller, this.maxLength, this.onChanged});

  final TextEditingController controller;
  final int? maxLength;
  final ValueChanged<String>? onChanged;

  void _insert(String emoji) {
    final value = controller.value;
    final limit = maxLength;
    if (limit != null && value.text.runes.length + emoji.runes.length > limit) return;
    final selection = value.selection.isValid ? value.selection : TextSelection.collapsed(offset: value.text.length);
    final text = value.text.replaceRange(selection.start, selection.end, emoji);
    controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: selection.start + emoji.length));
    onChanged?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      tooltip: l10n.emoji,
      icon: const Icon(Icons.emoji_emotions_outlined),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: GridView.extent(
            maxCrossAxisExtent: 52,
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              for (final emoji in pickableEmoji)
                InkResponse(
                  onTap: () => _insert(emoji),
                  child: Center(child: Text(emoji, style: const TextStyle(fontSize: 28))),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
