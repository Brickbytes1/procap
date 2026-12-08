import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/feed/feed_screen.dart';
import 'package:procap/features/profile/person_screen.dart';
import 'package:procap/features/search/search_repository.dart';

import '../../support/fake_search_repository.dart';
import '../../support/pump_app.dart';

/// Search from the top bar: a box, results grouped by kind, each opening its own page; Explore cities before typing.
void main() {
  const hits = [
    SearchHit(kind: SearchKind.person, id: 'b0000000-0000-0000-0000-000000000002', title: 'Priya Sharma', detail: 'Plots in Jaipur', city: 'jaipur'),
    SearchHit(kind: SearchKind.company, id: 'c1', title: 'Priya Developers', city: 'jaipur', amount: 12),
    SearchHit(kind: SearchKind.community, id: 'g1', title: 'Pri Plot Club', city: 'kota', amount: 1),
    SearchHit(kind: SearchKind.hashtag, id: 'pricecheck', title: 'pricecheck'),
    SearchHit(kind: SearchKind.question, id: 'q1', title: 'What is the price of JDA approval?', detail: 'land', amount: 2),
    SearchHit(kind: SearchKind.post, id: 'p1', title: 'Prices on Tonk Road went up', amount: 3),
  ];

  Future<FakeSearchRepository> openSearch(WidgetTester tester, {List<SearchHit> found = hits}) async {
    usePhoneScreen(tester);
    final search = FakeSearchRepository(hits: found);
    await pumpProCapApp(tester, search: search);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    return search;
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  testWidgets('the search button opens a search box, with Explore cities one tap away before typing', (tester) async {
    await openSearch(tester);

    expect(find.text('Search people, companies, posts…'), findsOneWidget);
    expect(find.text('Find people, companies, communities, hashtags, questions and posts.'), findsOneWidget);
    await tester.tap(find.text('Explore cities'));
    await tester.pumpAndSettle();
    expect(find.text('Companies'), findsWidgets, reason: 'Explore cities opened');
  });

  testWidgets('from 3 letters it finds everything, grouped by kind and worded for each', (tester) async {
    final search = await openSearch(tester);

    await type(tester, 'pr');
    expect(find.text('Type at least 3 letters.'), findsOneWidget);
    expect(search.queries, isEmpty, reason: 'too short to ask the server');

    await type(tester, 'pri');
    expect(search.queries, ['pri']);
    for (final heading in ['People', 'Companies', 'Communities', 'Hashtags', 'Questions', 'Posts']) {
      expect(find.text(heading), findsOneWidget);
    }
    expect(find.text('Plots in Jaipur · Jaipur'), findsOneWidget);
    expect(find.text('Jaipur · 12 followers'), findsOneWidget);
    expect(find.text('Kota · 1 member'), findsOneWidget);
    expect(find.text('#pricecheck'), findsOneWidget);
    expect(find.text('Land · 2 answers'), findsOneWidget);
    expect(find.text('3 likes'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });

  testWidgets('typing quickly asks the server once, when typing pauses', (tester) async {
    final search = await openSearch(tester);
    for (final text in ['pri', 'priy', 'priya']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(search.queries, ['priya']);
  });

  testWidgets('a person opens their profile, and a hashtag its posts', (tester) async {
    await openSearch(tester);
    await type(tester, 'pri');

    await tester.tap(find.text('Priya Sharma'));
    await tester.pumpAndSettle();
    expect(find.byType(PersonScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('#pricecheck'));
    await tester.pumpAndSettle();
    expect(find.byType(TagScreen), findsOneWidget);
  });

  testWidgets('says when nothing matches, and Clear empties the box', (tester) async {
    await openSearch(tester, found: const []);
    await type(tester, 'zzzz');
    expect(find.text('Nothing found for “zzzz”.'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Explore cities'), findsOneWidget);
  });

  testWidgets('a failed search says so, and Try again searches again', (tester) async {
    final search = await openSearch(tester);
    search.error = Exception('offline');
    await type(tester, 'pri');
    final tryAgain = find.widgetWithText(TextButton, 'Try again');
    expect(tryAgain, findsOneWidget);

    search.error = null;
    await tester.tap(tryAgain);
    await tester.pumpAndSettle();
    expect(find.text('Priya Sharma'), findsOneWidget);
  });
}
