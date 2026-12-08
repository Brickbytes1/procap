import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifications/notifications_providers.dart';
import '../stories/stories_row.dart';
import 'feed_screen.dart';

/// Home's For you pill, as the design: the Stories row (your pin, then a house per person you follow), then
/// everyone's posts as one scrolling feed.
class ForYouView extends ConsumerWidget {
  const ForYouView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => FeedList(
        tag: null,
        header: const [StoriesRow()],
        onRefresh: () {
          ref.invalidate(storiesRowProvider);
          ref.invalidate(unreadNotificationsProvider);
        },
      );
}
