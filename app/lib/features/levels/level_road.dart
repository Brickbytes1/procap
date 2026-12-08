import 'package:flutter/material.dart';

/// A survey sheet's faint grid of plots behind the road.
class SurveyGrid extends CustomPainter {
  const SurveyGrid(this.line);

  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    const step = 28.0;
    final fine = Paint()
      ..color = line.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    final bold = Paint()
      ..color = line.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    for (var index = 1; index * step < size.width; index++) {
      canvas.drawLine(Offset(index * step, 0), Offset(index * step, size.height), index % 4 == 0 ? bold : fine);
    }
    for (var index = 1; index * step < size.height; index++) {
      canvas.drawLine(Offset(0, index * step), Offset(size.width, index * step), index % 4 == 0 ? bold : fine);
    }
  }

  @override
  bool shouldRepaint(SurveyGrid old) => old.line != line;
}

/// A thick road through the stops in S-bends, with white dashes down the middle where it is travelled.
class RoadPainter extends CustomPainter {
  RoadPainter({required this.centres, required this.travelled, required this.done, required this.ahead, required this.shoulder});

  final List<Offset> centres;

  /// How many stretches between stops are travelled, e.g. 2.4 is two whole stretches and 40% of the third.
  final double travelled;

  /// The travelled road's colours, top to bottom.
  final List<Color> done;
  final Color ahead;

  /// The map's colour, as a verge either side of the road so it stands clear of the grid.
  final Color shoulder;

  @override
  void paint(Canvas canvas, Size size) {
    final stretches = [
      for (var index = 0; index + 1 < centres.length; index++)
        Path()
          ..moveTo(centres[index].dx, centres[index].dy)
          ..cubicTo(centres[index].dx, centres[index].dy + 80, centres[index + 1].dx, centres[index + 1].dy - 80, centres[index + 1].dx, centres[index + 1].dy),
    ];
    final road = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    final dashes = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.85);

    final travelledRoad = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: done).createShader(Offset.zero & size);
    final verge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 28
      ..strokeCap = StrokeCap.round
      ..color = shoulder;
    for (final stretch in stretches) {
      canvas.drawPath(stretch, verge);
    }
    for (final (index, stretch) in stretches.indexed) {
      canvas.drawPath(stretch, road..color = ahead);
      final share = (travelled - index).clamp(0.0, 1.0);
      if (share == 0) continue;
      final metric = stretch.computeMetrics().first;
      final travelledPart = metric.extractPath(0, metric.length * share);
      canvas.drawPath(travelledPart, travelledRoad);
      for (var start = 12.0; start < metric.length * share - 12; start += 22) {
        canvas.drawPath(metric.extractPath(start, start + 10), dashes);
      }
    }
  }

  @override
  bool shouldRepaint(RoadPainter old) => old.travelled != travelled || old.ahead != ahead || old.shoulder != shoulder || old.done.first != done.first || old.done.last != done.last || old.centres.length != centres.length || old.centres.first != centres.first || old.centres.last != centres.last;
}
