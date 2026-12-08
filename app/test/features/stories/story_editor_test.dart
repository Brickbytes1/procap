import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/stories/story_editor_screen.dart';
import 'package:procap/features/stories/story_text.dart';
import 'package:procap/l10n/app_localizations.dart';

import '../../support/fake_image_picker.dart';

void main() {
  /// Opens the editor on a photo; [result] receives what it pops with.
  Future<void> openEditor(WidgetTester tester, void Function(Uint8List? edited) result) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result(await Navigator.push<Uint8List>(context, MaterialPageRoute(builder: (_) => StoryEditorScreen(photo: samplePhoto)))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump();
    // Reading the photo's size is real work outside the test clock.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
  }

  Finder canvas() => find.byType(AspectRatio);

  testWidgets('text goes on in the chosen style and colour, and Undo takes it off', (tester) async {
    await openEditor(tester, (_) {});

    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Open house Sunday');
    await tester.ensureVisible(find.text('Neon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neon'));
    await tester.tap(find.bySemanticsLabel('Yellow'));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    final text = tester.widget<StoryTextView>(find.byType(StoryTextView));
    expect(text.text, 'Open house Sunday');
    expect(text.style, StoryTextStyle.neon);
    expect(text.colour, const Color(0xFFF6C860));

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(find.byType(StoryTextView), findsNothing);
  });

  testWidgets('tapping a text opens it again; emptying it removes it', (tester) async {
    await openEditor(tester, (_) {});
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(StoryTextView));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.byType(StoryTextView), findsNothing);
  });

  testWidgets('dragging the arrows on a text makes it bigger or smaller; tapping the photo hides them', (tester) async {
    await openEditor(tester, (_) {});
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Sale');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    double scale() => tester
        .widget<Transform>(find.ancestor(of: find.byType(StoryTextView), matching: find.byType(Transform)).first)
        .transform
        .getMaxScaleOnAxis();
    final handle = find.bySemanticsLabel('Resize text');
    expect(handle, findsOneWidget, reason: 'a new text shows its resize arrows');

    await tester.drag(handle, const Offset(40, 40));
    await tester.pump();
    final bigger = scale();
    expect(bigger, greaterThan(1.1));

    await tester.drag(handle, const Offset(-40, -40));
    await tester.pump();
    expect(scale(), lessThan(bigger));

    // A resized text still moves with the finger (less the few points it takes to tell a drag from a tap).
    final before = tester.getCenter(find.byType(StoryTextView));
    await tester.drag(find.byType(StoryTextView), const Offset(-60, 0));
    await tester.pump();
    expect(tester.getCenter(find.byType(StoryTextView)).dx, inInclusiveRange(before.dx - 60, before.dx - 35));

    await tester.tapAt(tester.getTopLeft(canvas()) + const Offset(10, 10));
    await tester.pump();
    expect(handle, findsNothing);
  });

  testWidgets('an emoji from the sticker sheet goes on big, and a tap only selects it', (tester) async {
    await openEditor(tester, (_) {});
    await tester.tap(find.text('Sticker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🏠'));
    await tester.pumpAndSettle();

    final emoji = tester.widget<StoryTextView>(find.byType(StoryTextView));
    expect(emoji.text, '🏠');
    expect(emoji.style, StoryTextStyle.emoji);

    await tester.tap(find.byType(StoryTextView));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing, reason: 'an emoji has no words to change');
  });

  testWidgets('a property sticker goes on, Remove takes it off and Undo puts it back', (tester) async {
    await openEditor(tester, (_) {});
    await tester.tap(find.text('Sticker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stickers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🏠 Open house'));
    await tester.pumpAndSettle();
    expect(tester.widget<StoryTextView>(find.byType(StoryTextView)).text, '🏠 Open house');

    await tester.tap(find.bySemanticsLabel('Remove'));
    await tester.pump();
    expect(find.byType(StoryTextView), findsNothing);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(tester.widget<StoryTextView>(find.byType(StoryTextView)).text, '🏠 Open house');
  });

  testWidgets('the sticker sheet meets the touch-target and label guidelines', (tester) async {
    await openEditor(tester, (_) {});
    await tester.tap(find.text('Sticker'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(find.text('Stickers'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });

  testWidgets('the marker offers sizes and colours, draws on the photo, and Undo takes a line back', (tester) async {
    await openEditor(tester, (_) {});
    expect(find.byTooltip('Undo'), findsNothing, reason: 'nothing to undo yet');

    await tester.tap(find.text('Draw'));
    await tester.pump();
    for (final label in ['Thin marker', 'Medium marker', 'Thick marker', 'White', 'Red', 'Purple']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    await tester.tap(find.bySemanticsLabel('Red'));
    await tester.tap(find.bySemanticsLabel('Thick marker'));
    await tester.pump();
    await tester.drag(canvas(), const Offset(80, 40));
    await tester.pump();
    expect(find.byTooltip('Undo'), findsOneWidget);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(find.byTooltip('Undo'), findsNothing);
  });

  testWidgets('Share to story gives back the edited photo as an image', (tester) async {
    Uint8List? edited;
    await openEditor(tester, (result) => edited = result);

    await tester.tap(find.text('Share to story'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pumpAndSettle();

    expect(edited, isNotNull);
    expect(edited!.sublist(1, 4), 'PNG'.codeUnits);
  });

  testWidgets('closing the editor adds nothing', (tester) async {
    var closedWith = Uint8List(1);
    await openEditor(tester, (result) => closedWith = result ?? Uint8List(0));

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(closedWith, isEmpty);
  });

  testWidgets('the editor meets the touch-target and label guidelines', (tester) async {
    await openEditor(tester, (_) {});
    await tester.tap(find.text('Draw'));
    await tester.pump();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });
}
