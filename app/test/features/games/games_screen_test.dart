import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:procap/features/games/games_repository.dart';
import 'package:procap/features/games/games_screen.dart';
import 'package:procap/features/games/realty_rush/realty_rush.dart';
import 'package:procap/features/games/realty_rush/screens/home_screen.dart';
import 'package:procap/features/games/realty_rush/state/game_state.dart';
import 'package:procap/features/games/smash_city/smash_city.dart';
import 'package:procap/features/games/tower_sort/tower_sort.dart';
import 'package:procap/features/games/daily_progress.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_games_repository.dart';
import '../../support/pump_app.dart';
import '../../support/silent_audio.dart';

Future<void> openGamesTab(WidgetTester tester, {FakeGamesRepository? games}) async {
  await pumpProCapApp(tester, games: games);
  await tester.tap(find.byTooltip('Games'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(silenceAudio);

  testWidgets('the Games tab shows Realty Rush with today\'s level ready', (tester) async {
    await openGamesTab(tester);

    expect(find.text('Featured'), findsOneWidget);
    expect(find.text("Today's level is ready"), findsWidgets);

    await tester.scrollUntilVisible(find.text('More games coming soon'), 200);
    expect(find.text('3 games'), findsOneWidget);
    expect(find.text('Tower Sort'), findsOneWidget);
    expect(find.text('Realty Rush'), findsNWidgets(2), reason: 'the featured card and its tile in All games');
    expect(find.text('More games coming soon'), findsOneWidget);
    expect(find.textContaining('-day streak'), findsNothing, reason: 'no streak before the first win');
  });

  testWidgets('with nobody on the leaderboard, it says how to get on it', (tester) async {
    await openGamesTab(tester);

    expect(find.text('Leaderboard'), findsOneWidget);
    expect(find.text('Play a level and follow people to see how you rank.'), findsOneWidget);
  });

  testWidgets('the leaderboard shows the top three people you follow, and your place when you are further down', (tester) async {
    LeaderboardPlayer player(String id, String name, int stars) =>
        LeaderboardPlayer(id: id, fullName: name, stars: stars, levelsSolved: stars ~/ 2, streak: 1);
    await openGamesTab(tester, games: FakeGamesRepository(players: [
      player('p1', 'Rohit Agarwal', 16),
      player('p2', 'Anjali Gupta', 12),
      player('p3', 'Kavita Jain', 9),
      player(FakeAuthService.userId, 'Navya', 3),
    ]));

    expect(find.text('#1'), findsOneWidget);
    expect(find.text('Rohit'), findsOneWidget, reason: 'first names keep the cards short');
    expect(find.text('16 stars'), findsOneWidget);
    expect(find.text('Kavita'), findsOneWidget);
    expect(find.text('You are #4 with 3 stars'), findsOneWidget);
  });

  testWidgets('Tower Sort opens from its tile and leaves with its back button', (tester) async {
    await openGamesTab(tester);
    await tester.scrollUntilVisible(find.text('More games coming soon'), 200);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tower Sort'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Play level 1'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Play level 1'), findsNothing);
    expect(find.text('Tower Sort'), findsOneWidget, reason: 'back on the Games tab');
  });

  testWidgets('a solved Tower Sort level is reported to the server too', (tester) async {
    final games = FakeGamesRepository();
    await openGamesTab(tester, games: games);
    final container = ProviderScope.containerOf(tester.element(find.byType(GamesScreen)));
    final DailyProgress state = await container.read(towerSortStateProvider.future);

    state.completeLevel(2);
    await tester.pump();

    expect(games.recorded, [('tower_sort', 2)]);
  });

  testWidgets('a Smash City level with a star is reported to the server too', (tester) async {
    final games = FakeGamesRepository();
    await openGamesTab(tester, games: games);
    final container = ProviderScope.containerOf(tester.element(find.byType(GamesScreen)));
    final DailyProgress progress = await container.read(smashCityProgressProvider.future);

    progress.completeLevel(1);
    await tester.pump();

    expect(games.recorded, [('smash_city', 1)]);
  });

  testWidgets('a solved level is reported to the server', (tester) async {
    final games = FakeGamesRepository();
    await openGamesTab(tester, games: games);
    final container = ProviderScope.containerOf(tester.element(find.byType(GamesScreen)));
    final GameState state = await container.read(realtyRushStateProvider.future);

    state.completeLevel(state.nextLevel, 3);
    await tester.pump();

    expect(games.recorded, [('realty_rush', 3)]);
  });

  testWidgets('Play opens the game full screen with no pop-up, and its back button returns to the Games tab', (tester) async {
    await openGamesTab(tester);

    await tester.tap(find.text('Play'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byTooltip('Games'), findsNothing, reason: 'the game covers the ProCap menu');

    expect(find.text('Daily commission'), findsNothing, reason: 'no reward sheet pops up over the game');

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.text('Featured'), findsOneWidget);
  });
}
