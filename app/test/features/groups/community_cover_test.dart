import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/groups/community_cover.dart';

/// A community's cover shows its photo when it has one, and the drawn contour picture otherwise (and behind the
/// photo while it loads or if it fails).
void main() {
  Future<void> pumpCover(WidgetTester tester, {String? photoUrl}) => tester.pumpWidget(
        MaterialApp(home: SizedBox.square(dimension: 100, child: CommunityCover(groupId: 'g1', photoUrl: photoUrl))),
      );

  testWidgets('a community with a cover shows its photo over the contours', (tester) async {
    await pumpCover(tester, photoUrl: 'https://example.test/cover.jpg');
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('a community without a cover keeps the contour picture', (tester) async {
    await pumpCover(tester);
    expect(find.byType(Image), findsNothing);
    expect(find.byType(CustomPaint), findsWidgets);
  });
}
