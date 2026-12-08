import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'realty_rush/theme.dart';

/// A game inside ProCap: the games' own dark indigo theme and navigator, so a game keeps its look whatever ProCap's
/// light or dark mode is. [home] gets a callback that leaves the game, back to the Games tab.
class GameFrame extends StatefulWidget {
  const GameFrame({super.key, required this.home});

  final Widget Function(VoidCallback exit) home;

  @override
  State<GameFrame> createState() => _GameFrameState();
}

class _GameFrameState extends State<GameFrame> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: buildTheme(),
        child: MediaQuery(
          data: media.copyWith(textScaler: media.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.2)),
          child: ColoredBox(
            color: AppColors.navy,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                // System back closes the game's inner screens first, then leaves the game.
                child: NavigatorPopHandler(
                  onPopWithResult: (_) => _navigator.currentState?.maybePop(),
                  child: ScaffoldMessenger(
                    child: Navigator(
                      key: _navigator,
                      onGenerateRoute: (_) => MaterialPageRoute<void>(
                        builder: (_) => widget.home(() => Navigator.of(this.context).pop()),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
