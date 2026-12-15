import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/friendly_error_message.dart';
import '../../core/paged_list.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/load_more_footer.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../levels/person_level.dart';
import '../profile/city.dart';
import 'insights_repository.dart';

final topPostsProvider = FutureProvider.autoDispose.family<List<TopPost>, int>(
  (ref, days) => ref.read(insightsRepositoryProvider).topPosts(days),
);
final audienceProvider = FutureProvider.autoDispose.family<List<AudienceGroup>, int>(
  (ref, days) => ref.read(insightsRepositoryProvider).audience(days),
);
final visitorsProvider = AsyncNotifierProvider.autoDispose<VisitorsController, PagedList<ProfileVisitor>>(VisitorsController.new);
final postInsightsProvider = FutureProvider.autoDispose.family<PostInsights, String>(
  (ref, postId) => ref.read(insightsRepositoryProvider).postInsights(postId),
);

class VisitorsController extends PagedListController<ProfileVisitor> {
  @override
  int get pageSize => visitorsPageSize;

  @override
  Future<List<ProfileVisitor>> fetchPage(ProfileVisitor? after) => ref.read(insightsRepositoryProvider).visitors(after: after);
}

/// A section heading and its body, or a short line while it loads or fails.
Widget _section<T>(BuildContext context, String title, AsyncValue<T> value, Widget Function(T value) body) {
  final l10n = AppLocalizations.of(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: Spacing.x2),
      switch (value) {
        AsyncValue(:final value?) => body(value),
        AsyncValue(:final error?) => Text(friendlyErrorMessage(error, l10n)),
        _ => const SkeletonList(rows: 3),
      },
    ],
  );
}

class TopPostsSection extends ConsumerWidget {
  const TopPostsSection({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _section(context, l10n.insightsTopPosts, ref.watch(topPostsProvider(days)), (posts) {
      if (posts.isEmpty) return Text(l10n.insightsTopPostsEmpty);
      return Column(
        children: [
          for (final post in posts)
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 64,
              leading: post.photoUrl == null
                  ? const Icon(Icons.notes_outlined)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(Radii.inner),
                      child: Image.network(post.photoUrl!, width: 48, height: 48, fit: BoxFit.cover, cacheWidth: 144),
                    ),
              title: Text(post.body?.isNotEmpty == true ? post.body! : l10n.insightsPhotoPost, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(l10n.insightsTopPostLine(post.reached, post.likes, post.comments, post.shares)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showPostInsights(context, post.id),
            ),
        ],
      );
    });
  }
}

class AudienceSection extends ConsumerWidget {
  const AudienceSection({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return _section(context, l10n.insightsAudience, ref.watch(audienceProvider(days)), (groups) {
      if (groups.isEmpty) return Text(l10n.insightsAudienceEmpty);
      Widget part(String title, Iterable<AudienceGroup> rows) {
        final list = rows.toList();
        if (list.isEmpty) return const SizedBox.shrink();
        final total = list.fold(0, (sum, group) => sum + group.people);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: text.titleSmall),
            for (final group in list)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.x1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${group.isCity ? (cityLabel(group.label, l10n) ?? l10n.cityOther) : l10n.levelName(group.label)} · '
                      '${l10n.insightsPeople(group.people)}',
                    ),
                    const SizedBox(height: Spacing.x1),
                    ExcludeSemantics(child: LinearProgressIndicator(value: group.people / total, minHeight: 8)),
                  ],
                ),
              ),
            const SizedBox(height: Spacing.x3),
          ],
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          part(l10n.insightsCities, groups.where((g) => g.isCity)),
          part(l10n.insightsLevels, groups.where((g) => !g.isCity)),
        ],
      );
    });
  }
}

/// Who visited: names only when the person shows their own name when visiting, and only of visitors who show theirs.
class VisitorsSection extends ConsumerWidget {
  const VisitorsSection({super.key, required this.summary});

  final InsightsSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    if (!summary.showsNames) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.insightsVisitors, style: text.titleMedium),
          const SizedBox(height: Spacing.x2),
          Text(l10n.insightsVisitorsHidden(summary.privateVisitors)),
          const SizedBox(height: Spacing.x2),
          OutlinedButton.icon(
            onPressed: () => context.push('/profile/privacy'),
            icon: const Icon(Icons.visibility_outlined),
            label: Text(l10n.insightsShowMyName),
          ),
        ],
      );
    }
    final dateFormat = DateFormat.MMMd(Localizations.localeOf(context).toLanguageTag());
    return _section(context, l10n.insightsVisitors, ref.watch(visitorsProvider), (page) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (page.items.isEmpty && summary.privateVisitors == 0) Text(l10n.insightsVisitorsEmpty),
          for (final visitor in page.items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 56,
              leading: LevelPhoto(personId: visitor.id, name: visitor.fullName, photoPath: visitor.avatarPath),
              title: Text(visitor.fullName),
              subtitle: Text([?cityLabel(visitor.city, l10n), dateFormat.format(visitor.visitedAt.toLocal())].join(' · ')),
              onTap: () => context.push('/people/${visitor.id}'),
            ),
          if (page.items.isNotEmpty)
            LoadMoreFooter(hasMore: page.hasMore, error: page.loadMoreError, onLoadMore: ref.read(visitorsProvider.notifier).loadMore),
          if (summary.privateVisitors > 0) Text(l10n.insightsPrivateVisitors(summary.privateVisitors), style: text.bodyMedium),
        ],
      );
    });
  }
}

/// The numbers for one of the person's own posts, in a sheet over the post.
Future<void> showPostInsights(BuildContext context, String postId) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => _PostInsightsSheet(postId: postId),
    );

class _PostInsightsSheet extends ConsumerWidget {
  const _PostInsightsSheet({required this.postId});

  final String postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final number = NumberFormat.decimalPattern('en_IN');
    Widget figure(String label, int value) => SizedBox(
          width: 96,
          child: Column(children: [Text(number.format(value), style: text.headlineSmall), Text(label, style: text.bodySmall)]),
        );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.x4, 0, Spacing.x4, Spacing.x6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.postInsights, style: text.titleLarge),
            const SizedBox(height: Spacing.x4),
            switch (ref.watch(postInsightsProvider(postId))) {
              AsyncValue(:final value?) => Column(
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: Spacing.x2,
                      runSpacing: Spacing.x4,
                      children: [
                        figure(l10n.insightsViews, value.views),
                        figure(l10n.insightsReached, value.reached),
                        figure(l10n.insightsLikes, value.likes),
                        figure(l10n.insightsComments, value.comments),
                        figure(l10n.insightsShares, value.shares),
                        figure(l10n.insightsSaves, value.saves),
                      ],
                    ),
                    if (value.boostViews > 0) ...[
                      const SizedBox(height: Spacing.x4),
                      Text(l10n.insightsFromBoost(value.boostViews, value.boostReached), style: text.bodyMedium),
                    ],
                  ],
                ),
              AsyncValue(:final error?) => Text(friendlyErrorMessage(error, l10n)),
              _ => const SkeletonList(rows: 2),
            },
          ],
        ),
      ),
    );
  }
}
