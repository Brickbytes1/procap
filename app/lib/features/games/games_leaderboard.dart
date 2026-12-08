import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../profile/profile_photo.dart';
import 'games_repository.dart';

/// You and the people you follow across every game: the top three as cards, and your own place below if you are further down.
class GamesLeaderboard extends ConsumerWidget {
  const GamesLeaderboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final myId = ref.watch(authServiceProvider).currentUserId;
    return switch (ref.watch(gamesLeaderboardProvider)) {
      AsyncValue(:final value?) when value.isEmpty => _Note(l10n.leaderboardEmpty),
      AsyncValue(:final value?) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var rank = 1; rank <= 3; rank++) ...[
                    if (rank > 1) const SizedBox(width: Spacing.x2 + 2),
                    Expanded(child: rank <= value.length ? _PlayerCard(rank: rank, player: value[rank - 1], isMe: value[rank - 1].id == myId) : const SizedBox()),
                  ],
                ],
              ),
            ),
            if (value.indexWhere((player) => player.id == myId) case final index when index >= 3)
              Padding(
                padding: const EdgeInsets.fromLTRB(Spacing.x6 - 2, Spacing.x3, Spacing.x6 - 2, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l10n.leaderboardYourPlace(index + 1, value[index].stars),
                    style: TextStyle(fontFamily: procapMono, fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
          ],
        ),
      AsyncValue(:final error?) => _Note(friendlyErrorMessage(error, l10n)),
      _ => const SkeletonList(rows: 1),
    };
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({required this.rank, required this.player, required this.isMe});

  final int rank;
  final LeaderboardPlayer player;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ProcapColors.of(context);
    return Semantics(
      container: true,
      child: Material(
        color: colors.tile,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.card + 1),
          side: isMe ? BorderSide(color: colors.onTile, width: 1.5) : BorderSide.none,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.x2, vertical: Spacing.x3),
          child: Column(
            children: [
              Text('#$rank', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700, color: colors.onTileMuted)),
              const SizedBox(height: Spacing.x1),
              ProfileAvatar(photoPath: player.photoPath, radius: 20),
              const SizedBox(height: Spacing.x1 + 2),
              Text(
                isMe ? l10n.you : player.fullName.split(' ').first,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: colors.onTile),
              ),
              Text(l10n.gameStars(player.stars), style: TextStyle(fontFamily: procapMono, fontSize: 11, color: colors.onTileMuted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.x6 - 2),
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}

