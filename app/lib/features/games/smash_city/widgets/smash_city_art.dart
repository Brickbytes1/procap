import 'package:flutter/material.dart';

import '../game/models.dart';
import '../theme.dart';
import 'ui.dart';

/// Smash City's picture for the Games tab: its little buildings on an indigo plot.
class SmashCityArt extends StatelessWidget {
  const SmashCityArt({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF223F8C), AppColors.navy]),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: FittedBox(
              alignment: Alignment.bottomCenter,
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final type in BuildingType.values.take(4))
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: BuildingIcon(type, size: 48)),
                    ],
                  ),
                  Container(width: 230, height: 12, decoration: BoxDecoration(color: AppColors.ice.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(8))),
                ],
              ),
            ),
          ),
        ),
      );
}
