import 'dart:async';

import 'package:flutter/material.dart';

import '../../realty_rush/theme.dart';
import '../../realty_rush/widgets/common.dart' show BigButton;
import '../../daily_progress.dart';
import '../widgets/logo.dart';
import 'game_screen.dart';

/// Tower Sort's start: the logo, your streak and levels built, and one button: today's level, or come back tomorrow.
class TowerSortHome extends StatefulWidget {
  const TowerSortHome({super.key, required this.state, this.onExit});

  final DailyProgress state;

  /// Leaves the game, back to ProCap's Games tab.
  final VoidCallback? onExit;

  @override
  State<TowerSortHome> createState() => _TowerSortHomeState();
}

class _TowerSortHomeState extends State<TowerSortHome> {
  late final Timer _midnightCheck;

  @override
  void initState() {
    super.initState();
    // Opens the next level once the clock passes midnight, without leaving the screen.
    _midnightCheck = Timer.periodic(const Duration(minutes: 1), (_) => widget.state.dayChanged());
  }

  @override
  void dispose() {
    _midnightCheck.cancel();
    super.dispose();
  }

  void _play() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GameScreen(state: widget.state)));

  void _comeBackTomorrow() => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text("You've built today's towers. Come back tomorrow!")));

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.bgGradient),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: state,
            builder: (context, _) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: widget.onExit == null ? const SizedBox(height: 48) : _BackButton(onTap: widget.onExit!),
                  ),
                  const Spacer(),
                  const GameLogo(),
                  const SizedBox(height: 12),
                  const Text('Sort the floors. Build the towers.', style: TextStyle(color: AppColors.muted, fontSize: 15)),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(child: _Stat(icon: Icons.local_fire_department_rounded, value: '${state.streak}', label: 'Day streak')),
                      const SizedBox(width: 12),
                      Expanded(child: _Stat(icon: Icons.apartment_rounded, value: '${state.level - 1}', label: 'Levels built')),
                    ],
                  ),
                  const SizedBox(height: 20),
                  state.solvedToday
                      ? BigButton(
                          label: 'Come back tomorrow',
                          height: 60,
                          gradient: AppColors.tealGradient,
                          shadowColor: Colors.black,
                          textColor: AppColors.ink,
                          leading: const Icon(Icons.nights_stay_outlined),
                          onPressed: _comeBackTomorrow,
                        )
                      : BigButton(
                          label: 'Play level ${state.level}',
                          height: 60,
                          leading: const Icon(Icons.play_arrow_rounded),
                          onPressed: _play,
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

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.glass,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.gold, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.ink)),
                  Text(label.toUpperCase(), style: const TextStyle(fontFamily: monoFont, fontSize: 10.5, letterSpacing: 1.4, color: AppColors.muted)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: MaterialLocalizations.of(context).backButtonTooltip,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: AppColors.glass, shape: BoxShape.circle, border: Border.all(color: AppColors.glassBorder)),
            child: const Icon(Icons.arrow_back_rounded, color: AppColors.ink, size: 22),
          ),
        ),
      );
}
