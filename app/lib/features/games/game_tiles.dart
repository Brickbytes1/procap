import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

/// A game in the grid: its picture, name and status; tap to play.
class GameTile extends StatelessWidget {
  const GameTile({super.key, required this.name, required this.progress, required this.art, required this.status, required this.onTap});

  final String name;

  /// Rebuilds the tile when the game's progress changes.
  final Listenable progress;
  final Widget Function() art;
  final String Function() status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = ProcapColors.of(context);
    return Material(
      color: colors.tile,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.card + 1)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ListenableBuilder(
          listenable: progress,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 104, width: double.infinity, child: art()),
              Padding(
                padding: const EdgeInsets.fromLTRB(Spacing.x3, Spacing.x3, Spacing.x3, 0),
                child: Text(name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: colors.onTile)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Spacing.x3, 2, Spacing.x3, Spacing.x3),
                child: Text(status(), style: TextStyle(fontFamily: procapMono, fontSize: 11, color: colors.onTileMuted)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ComingSoonTile extends StatelessWidget {
  const ComingSoonTile({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomPaint(
      painter: _DashedBorder(color: theme.colorScheme.outlineVariant),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.x3, vertical: Spacing.x6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.upload_outlined, size: 32, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: Spacing.x2),
            Text(
              AppLocalizations.of(context).moreGamesSoon,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final outline = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(1), const Radius.circular(Radii.card + 1)));
    for (final metric in outline.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 10) {
        canvas.drawPath(metric.extractPath(start, start + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => oldDelegate.color != color;
}

