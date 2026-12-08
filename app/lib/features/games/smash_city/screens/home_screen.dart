import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio.dart';
import '../game/models.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import '../../daily_progress.dart';
import 'game_screen.dart';

/// Smash City's start: the title, your streak and levels done, and one button: today's level, or come back tomorrow.
class SmashCityHome extends StatefulWidget {
  const SmashCityHome({super.key, required this.progress, this.onExit});

  final DailyProgress progress;

  /// Leaves the game, back to ProCap's Games tab.
  final VoidCallback? onExit;

  @override
  State<SmashCityHome> createState() => _SmashCityHomeState();
}

class _SmashCityHomeState extends State<SmashCityHome> with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  late final Timer _midnightCheck;

  @override
  void initState() {
    super.initState();
    Sfx.instance.init().then((_) => mounted ? setState(() {}) : null);
    // Opens the next level once the clock passes midnight, without leaving the screen.
    _midnightCheck = Timer.periodic(const Duration(minutes: 1), (_) => widget.progress.dayChanged());
  }

  @override
  void dispose() {
    _bob.dispose();
    _midnightCheck.cancel();
    super.dispose();
  }

  void _play() {
    Sfx.instance.play('click');
    Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, _, _) => GameScreen(progress: widget.progress),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  void _comeBackTomorrow() {
    Sfx.instance.play('click');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text("You've smashed today's level. Come back tomorrow!")));
  }

  /// Play today's level, or come back tomorrow once it is done.
  Widget _mainButton(double s, {required double width, required double height, required double fontSize}) => SizedBox(
        width: width,
        child: widget.progress.solvedToday
            ? ClayButton(label: 'COME BACK TOMORROW', icon: Icons.nights_stay_rounded, secondary: true, height: height, fontSize: fontSize * 0.55, onTap: _comeBackTomorrow)
            : ClayButton(label: 'PLAY LEVEL ${widget.progress.level}', icon: Icons.play_arrow_rounded, height: height, fontSize: fontSize * 0.62, onTap: _play),
      );

  /// Your streak and how many levels you have done.
  Widget _stats(double s) {
    Widget stat(IconData icon, Color colour, String value, String label) => Expanded(
          child: SoftPanel(
            radius: 20 * s,
            padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 10 * s),
            child: Row(
              children: [
                Icon(icon, color: colour, size: 26 * s),
                SizedBox(width: 8 * s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value, style: AppText.style(22 * s, color: AppColors.ink, weight: 700)),
                      Text(label.toUpperCase(), style: AppText.caption(10.5 * s)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    return Row(
      children: [
        stat(Icons.local_fire_department_rounded, AppColors.gold, '${widget.progress.streak}', 'Day streak'),
        SizedBox(width: 10 * s),
        stat(Icons.location_city_rounded, AppColors.ice, '${widget.progress.level - 1}', 'Levels done'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SoftBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: widget.progress,
            builder: (context, _) => LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth > 820 && c.maxWidth > c.maxHeight * 1.2;
            final s = (math.min(c.maxWidth, c.maxHeight * (wide ? 1.4 : 0.8)) / 480).clamp(0.7, 1.6);
            return Stack(
              children: [
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: wide ? 980 : 500 * s.clamp(1.0, 1.4)),
                      child: wide ? _wide(s) : _narrow(s),
                    ),
                  ),
                ),
                if (widget.onExit case final onExit?)
                  Positioned(
                    left: 14,
                    top: 10,
                    child: Semantics(
                      button: true,
                      label: MaterialLocalizations.of(context).backButtonTooltip,
                      child: RoundIconButton(icon: Icons.arrow_back_rounded, onTap: onExit),
                    ),
                  ),
                Positioned(
                  right: 14,
                  top: 10,
                  child: RoundIconButton(
                    icon: Sfx.instance.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    onTap: () async {
                      await Sfx.instance.setMuted(!Sfx.instance.muted);
                      Sfx.instance.play('click');
                      setState(() {});
                    },
                  ),
                ),
              ],
            );
            }),
          ),
        ),
      ),
    );
  }

  Widget _narrow(double s) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _title(s),
          SizedBox(height: 16 * s),
          _skylineRow(s),
          SizedBox(height: 20 * s),
          _stats(s),
          SizedBox(height: 16 * s),
          _mainButton(s, width: 340 * s, height: 66 * s, fontSize: 30 * s),
          SizedBox(height: 22 * s),
          _legend(s),
        ],
      );

  Widget _wide(double s) => Row(
        children: [
          Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [_title(s), SizedBox(height: 20 * s), _skylineRow(s)])),
          const SizedBox(width: 40),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _stats(s),
                SizedBox(height: 16 * s),
                _mainButton(s, width: 360 * s, height: 70 * s, fontSize: 32 * s),
                SizedBox(height: 28 * s),
                _legend(s),
              ],
            ),
          ),
        ],
      );

  Widget _title(double s) {
    final size = 84 * s;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 4 * s),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: AppColors.glass, border: Border.all(color: AppColors.glassBorder)),
          child: Text('A COZY DEMOLITION GAME', style: AppText.caption(11 * s, spacing: 2)),
        ),
        SizedBox(height: 6 * s),
        AnimatedBuilder(
          animation: _bob,
          builder: (_, child) => Transform.translate(offset: Offset(0, math.sin(_bob.value * math.pi * 2) * 3 * s), child: child),
          child: SoftText('Smash', size: size, color: AppColors.ink, weight: 800, spacing: -1),
        ),
        Transform.translate(
          offset: Offset(0, -size * 0.12),
          child: AnimatedBuilder(
            animation: _bob,
            builder: (_, child) => Transform.translate(offset: Offset(0, -math.sin(_bob.value * math.pi * 2) * 3 * s), child: child),
            child: SoftText('City', size: size, color: AppColors.ice, weight: 800, spacing: -1),
          ),
        ),
      ],
    );
  }

  Widget _skylineRow(double s) {
    final types = BuildingType.values;
    final size = 56 * s;
    return SizedBox(
      height: size * 1.6,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomCenter,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 14 * s,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2B4A9C), Color(0xFF1A2E6A)]),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _bob,
              builder: (_, _) => Padding(
                padding: EdgeInsets.only(bottom: 8 * s, left: 10 * s, right: 10 * s),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < types.length; i++)
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4 * s),
                        child: Transform.translate(
                          offset: Offset(0, -math.max(0.0, math.sin(_bob.value * math.pi * 4 - i * 0.9)) * 11 * s),
                          child: BuildingIcon(types[i], size: size),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(double s) {
    Widget item(Widget icon, String title, String sub) => Expanded(
          child: Column(
            children: [
              SizedBox(height: 52 * s, child: FittedBox(child: icon)),
              SizedBox(height: 4 * s),
              Text(title, style: AppText.style(14 * s, color: AppColors.ink, weight: 700)),
              Text(sub, textAlign: TextAlign.center, style: AppText.style(11.5 * s, color: AppColors.inkSoft, weight: 500, height: 1.2)),
            ],
          ),
        );
    return SoftPanel(
      radius: 26 * s,
      padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 14 * s),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('TAP THE BUILDINGS AS THEY POP UP', style: AppText.caption(11 * s)),
          SizedBox(height: 10 * s),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              item(ItemIcon(IconKind.bomb, size: 52 * s), 'Bombs', 'Some wear a\ndisguise. Game over!'),
              item(ItemIcon(IconKind.golden, type: BuildingType.tower, size: 52 * s), 'Golden', 'Worth 3\nsmashes'),
              item(ItemIcon(IconKind.clock, size: 52 * s), 'Clocks', 'Add 4 extra\nseconds'),
            ],
          ),
        ],
      ),
    );
  }
}
