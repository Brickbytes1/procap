import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/friendly_error_message.dart';
import 'package:procap/features/groups/community_group.dart';
import 'package:procap/features/levels/levels_repository.dart';
import 'package:procap/l10n/app_localizations_en.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_groups_repository.dart';
import '../../support/fake_levels_repository.dart';
import '../../support/pump_app.dart';

/// What levels unlock (stories and community groups at Bronze), and the city leaderboard.
void main() {
  LeaderboardEntry entry(int place, String id, String name, int points, {int level = 2}) =>
      LeaderboardEntry(place: place, personId: id, fullName: name, points: points, level: level);

  Future<void> openLevels(WidgetTester tester, FakeLevelsRepository levels) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester, levels: levels);
    await tester.tap(navButton('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Level ${levels.level.level} · '));
    await tester.pumpAndSettle();
  }

  testWidgets('below Bronze, adding to your story shows what it takes and leads to Levels', (tester) async {
    usePhoneScreen(tester);
    await pumpProCapApp(tester);
    await tester.tap(navButton('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('Add a story')).first);
    await tester.pumpAndSettle();

    expect(find.text('Reach Bronze to unlock this'), findsOneWidget);
    expect(find.text('200 points to Bronze'), findsWidgets);
    await tester.tap(find.text('How to earn points'));
    await tester.pumpAndSettle();
    expect(find.text('Levels'), findsOneWidget);
  });

  testWidgets('below Bronze, Join on a community does not join', (tester) async {
    usePhoneScreen(tester);
    final groups = FakeGroupsRepository()..addGroup(const CommunityGroup(id: 'g1', name: 'Jaipur brokers', memberCount: 12));
    await pumpProCapApp(tester, groups: groups);
    await tapInSettings(tester, 'Groups');
    await tester.tap(find.text('Jaipur brokers').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();

    expect(find.text('Reach Bronze to unlock this'), findsOneWidget);
    expect(groups.roles['g1']?[FakeAuthService.userId], isNull);
  });

  test('when the server refuses for the level, the message says what to do', () {
    expect(friendlyErrorMessage(const PostgrestException(message: 'level_too_low'), AppLocalizationsEn()),
        'Reach Bronze to do this. Post and play to earn points.');
  });

  testWidgets('each stop on the road says what it opens', (tester) async {
    await openLevels(tester, FakeLevelsRepository());
    expect(find.text('Stories and community groups'), findsOneWidget);
    expect(find.text('Sell your own courses'), findsOneWidget);
  });

  testWidgets('the leaderboard puts the top three on a podium, stars Diamond players and finds you', (tester) async {
    final levels = FakeLevelsRepository(level: bronzeLevel)
      ..thisWeek = [
        entry(1, 'p1', 'Rohit Agarwal', 120),
        entry(2, FakeAuthService.userId, 'Asha Sharma', 90),
        entry(3, 'p3', 'Kavita Jain', 60),
        entry(4, 'p4', 'Dev Mehta', 40, level: 6),
      ]
      ..allTime = [entry(1, 'p1', 'Rohit Agarwal', 9000)];
    await openLevels(tester, levels);
    await tester.tap(find.text('City leaderboard'));
    await tester.pumpAndSettle();

    expect(find.text('Rohit Agarwal'), findsOneWidget);
    expect(find.text('You'), findsOneWidget, reason: 'your own place says You');
    expect(find.bySemanticsLabel('Place 2, You, 90 points'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Dev Mehta'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.descendant(of: find.widgetWithText(ListTile, 'Dev Mehta'), matching: find.byIcon(Icons.star)), findsOneWidget,
        reason: 'the Diamond star');
    expect(find.textContaining('not in the top 50'), findsNothing);

    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();
    expect(find.text('9000 points'), findsOneWidget);
    expect(find.textContaining('not in the top 50'), findsOneWidget);
  });

  testWidgets('an empty leaderboard invites you to be first', (tester) async {
    await openLevels(tester, FakeLevelsRepository());
    await tester.tap(find.text('City leaderboard'));
    await tester.pumpAndSettle();
    expect(find.text('No one in your city has points yet. Be the first.'), findsOneWidget);
  });
}
