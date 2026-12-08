import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/level_config.dart';
import '../models/property.dart';
import '../painters/scene_painter.dart';
import '../theme.dart';
import 'common.dart';

enum TimeUpChoice { extend, retry, home }

Widget _panel({required Widget child, Color? border}) => Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF223B84), Color(0xFF14275E)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: border ?? Colors.white.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 30,
              offset: const Offset(0, 14)),
        ],
      ),
      child: child,
    );

// ───────────────────────────── WIN ─────────────────────────────

class WinDialog extends StatelessWidget {
  final LevelConfig config;
  final int stars;
  final int reward;
  final int streak;
  final bool timedOut;

  const WinDialog({
    super.key,
    required this.config,
    required this.stars,
    required this.reward,
    required this.streak,
    required this.timedOut,
  });

  @override
  Widget build(BuildContext context) {
    final bonus = (math.min(streak - 1, 5) * 10).clamp(0, 50);
    return Stack(
      children: [
        const Positioned.fill(child: Confetti()),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Material(
                color: Colors.transparent,
                child: _panel(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 2.4, end: 1),
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.bounceOut,
                        builder: (_, v, child) => Opacity(
                          opacity: (2.4 - v).clamp(0.0, 1.0),
                          child: Transform.rotate(
                              angle: -0.14, child: Transform.scale(scale: v, child: child)),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.ice, width: 2.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text('SOLD',
                              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 4, color: AppColors.ice)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          height: 120,
                          width: 190,
                          child: FittedBox(
                            fit: BoxFit.cover,
                            alignment: const Alignment(0, 0.3),
                            child: SizedBox(
                              width: kSceneW,
                              height: kSceneH,
                              child: CustomPaint(painter: ScenePainter(config.property)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(config.property.name,
                          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: AppColors.ink)),
                      Text('${config.property.city} · ${config.property.typeLabel}',
                          style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                      const SizedBox(height: 4),
                      Text('Sale price  ${formatMoney(config.price)}',
                          style: const TextStyle(fontFamily: monoFont, fontSize: 14, color: AppColors.mint)),
                      const SizedBox(height: 14),
                      StarRow(stars: stars, size: 46, animate: true),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.glass,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.glassBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CoinIcon(size: 30),
                            const SizedBox(width: 10),
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: reward.toDouble()),
                              duration: const Duration(milliseconds: 1100),
                              curve: Curves.easeOut,
                              builder: (_, v, _) => Text('+${v.round()}',
                                  style: const TextStyle(fontFamily: monoFont, fontSize: 26, color: AppColors.gold)),
                            ),
                            if (bonus > 0) ...[
                              const SizedBox(width: 12),
                              const Icon(Icons.local_fire_department_rounded, size: 17, color: Color(0xFFFFB27A)),
                              Text(' +$bonus%',
                                  style: const TextStyle(fontFamily: monoFont, fontSize: 13, color: Color(0xFFFFB27A))),
                            ],
                          ],
                        ),
                      ),
                      if (timedOut)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('Extra time used — capped at 1 star',
                              style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                        ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.local_fire_department_rounded, size: 22, color: Color(0xFFFFB27A)),
                          const SizedBox(width: 4),
                          Text(streak == 1 ? '1-day streak' : '$streak-day streak',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFFFFB27A))),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Come back tomorrow for level ${config.level + 1}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 14, color: AppColors.muted),
                      ),
                      const SizedBox(height: 18),
                      BigButton(
                        label: 'Back to map',
                        trailing: const Icon(Icons.map_outlined),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────────── TIME UP ─────────────────────────────

class TimeUpDialog extends StatelessWidget {
  final int coins;
  final int extraSeconds;
  final int cost;
  final int tilesLeft;

  const TimeUpDialog({
    super.key,
    required this.coins,
    required this.extraSeconds,
    required this.cost,
    required this.tilesLeft,
  });

  @override
  Widget build(BuildContext context) {
    final canAfford = coins >= cost;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Material(
            color: Colors.transparent,
            child: _panel(

              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.elasticOut,
                    builder: (_, v, child) => Transform.scale(scale: v, child: child),
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.coral.withValues(alpha: 0.14),
                        border: Border.all(color: AppColors.coral.withValues(alpha: 0.5), width: 1.5),
                      ),
                      child: const Icon(Icons.timer_off_outlined, size: 38, color: AppColors.coral),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text("Time's up",
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: AppColors.ink)),
                  const SizedBox(height: 6),
                  Text(
                    'The buyer is still waiting — only $tilesLeft ${tilesLeft == 1 ? 'tile' : 'tiles'} out of place.\nBuy more time or start over.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, height: 1.4, color: AppColors.muted),
                  ),
                  const SizedBox(height: 18),
                  BigButton(
                    label: '+${extraSeconds}s',
                    leading: const Icon(Icons.more_time_rounded),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      const CoinIcon(size: 24),
                      const SizedBox(width: 5),
                      Text('$cost',
                          style: const TextStyle(fontFamily: monoFont, fontSize: 16, color: AppColors.navy)),
                    ]),
                    onPressed:
                        canAfford ? () => Navigator.pop(context, TimeUpChoice.extend) : null,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    canAfford
                        ? 'You have $coins coins'
                        : 'Need ${cost - coins} more coins — win levels to earn them',
                    style: TextStyle(
                        fontSize: 12,
                        color: canAfford
                            ? AppColors.muted
                            : AppColors.coral),
                  ),
                  const SizedBox(height: 10),
                  BigButton(
                    label: 'Retry level',
                    gradient: AppColors.tealGradient,
                    shadowColor: Colors.black,
                    textColor: AppColors.ink,
                    leading: const Icon(Icons.refresh_rounded),
                    onPressed: () => Navigator.pop(context, TimeUpChoice.retry),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => Navigator.pop(context, TimeUpChoice.home),
                    child: Text('Back to map',
                        style: TextStyle(color: AppColors.muted)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
