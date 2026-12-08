import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../l10n/app_localizations.dart';
import 'level_path.dart';
import 'levels_repository.dart';

/// Your level on your profile, under the card: its name, how far to the next one and your streak. Opens Levels.
class LevelStrip extends ConsumerWidget {
  const LevelStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return switch (ref.watch(myLevelProvider)) {
      AsyncValue(:final value?) => NavyPanel(
          onTap: () => context.push('/profile/levels'),
          padding: const EdgeInsets.all(Spacing.x3),
          child: Row(
            spacing: Spacing.x3,
            children: [
              LevelBadge(level: value.level),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Spacing.x1,
                  children: [
                    Text('${l10n.levelNumber(value.level)} · ${l10n.levelName('${value.level}')}',
                        style: theme.textTheme.titleSmall?.copyWith(color: Colors.white)),
                    NavyProgress(value: value.progress, height: 6),
                    Text(nextLevelLine(l10n, value), style: theme.textTheme.bodySmall?.copyWith(color: procapCardHeadline)),
                  ],
                ),
              ),
              if (value.streakDays > 0) StreakChip(days: value.streakDays, onNavy: true),
              const Icon(Icons.chevron_right, color: procapIce),
            ],
          ),
        ),
      AsyncValue(:final error?) => TextButton(
          onPressed: () => ref.invalidate(myLevelProvider),
          child: Text('${friendlyErrorMessage(error, l10n)} ${l10n.tryAgain}'),
        ),
      _ => const Skeleton(child: SkeletonBox(height: 72)),
    };
  }
}

/// "120 points to Silver", or that the top is reached.
String nextLevelLine(AppLocalizations l10n, MyLevel level) => switch (level.nextMin) {
      final next? => l10n.pointsToNext(next - level.points, l10n.levelName('${level.level + 1}')),
      null => l10n.topLevelReached,
    };

/// The level's medal: a bevelled disc in the level's metal, lit from the top left, with its number or [icon].
/// A [locked] medal is plain grey, for a level not reached yet.
class LevelBadge extends StatelessWidget {
  const LevelBadge({super.key, required this.level, this.size = 44, this.icon, this.locked = false});

  final int level;
  final double size;
  final IconData? icon;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final metal = locked ? (Theme.of(context).brightness == Brightness.light ? procapLockedDay : procapLockedNight) : levelColors[level - 1];
    final light = Color.lerp(metal, Colors.white, locked ? 0.55 : 0.5)!;
    final dark = Color.lerp(metal, Colors.black, 0.3)!;
    final mark = locked ? colors.surface : Colors.white;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.09),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // The rim, bright where the light falls and dark opposite, so the face sits inside it.
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [light, metal, dark]),
          boxShadow: locked ? null : [BoxShadow(color: dark.withValues(alpha: 0.45), blurRadius: size / 5, offset: Offset(0, size / 12))],
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(center: const Alignment(-0.35, -0.45), radius: 0.95, colors: [Color.lerp(metal, Colors.white, 0.18)!, metal, dark]),
            border: Border.all(color: dark.withValues(alpha: 0.6), width: size / 40),
          ),
          child: Center(
            child: icon == null
                ? Text('$level', style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w800, color: mark, shadows: [Shadow(color: dark, offset: Offset(0, size / 40), blurRadius: 2)]))
                : Icon(icon, size: size * 0.42, color: mark, shadows: [Shadow(color: dark, offset: Offset(0, size / 40), blurRadius: 2)]),
          ),
        ),
      ),
    );
  }
}

/// A flame with the streak's days, read out as "3-day streak".
class StreakChip extends StatelessWidget {
  const StreakChip({super.key, required this.days, this.onNavy = false});

  final int days;

  /// On a [NavyPanel]: light indigo flame and white figure.
  final bool onNavy;

  @override
  Widget build(BuildContext context) => Semantics(
        label: AppLocalizations.of(context).streakDays(days),
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_fire_department, color: onNavy ? procapCoral : Theme.of(context).colorScheme.primary, size: 20),
            Text('$days', style: Theme.of(context).textTheme.titleSmall?.copyWith(color: onNavy ? Colors.white : null)),
          ],
        ),
      );
}

/// The profile credential card's navy, glowing from its top corner, for the levels' own cards.
/// Text on it is white or [procapCardHeadline]. Tappable when [onTap] is set.
class NavyPanel extends StatelessWidget {
  const NavyPanel({super.key, required this.child, this.padding = const EdgeInsets.all(Spacing.x4), this.onTap});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  static const _radius = BorderRadius.all(Radius.circular(Radii.card));

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          borderRadius: _radius,
          gradient: RadialGradient(
            center: Alignment(-0.7, -1),
            radius: 1.6,
            colors: [procapNavyGlow, procapNavy, Color(0xFF15255A)],
            stops: [0, 0.55, 1],
          ),
          boxShadow: [BoxShadow(color: Color(0x730A1A40), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8)],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

/// A progress bar for a [NavyPanel]: gold on a faint track.
class NavyProgress extends StatelessWidget {
  const NavyProgress({super.key, required this.value, this.height = 10});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
        value: value,
        minHeight: height,
        color: procapAmber,
        backgroundColor: const Color(0x33FFFFFF),
        borderRadius: BorderRadius.circular(height / 2),
      );
}

/// An icon in a soft circle, for list rows and headings: indigo, or tinted with [tint].
class IconBubble extends StatelessWidget {
  const IconBubble({super.key, required this.icon, this.size = 40, this.tint});

  final IconData icon;
  final double size;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final light = Theme.of(context).brightness == Brightness.light;
    // A tinted icon is darkened by day so it keeps its contrast on the pale circle.
    final iconColour = switch (tint) { final tint? => light ? Color.lerp(tint, Colors.black, 0.3)! : tint, null => colors.primary };
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: tint?.withValues(alpha: light ? 0.18 : 0.2) ?? colors.primaryContainer),
        child: Icon(icon, size: size * 0.52, color: iconColour),
      ),
    );
  }
}
