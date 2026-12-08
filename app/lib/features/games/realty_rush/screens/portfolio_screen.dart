import 'package:flutter/material.dart';

import '../models/property.dart';
import '../painters/scene_painter.dart';
import '../state/game_state.dart';
import '../theme.dart';

/// Collection of every property the player has restored and sold.
class PortfolioScreen extends StatelessWidget {
  const PortfolioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final owned = <int>{};
    for (var l = 1; l < game.unlocked; l++) {
      if (game.starsFor(l) > 0) owned.add(Property.forLevel(l).id);
    }
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.bgGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.glass,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.glassBorder),
                        ),
                        child: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
                      ),
                    ),
                    const Expanded(
                      child: Center(
                        child: Text('My portfolio',
                            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.ink)),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 18),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const RadialGradient(
                    center: Alignment(-0.8, -1),
                    radius: 1.6,
                    colors: [Color(0xFF4A6AB8), Color(0xFF1A2E6A), Color(0xFF15255A)],
                    stops: [0, 0.55, 1],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.glassBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Total value',
                              style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                          Text(formatMoney(game.portfolioValue),
                              style: const TextStyle(fontFamily: monoFont, fontSize: 30, color: AppColors.ink)),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${owned.length}/${Property.all.length}',
                            style: const TextStyle(fontFamily: monoFont, fontSize: 22, color: AppColors.ink)),
                        const Text('properties',
                            style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 0.72,
                  ),
                  itemCount: Property.all.length,
                  itemBuilder: (_, i) =>
                      _PropertyCard(property: Property.all[i], owned: owned.contains(i)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PropertyCard extends StatelessWidget {
  final Property property;
  final bool owned;
  const _PropertyCard({required this.property, required this.owned});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: owned ? AppColors.ice.withValues(alpha: 0.5) : AppColors.glassBorder,
            width: 2),
      ),
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: kSceneW,
                      height: kSceneH,
                      child: owned
                          ? CustomPaint(painter: ScenePainter(property))
                          : ColorFiltered(
                              colorFilter: const ColorFilter.matrix(<double>[
                                0.2126, 0.7152, 0.0722, 0, 0, //
                                0.2126, 0.7152, 0.0722, 0, 0,
                                0.2126, 0.7152, 0.0722, 0, 0,
                                0, 0, 0, 1, 0,
                              ]),
                              child: CustomPaint(painter: ScenePainter(property)),
                            ),
                    ),
                  ),
                  if (!owned)
                    Container(
                      color: Colors.black.withValues(alpha: 0.6),
                      child: const Icon(Icons.lock_outline_rounded, size: 30, color: AppColors.muted),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(owned ? property.name : '???',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(height: 2),
                Text(owned ? '${property.city} • ${formatMoney(property.price)}' : 'Locked',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        color: owned ? AppColors.mint : Colors.white38,
                        fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
