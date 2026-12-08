import 'package:flutter/material.dart';

import 'tower_view.dart';

/// Tower Sort's picture for the Games tab: a row of finished towers on the night sky.
class TowerSortArt extends StatelessWidget {
  const TowerSortArt({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1C3274), Color(0xFF0A1A40)]),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: FittedBox(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final colour in const [0, 1, 2, 3]) ...[
                      if (colour > 0) const SizedBox(width: 8),
                      TowerView(floors: List.filled(4, colour), capacity: 4, selected: false, width: 44, floorHeight: 22, onTap: () {}),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
