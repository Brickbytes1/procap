import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

/// The looks a story's text can have, like Instagram's text styles. [emoji] is for a lone emoji placed from the
/// sticker sheet: big, in its own colours.
enum StoryTextStyle { classic, strong, neon, typewriter, emoji }

/// The colours for the marker and text, with the name a screen reader says for each.
final storyColours = <(Color, String Function(AppLocalizations))>[
  (Colors.white, (l10n) => l10n.colourWhite),
  (Colors.black, (l10n) => l10n.colourBlack),
  (procapIce, (l10n) => l10n.colourLightBlue),
  (const Color(0xFF4A8CFF), (l10n) => l10n.colourBlue),
  (const Color(0xFFF6C860), (l10n) => l10n.colourYellow),
  (const Color(0xFFFF5A5A), (l10n) => l10n.colourRed),
  (const Color(0xFF5ED39A), (l10n) => l10n.colourGreen),
  (const Color(0xFFFF7EB6), (l10n) => l10n.colourPink),
  (const Color(0xFFB48CFF), (l10n) => l10n.colourPurple),
];

/// A piece of text placed on the photo: what it says, its look, and where and how big it sits.
class StoryText {
  StoryText({required this.text, required this.style, required this.colour, required this.centre, this.scale = 1});

  String text;
  StoryTextStyle style;
  Color colour;

  /// Its middle, in the photo's own coordinates on screen.
  Offset centre;
  double scale;
}

/// Black or white, whichever reads better on [colour].
Color _onColour(Color colour) => colour.computeLuminance() > 0.5 ? Colors.black : Colors.white;

/// How text in [style] and [colour] is drawn, and the box behind it if the style has one.
({TextStyle text, Color? box}) storyTextLook(StoryTextStyle style, Color colour) => switch (style) {
      StoryTextStyle.classic => (
          text: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.15, color: colour, shadows: const [Shadow(color: Color(0x66000000), blurRadius: 6)]),
          box: null,
        ),
      StoryTextStyle.strong => (text: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.15, color: _onColour(colour)), box: colour),
      StoryTextStyle.neon => (
          text: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            height: 1.15,
            color: Color.lerp(colour, Colors.white, 0.55),
            shadows: [Shadow(color: colour, blurRadius: 8), Shadow(color: colour, blurRadius: 20), Shadow(color: colour, blurRadius: 36)],
          ),
          box: null,
        ),
      StoryTextStyle.typewriter => (
          text: TextStyle(fontFamily: procapMono, fontSize: 24, height: 1.3, color: colour),
          box: const Color(0x99000000),
        ),
      StoryTextStyle.emoji => (text: const TextStyle(fontSize: 64, height: 1.1), box: null),
    };

/// A [StoryText] drawn in its look.
class StoryTextView extends StatelessWidget {
  const StoryTextView({super.key, required this.text, required this.style, required this.colour});

  final String text;
  final StoryTextStyle style;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    final look = storyTextLook(style, colour);
    final label = Text(text, textAlign: TextAlign.center, style: look.text);
    final box = look.box;
    if (box == null) return label;
    return DecoratedBox(
      decoration: BoxDecoration(color: box, borderRadius: BorderRadius.circular(10)),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: label),
    );
  }
}

/// A row of colour dots; the picked one has a ring. Each dot is a full-size tap target with its colour's name.
class StoryColourPicker extends StatelessWidget {
  const StoryColourPicker({super.key, required this.selected, required this.onPick});

  final Color selected;
  final ValueChanged<Color> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Spacing.x2),
      child: Row(
        children: [
          for (final (colour, name) in storyColours)
            Semantics(
              button: true,
              selected: colour == selected,
              label: name(l10n),
              excludeSemantics: true,
              child: InkResponse(
                onTap: () => onPick(colour),
                radius: 24,
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(
                    child: Container(
                      width: colour == selected ? 32 : 26,
                      height: colour == selected ? 32 : 26,
                      decoration: BoxDecoration(color: colour, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: colour == selected ? 3 : 1.5)),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Opens the full-screen text writer over the editor. Returns the finished text, or null when it is left empty.
Future<StoryText?> writeStoryText(BuildContext context, StoryText text) => Navigator.of(context).push<StoryText?>(PageRouteBuilder<StoryText?>(
      opaque: false,
      barrierColor: const Color(0xB3000000),
      pageBuilder: (_, _, _) => _StoryTextWriter(text: text),
    ));

/// Typing text for a story: the look along the top, the text in the middle as it will appear, colours at the bottom.
class _StoryTextWriter extends StatefulWidget {
  const _StoryTextWriter({required this.text});

  final StoryText text;

  @override
  State<_StoryTextWriter> createState() => _StoryTextWriterState();
}

class _StoryTextWriterState extends State<_StoryTextWriter> {
  late final _controller = TextEditingController(text: widget.text.text);
  late StoryTextStyle _style = widget.text.style;
  late Color _colour = widget.text.colour;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _done() {
    final text = _controller.text.trim();
    Navigator.pop(context, text.isEmpty ? null : (widget.text..text = text..style = _style..colour = _colour));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final look = storyTextLook(_style, _colour);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(64, 48)),
                onPressed: _done,
                child: Text(l10n.storyDone, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x3),
              child: Row(
                spacing: Spacing.x2,
                children: [
                  for (final (style, name) in [
                    (StoryTextStyle.classic, l10n.storyStyleClassic),
                    (StoryTextStyle.strong, l10n.storyStyleStrong),
                    (StoryTextStyle.neon, l10n.storyStyleNeon),
                    (StoryTextStyle.typewriter, l10n.storyStyleTypewriter),
                  ])
                    ChoiceChip(
                      label: Text(name),
                      selected: style == _style,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) => setState(() => _style = style),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.x6),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: look.box, borderRadius: BorderRadius.circular(10)),
                    child: Padding(
                      padding: look.box == null ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: IntrinsicWidth(
                        child: TextField(
                          controller: _controller,
                          autofocus: true,
                          maxLines: null,
                          maxLength: 200,
                          textAlign: TextAlign.center,
                          style: look.text,
                          cursorColor: Colors.white,
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            counterText: '',
                            hintText: l10n.storyTextHint,
                            hintStyle: look.text.copyWith(color: look.text.color?.withValues(alpha: 0.5)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            StoryColourPicker(selected: _colour, onPick: (colour) => setState(() => _colour = colour)),
            const SizedBox(height: Spacing.x2),
          ],
        ),
      ),
    );
  }
}
