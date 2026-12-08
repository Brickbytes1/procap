import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/load_more_footer.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import 'badge_grid.dart';
import 'level_hero.dart';
import 'level_path.dart';
import 'level_strip.dart';
import 'levels_repository.dart';

/// Levels, from your profile: where you stand, the road through the six levels, your badges, how to earn points and
/// every point you earned.
class LevelsScreen extends ConsumerWidget {
  const LevelsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final level = ref.watch(myLevelProvider);
    final history = ref.watch(pointsHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.levelsTitle)),
      body: RefreshIndicator(
        onRefresh: () {
          ref.invalidate(pointsHistoryProvider);
          ref.invalidate(myBadgesProvider);
          return ref.refresh(myLevelProvider.future).then((_) {}, onError: (_) {});
        },
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(Spacing.x4),
              sliver: SliverList.list(
                children: [
                  switch (level) {
                    AsyncValue(:final value?) => LevelHero(level: value),
                    AsyncValue(:final error?) => _Retry(error: error, onRetry: () => ref.invalidate(myLevelProvider)),
                    _ => const Skeleton(child: SkeletonBox(height: 300)),
                  },
                  const SizedBox(height: Spacing.x3),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: () => context.push('/profile/levels/leaderboard'),
                    icon: const Icon(Icons.leaderboard_outlined),
                    label: Text(l10n.cityLeaderboard),
                  ),
                  const SizedBox(height: Spacing.x6),
                  _Heading(l10n.allLevels, Icons.route_outlined, procapAmber),
                  LevelPath(level: level.value),
                  const SizedBox(height: Spacing.x6),
                  _Heading(l10n.badgesTitle, Icons.military_tech_outlined, procapViolet),
                  switch (ref.watch(myBadgesProvider)) {
                    AsyncValue(:final value?) => _Card(children: [BadgeGrid(earned: value)]),
                    AsyncValue(:final error?) => _Retry(error: error, onRetry: () => ref.invalidate(myBadgesProvider)),
                    _ => const Skeleton(child: SkeletonBox(height: 160)),
                  },
                  const SizedBox(height: Spacing.x6),
                  _Heading(l10n.howToEarn, Icons.emoji_events_outlined, procapCoral),
                  _Card(
                    children: [
                      _EarnRow(icon: Icons.edit_note, tint: procapAmber, text: l10n.earnByPosting),
                      _EarnRow(icon: Icons.favorite_border, tint: procapPink, text: l10n.earnByLikes),
                      _EarnRow(icon: Icons.sports_esports_outlined, tint: procapViolet, text: l10n.earnByGames),
                      _EarnRow(icon: Icons.local_fire_department_outlined, tint: procapCoral, text: l10n.earnByStreak),
                      _EarnRow(icon: Icons.group_add_outlined, tint: procapMint, text: l10n.earnByTeam),
                    ],
                  ),
                  const SizedBox(height: Spacing.x6),
                  _Heading(l10n.pointsHistory, Icons.history, procapMint),
                ],
              ),
            ),
            switch (history) {
              AsyncValue(:final value?) when value.items.isNotEmpty => SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
                  sliver: DecoratedSliver(
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(Radii.card),
                      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                    ),
                    sliver: SliverPadding(
                      padding: const EdgeInsets.symmetric(vertical: Spacing.x2),
                      sliver: SliverList.separated(
                        itemCount: value.items.length + 1,
                        separatorBuilder: (context, index) => index < value.items.length - 1 ? const Divider(height: 1, indent: 72) : const SizedBox.shrink(),
                        itemBuilder: (context, index) => index == value.items.length
                            ? LoadMoreFooter(hasMore: value.hasMore, error: value.loadMoreError, onLoadMore: ref.read(pointsHistoryProvider.notifier).loadMore)
                            : _HistoryRow(event: value.items[index]),
                      ),
                    ),
                  ),
                ),
              AsyncValue(hasValue: true) => SliverToBoxAdapter(child: _Note(l10n.noPointsYet)),
              AsyncValue(:final error?) => SliverToBoxAdapter(child: _Retry(error: error, onRetry: () => ref.invalidate(pointsHistoryProvider))),
              _ => const SliverToBoxAdapter(child: SkeletonList(rows: 3)),
            },
            const SliverPadding(padding: EdgeInsets.only(bottom: Spacing.x8)),
          ],
        ),
      ),
    );
  }
}

/// The gained-points pill: deep green with white by day, [procapMint] with near-black by night.
const _gainDay = Color(0xFF17805F);
const _onGainNight = Color(0xFF062A1E);

/// The icon and colour each kind of points shows in the history, as in How to earn.
const _sourceIcons = {
  PointSource.post: (Icons.edit_note, procapAmber),
  PointSource.postRemoved: (Icons.remove_circle_outline, procapLockedDay),
  PointSource.postLiked: (Icons.favorite_border, procapPink),
  PointSource.gameLevel: (Icons.sports_esports_outlined, procapViolet),
  PointSource.streakDay: (Icons.local_fire_department_outlined, procapCoral),
  PointSource.streakWeek: (Icons.whatshot, procapCoral),
  PointSource.teamMember: (Icons.group_add_outlined, procapMint),
};

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.event});

  final PointEvent event;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final colors = Theme.of(context).colorScheme;
    final gained = event.points > 0;
    final light = Theme.of(context).brightness == Brightness.light;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
      leading: IconBubble(icon: _sourceIcons[event.source]!.$1, tint: _sourceIcons[event.source]!.$2),
      title: Text(l10n.pointSource(event.source.name)),
      subtitle: Text(DateFormat.yMMMd(locale).add_jm().format(event.createdAt.toLocal())),
      // A pill, green for points gained and the error colour for points taken back.
      trailing: DecoratedBox(
        decoration: BoxDecoration(color: gained ? (light ? _gainDay : procapMint) : colors.errorContainer, borderRadius: BorderRadius.circular(99)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.x3, vertical: Spacing.x1),
          child: Text(
            gained ? '+${event.points}' : '${event.points}',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: gained ? (light ? Colors.white : _onGainNight) : colors.onErrorContainer, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class _EarnRow extends StatelessWidget {
  const _EarnRow({required this.icon, required this.tint, required this.text});

  final IconData icon;
  final Color tint;
  final String text;

  @override
  Widget build(BuildContext context) => ListTile(contentPadding: EdgeInsets.zero, leading: IconBubble(icon: icon, tint: tint), title: Text(text));
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.x4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, this.icon, this.tint);

  final String text;
  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: Spacing.x3),
        child: Row(
          spacing: Spacing.x2,
          children: [
            IconBubble(icon: icon, size: 32, tint: tint),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: Spacing.x6), child: Text(text, textAlign: TextAlign.center));
}

class _Retry extends StatelessWidget {
  const _Retry({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Text(friendlyErrorMessage(error, l10n), textAlign: TextAlign.center),
        TextButton(onPressed: onRetry, child: Text(l10n.tryAgain)),
      ],
    );
  }
}
