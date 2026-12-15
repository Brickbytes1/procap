import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import 'insights_repository.dart';
import 'insights_sections.dart';

final insightsSummaryProvider = FutureProvider.autoDispose.family<InsightsSummary, int>(
  (ref, days) => ref.read(insightsRepositoryProvider).summary(days),
);
final insightsTrendProvider = FutureProvider.autoDispose.family<List<InsightsDay>, int>(
  (ref, days) => ref.read(insightsRepositoryProvider).trend(days),
);

/// Which tile the trend bars follow.
enum InsightsTile { visits, reached, engagement, followers }

/// The person's own insights: how many people saw them and their posts, over 7, 30 or 90 days.
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  int _days = insightPeriods.first;
  InsightsTile _tile = InsightsTile.visits;

  Future<void> _refresh() async {
    ref
      ..invalidate(insightsSummaryProvider(_days))
      ..invalidate(insightsTrendProvider(_days))
      ..invalidate(topPostsProvider(_days))
      ..invalidate(audienceProvider(_days))
      ..invalidate(visitorsProvider);
    await ref.read(insightsSummaryProvider(_days).future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.insights)),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(Spacing.x4),
          children: [
            Wrap(
              spacing: Spacing.x2,
              children: [
                for (final days in insightPeriods)
                  ChoiceChip(label: Text(l10n.insightsDays(days)), selected: days == _days, onSelected: (_) => setState(() => _days = days)),
              ],
            ),
            const SizedBox(height: Spacing.x4),
            switch (ref.watch(insightsSummaryProvider(_days))) {
              AsyncValue(:final value?) => _Summary(
                  summary: value,
                  days: _days,
                  tile: _tile,
                  onTile: (tile) => setState(() => _tile = tile),
                ),
              AsyncValue(:final error?) => Column(
                  children: [
                    Text(friendlyErrorMessage(error, l10n), textAlign: TextAlign.center),
                    TextButton(onPressed: _refresh, child: Text(l10n.tryAgain)),
                  ],
                ),
              _ => const Skeleton(child: SkeletonBox(height: 220)),
            },
          ],
        ),
      ),
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary({required this.summary, required this.days, required this.tile, required this.onTile});

  final InsightsSummary summary;
  final int days;
  final InsightsTile tile;
  final ValueChanged<InsightsTile> onTile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final number = NumberFormat.decimalPattern('en_IN');
    String change(int now, int before) {
      if (now == before) return l10n.insightsSame(days);
      if (before <= 0) return l10n.insightsUp(100, days);
      final percent = ((now - before).abs() * 100 / before.abs()).round();
      return now > before ? l10n.insightsUp(percent, days) : l10n.insightsDown(percent, days);
    }

    Widget tileCard(InsightsTile which, String label, String value, String note) => Expanded(
          child: Card(
            margin: const EdgeInsets.all(Spacing.x1),
            shape: which == tile
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Radii.card),
                    side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                  )
                : null,
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.card),
              onTap: () => onTile(which),
              child: Semantics(
                selected: which == tile,
                button: true,
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.x3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value, style: text.headlineSmall),
                      Text(label, style: text.bodyMedium),
                      const SizedBox(height: Spacing.x1),
                      Text(note, style: text.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

    final trend = ref.watch(insightsTrendProvider(days)).value ?? const [];
    int dayValue(InsightsDay day) => switch (tile) {
          InsightsTile.visits => day.profileVisits,
          InsightsTile.reached => day.postViews,
          InsightsTile.engagement => day.engagement,
          InsightsTile.followers => day.followersNet,
        };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            tileCard(InsightsTile.visits, l10n.insightsProfileVisits, number.format(summary.profileVisits),
                change(summary.profileVisits, summary.previousProfileVisits)),
            tileCard(InsightsTile.reached, l10n.insightsReached,
                summary.reached == null ? '–' : number.format(summary.reached),
                summary.reached == null ? l10n.insightsReachSoon : change(summary.postViews, summary.previousPostViews)),
          ],
        ),
        Row(
          children: [
            tileCard(InsightsTile.engagement, l10n.insightsEngagement, number.format(summary.engagement),
                change(summary.engagement, summary.previousEngagement)),
            tileCard(InsightsTile.followers, l10n.insightsFollowers, number.format(summary.followersNet),
                change(summary.followersNet, summary.previousFollowersNet)),
          ],
        ),
        const SizedBox(height: Spacing.x4),
        Text(tile == InsightsTile.reached ? l10n.insightsViewsPerDay : l10n.insightsPerDay, style: text.titleSmall),
        const SizedBox(height: Spacing.x2),
        TrendBars(values: [for (final day in trend) dayValue(day)]),
        const SizedBox(height: Spacing.x6),
        TopPostsSection(days: days),
        const SizedBox(height: Spacing.x6),
        AudienceSection(days: days),
        const SizedBox(height: Spacing.x6),
        VisitorsSection(summary: summary),
      ],
    );
  }
}

/// One bar per day, as tall as that day's number compared with the highest day. Days below zero (more followers lost
/// than gained) show no bar.
class TrendBars extends StatelessWidget {
  const TrendBars({super.key, required this.values});

  final List<int> values;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final highest = values.fold(1, (a, b) => b > a ? b : a);
    return ExcludeSemantics(
      child: SizedBox(
        height: 72,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final value in values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: FractionallySizedBox(
                    heightFactor: value <= 0 ? 0.02 : value / highest,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: value <= 0 ? colors.outlineVariant : colors.primary,
                        borderRadius: BorderRadius.circular(Radii.inner / 2),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
