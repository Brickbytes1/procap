import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/load_more_footer.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../profile/profile_photo.dart';
import '../profile/profile_providers.dart';
import 'question.dart';
import 'questions_providers.dart';

/// The Feed's Q&A pill: an "Ask" bar, Top / New / Unsolved, topic chips, then the questions.
class QaView extends ConsumerStatefulWidget {
  const QaView({super.key});

  @override
  ConsumerState<QaView> createState() => _QaViewState();
}

class _QaViewState extends ConsumerState<QaView> {
  QaSort _sort = QaSort.top;
  QaTopic? _topic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final query = (sort: _sort, topic: _topic);
    final provider = questionsProvider(query);
    final photoPath = ref.watch(myProfileProvider).value?.photoPath;
    final header = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(
          Spacing.x4,
          Spacing.x3,
          Spacing.x4,
          0,
        ),
        child: Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.card),
            onTap: () => context.push('/home/questions/new'),
            child: Padding(
              padding: const EdgeInsets.all(Spacing.x3),
              child: Row(
                children: [
                  ProfileAvatar(photoPath: photoPath, radius: 18),
                  const SizedBox(width: Spacing.x3),
                  Expanded(
                    child: Text(
                      l10n.askQuestion,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(l10n.ask, style: theme.textTheme.labelLarge),
                ],
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          Spacing.x4,
          Spacing.x3,
          Spacing.x4,
          0,
        ),
        child: SegmentedButton<QaSort>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: QaSort.top, label: Text(l10n.sortTop)),
            ButtonSegment(value: QaSort.newest, label: Text(l10n.sortNew)),
            ButtonSegment(
              value: QaSort.unsolved,
              label: Text(l10n.sortUnsolved),
            ),
          ],
          selected: {_sort},
          onSelectionChanged: (selection) =>
              setState(() => _sort = selection.first),
        ),
      ),
      SizedBox(
        height: 56,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
          children: [
            for (final topic in [null, ...QaTopic.values])
              Padding(
                padding: const EdgeInsets.only(right: Spacing.x2),
                child: Center(
                  child: ChoiceChip(
                    label: Text(topic?.label(l10n) ?? l10n.all),
                    selected: _topic == topic,
                    onSelected: (_) => setState(() => _topic = topic),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];

    final questions = ref.watch(provider);
    return RefreshIndicator(
      onRefresh: () =>
          ref.refresh(provider.future).then((_) {}, onError: (_) {}),
      child: switch (questions) {
        AsyncValue(:final value?) => ListView.builder(
          padding: const EdgeInsets.only(bottom: 120),
          itemCount:
              header.length +
              (value.items.isEmpty ? 1 : value.items.length + 1),
          itemBuilder: (context, index) {
            if (index < header.length) return header[index];
            final i = index - header.length;
            if (value.items.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(Spacing.x6),
                child: Text(
                  l10n.qaEmpty,
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              );
            }
            if (i < value.items.length) return QuestionTile(question: value.items[i], query: query);
            return LoadMoreFooter(
              hasMore: value.hasMore,
              error: value.loadMoreError,
              onLoadMore: ref.read(provider.notifier).loadMore,
            );
          },
        ),
        AsyncValue(:final error?) => ListView(
          children: [
            ...header,
            Padding(
              padding: const EdgeInsets.all(Spacing.x6),
              child: Text(
                friendlyErrorMessage(error, l10n),
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(provider),
              child: Text(l10n.tryAgain),
            ),
          ],
        ),
        _ => ListView(children: [...header, const SkeletonList(rows: 4)]),
      },
    );
  }
}

/// One question in the list: topic, title, who asked, answers, solved, and an upvote button.
class QuestionTile extends ConsumerWidget {
  const QuestionTile({super.key, required this.question, required this.query});

  final Question question;
  final QaQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.x4, Spacing.x3, Spacing.x4, 0),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.card),
          onTap: () => context.push('/home/questions/${question.id}'),
          child: Padding(
            padding: const EdgeInsets.all(Spacing.x4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${l10n.question} · ${question.topic.label(l10n)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: Spacing.x1),
                      Text(question.title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: Spacing.x2),
                      Wrap(
                        spacing: Spacing.x3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            question.authorName,
                            style: theme.textTheme.bodySmall,
                          ),
                          Text(
                            l10n.answerCount(question.answerCount),
                            style: theme.textTheme.bodySmall,
                          ),
                          if (question.isSolved)
                            Chip(
                              avatar: const Icon(Icons.check_circle, size: 16),
                              label: Text(l10n.solved),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                UpvoteButton(
                  count: question.upvoteCount,
                  upvoted: question.upvotedByMe,
                  onPressed: () => ref
                      .read(questionsProvider(query).notifier)
                      .toggleUpvote(question)
                      .catchError((Object error) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(friendlyErrorMessage(error, l10n)),
                            ),
                          );
                        }
                      }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An arrow with the count under it, lit when the reader has upvoted.
class UpvoteButton extends StatelessWidget {
  const UpvoteButton({
    super.key,
    required this.count,
    required this.upvoted,
    required this.onPressed,
  });

  final int count;
  final bool upvoted;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = upvoted
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Column(
      children: [
        IconButton(
          tooltip: AppLocalizations.of(context).upvote,
          isSelected: upvoted,
          icon: Icon(Icons.arrow_upward_rounded, color: color),
          selectedIcon: Icon(
            Icons.arrow_upward_rounded,
            color: color,
            weight: 700,
          ),
          onPressed: onPressed,
        ),
        Text(
          '$count',
          style: theme.textTheme.labelMedium?.copyWith(color: color),
        ),
      ],
    );
  }
}
