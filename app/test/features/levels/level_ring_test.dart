import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/levels/level_path.dart';
import 'package:procap/features/profile/profile_photo.dart';

import '../../support/fake_chat_repository.dart';
import '../../support/fake_feed_repository.dart';
import '../../support/fake_levels_repository.dart';
import '../../support/pump_app.dart';

/// The ring in a person's level colour around their photo, in the feed and the chat list.
void main() {
  const ravi = 'b0000000-0000-0000-0000-000000000002';
  const neha = 'b0000000-0000-0000-0000-000000000003';

  Iterable<Color?> rings(WidgetTester tester) => tester.widgetList<PersonSquare>(find.byType(PersonSquare)).map((photo) => photo.ring);

  testWidgets('feed photos are ringed in each author\'s level colour, fetched in one call for the page', (tester) async {
    usePhoneScreen(tester);
    final levels = FakeLevelsRepository()
      ..personLevels[ravi] = 4
      ..personLevels[neha] = 2;
    await pumpProCapApp(
      tester,
      levels: levels,
      feeds: FakeFeedRepository(posts: [
        samplePost(id: 'p1', body: 'Ravi one'),
        samplePost(id: 'p2', body: 'Neha one', authorId: neha, authorName: 'Neha Jain'),
        samplePost(id: 'p3', body: 'Ravi two'),
      ]),
    );
    await openFeed(tester);

    expect(rings(tester), containsAll([levelColors[3], levelColors[1]]));
    expect(find.bySemanticsLabel(RegExp('^Gold')), findsWidgets);
    expect(levels.levelCalls, hasLength(1), reason: 'one call for every photo on screen, not one per photo');
    expect(levels.levelCalls.single.toSet(), containsAll([ravi, neha]));
  });

  testWidgets('a direct chat in the list is ringed in the other person\'s level colour', (tester) async {
    usePhoneScreen(tester);
    final levels = FakeLevelsRepository()..personLevels[ravi] = 6;
    await pumpProCapApp(tester, levels: levels, chats: FakeChatRepository(chats: [sampleChat()]));
    await openMessages(tester);

    expect(rings(tester), contains(levelColors[5]));
    expect(find.bySemanticsLabel(RegExp('^Diamond')), findsOneWidget);
  });
}
