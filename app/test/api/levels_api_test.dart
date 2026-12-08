// The app's real points and levels queries against the local Supabase: what people do earns points on the server,
// and each person reads only their own.
@Tags(['api'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/feed/feed_repository.dart';
import 'package:procap/features/games/games_repository.dart';
import 'package:procap/features/groups/groups_repository.dart';
import 'package:procap/features/levels/levels_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_people.dart';

void main() {
  test('posting and playing earn points, a streak and a level; history pages by time', () async {
    final asha = await signUp('Asha');
    final ravi = await signUp('Ravi');
    final levels = LevelsRepository(asha.client);

    final start = await levels.myLevel();
    expect((start.points, start.level, start.nextMin, start.streakDays), (0, 1, 200, 0));

    await FeedRepository(asha.client).createPost(userId: asha.id, body: 'Plots near Ajmer Road');
    await GamesRepository(asha.client).recordLevel('tower_sort', 3);

    final now = await levels.myLevel();
    expect((now.points, now.streakDays, now.longestDays), (20, 1, 1), reason: 'post 5 + game 10 + streak day 5');

    final history = await levels.history();
    expect(history.map((event) => event.source).toSet(), {PointSource.post, PointSource.gameLevel, PointSource.streakDay});
    expect(await levels.history(after: history.last), isEmpty);

    expect(await LevelsRepository(ravi.client).history(), isEmpty, reason: "Ravi cannot see Asha's points");
  });

  test('a first post gives a badge that stays new until it is celebrated', () async {
    final asha = await signUp('Asha');
    final levels = LevelsRepository(asha.client);

    await FeedRepository(asha.client).createPost(userId: asha.id, body: 'My first post');
    final firstPost = (await levels.badges()).singleWhere((badge) => badge.badge == BadgeKind.firstPost);
    expect(firstPost.seen, isFalse);

    await levels.markBadgesSeen();
    expect((await levels.badges()).every((badge) => badge.seen), isTrue);
  });

  test('below Bronze the server refuses a community group; the city leaderboard reads in place order', () async {
    final asha = await signUp('AshaBoard');
    await expectLater(
      GroupsRepository(asha.client).create('Below Bronze'),
      throwsA(isA<PostgrestException>().having((error) => error.message, 'message', 'level_too_low')),
    );

    await FeedRepository(asha.client).createPost(userId: asha.id, body: 'On the board');
    final board = await LevelsRepository(asha.client).cityLeaderboard(allTime: true);
    expect(board.length, lessThanOrEqualTo(50));
    expect(board.map((entry) => entry.place), orderedEquals([for (var place = 1; place <= board.length; place++) place]));
  });
}
