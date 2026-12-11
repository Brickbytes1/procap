import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'level_strip.dart';
import 'levels_repository.dart';

/// The level stories and community groups open at (Bronze), as the server's require_level_2 checks.
const storiesAndGroupsLevel = 2;

/// Gold unlocks boosting your own posts (PRD rank table).
const boostOwnPostsLevel = 4;

/// Before something that needs a level: true when the person has it; otherwise a sheet says what it takes and this
/// returns false. When the level cannot be read (offline), it lets them go on: the server decides anyway.
Future<bool> checkLevel(BuildContext context, WidgetRef ref, {int needed = storiesAndGroupsLevel}) async {
  final MyLevel mine;
  try {
    mine = await ref.read(levelsRepositoryProvider).myLevel();
  } catch (_) {
    return true;
  }
  if (mine.level >= needed) return true;
  if (!context.mounted) return false;
  await showModalBottomSheet<void>(context: context, showDragHandle: true, isScrollControlled: true, builder: (context) => _LevelLockSheet(mine: mine, needed: needed));
  return false;
}

class _LevelLockSheet extends StatelessWidget {
  const _LevelLockSheet({required this.mine, required this.needed});

  final MyLevel mine;
  final int needed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Spacing.x6, 0, Spacing.x6, Spacing.x6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: Spacing.x3,
          children: [
            LevelBadge(level: needed, size: 64),
            Text(l10n.levelLockTitle(l10n.levelName('$needed')), textAlign: TextAlign.center, style: text.titleLarge),
            Text(l10n.levelLockBody, textAlign: TextAlign.center),
            LinearProgressIndicator(value: mine.progress, minHeight: 8, borderRadius: BorderRadius.circular(4)),
            Text(nextLevelLine(l10n, mine), style: text.bodyMedium),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.emoji_events_outlined),
              label: Text(l10n.seeHowToEarn),
              onPressed: () {
                Navigator.of(context).pop();
                context.push('/profile/levels');
              },
            ),
          ],
        ),
      ),
    );
  }
}
