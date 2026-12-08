import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'level_strip.dart';
import 'levels_repository.dart';

/// Every ordinary badge on the Levels screen: earned ones in navy, the rest faded with how to earn them. Level
/// badges are left out; the road above shows those.
class BadgeGrid extends StatelessWidget {
  const BadgeGrid({super.key, required this.earned});

  final List<EarnedBadge> earned;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    // Tiles three to a row that grow with their text, so large text sizes and Hindi still fit.
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: Spacing.x2,
        runSpacing: Spacing.x4,
        children: [
          for (final kind in BadgeKind.values.where((kind) => kind.level == null))
            Builder(builder: (context) {
              final mine = earned.where((badge) => badge.badge == kind).firstOrNull;
              final detail = switch (mine) {
                EarnedBadge(:final number?) => l10n.foundingMemberNumber(number),
                EarnedBadge() => null,
                null => l10n.badgeHowTo(kind.name),
              };
              return SizedBox(
                width: (constraints.maxWidth - 2 * Spacing.x2) / 3,
                child: Semantics(
                  container: true,
                  child: Column(
                    spacing: Spacing.x1,
                    children: [
                      BadgeMedal(kind: kind, earned: mine != null),
                      Text(l10n.badgeName(kind.name), textAlign: TextAlign.center, style: text.labelLarge),
                      if (mine == null) Text(l10n.badgeLocked, textAlign: TextAlign.center, style: text.labelSmall),
                      if (detail != null) Text(detail, textAlign: TextAlign.center, style: text.bodySmall),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

/// A badge's round medal: a bevelled disc in the badge's own colour with a white icon; a level badge
/// shows its number. Faded until earned.
class BadgeMedal extends StatelessWidget {
  const BadgeMedal({super.key, required this.kind, this.earned = true, this.size = 56});

  final BadgeKind kind;
  final bool earned;
  final double size;

  /// Each badge's icon and colour; the colour shows faintly until the badge is earned.
  static const _looks = {
    BadgeKind.foundingMember: (Icons.workspace_premium, procapAmber),
    BadgeKind.firstPost: (Icons.edit_note, procapMint),
    BadgeKind.likedPost: (Icons.favorite, procapPink),
    BadgeKind.streak7: (Icons.local_fire_department, procapCoral),
    BadgeKind.streak30: (Icons.whatshot, Color(0xFFE5484D)),
    BadgeKind.games10: (Icons.sports_esports, procapViolet),
  };

  @override
  Widget build(BuildContext context) {
    if (kind.level case final level?) return LevelBadge(level: level, size: size);
    final (icon, tint) = _looks[kind]!;
    if (!earned) return IconBubble(icon: icon, size: size, tint: tint);
    final deep = Color.lerp(tint, Colors.black, 0.35)!;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.08),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // A bevelled rim, bright where the light falls.
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(tint, Colors.white, 0.45)!, tint, deep]),
          boxShadow: [BoxShadow(color: deep.withValues(alpha: 0.45), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(center: const Alignment(-0.4, -0.5), colors: [tint, deep])),
          child: Icon(icon, size: size * 0.46, color: Colors.white),
        ),
      ),
    );
  }
}
