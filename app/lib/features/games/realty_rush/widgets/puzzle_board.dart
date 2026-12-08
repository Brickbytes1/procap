import 'package:flutter/material.dart';

import '../models/property.dart';
import '../painters/jigsaw.dart';
import '../painters/scene_painter.dart';
import '../state/puzzle_controller.dart';

/// The interactive jigsaw. Pieces have interlocking knobs and sockets, glide
/// between slots, and become fixed ("locked") once they sit in the right spot.
class PuzzleBoard extends StatelessWidget {
  final PuzzleController controller;
  final double width;
  const PuzzleBoard({super.key, required this.controller, required this.width});

  @override
  Widget build(BuildContext context) {
    final cfg = controller.config;
    final height = width / kSceneAspect;
    final tw = width / cfg.cols, th = height / cfg.rows;
    final pad = JigsawShape.overhang * (tw > th ? tw : th);
    final playing = controller.status == GameStatus.playing;

    // Loose pieces are drawn on top of locked ones; the selected one on top.
    final ids = List<int>.generate(cfg.cells, (i) => i);
    int rank(int id) {
      final slot = controller.slots.indexOf(id);
      if (controller.isCorrect(slot)) return 0;
      return controller.selected == slot ? 2 : 1;
    }

    ids.sort((a, b) => rank(a).compareTo(rank(b)));

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // faint "puzzle mat" showing where the picture will form
          Positioned.fill(
            child: Opacity(
              opacity: 0.13,
              child: CustomPaint(painter: ScenePainter(cfg.property)),
            ),
          ),
          for (final id in ids) _piece(id, tw, th, pad, playing),
        ],
      ),
    );
  }

  Widget _piece(int id, double tw, double th, double pad, bool playing) {
    final cfg = controller.config;
    final slot = controller.slots.indexOf(id);
    final locked = controller.isCorrect(slot);
    final left = (slot % cfg.cols) * tw;
    final top = (slot ~/ cfg.cols) * th;

    Widget visual({bool lifted = false, bool selected = false}) => _Piece(
          property: cfg.property,
          shape: controller.shape,
          id: id,
          cols: cfg.cols,
          width: tw,
          height: th,
          pad: pad,
          selected: selected,
          locked: locked,
          lifted: lifted,
        );

    final normal = visual(selected: controller.selected == slot);

    return AnimatedPositioned(
      key: ValueKey(id),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      left: left,
      top: top,
      width: tw,
      height: th,
      child: DragTarget<int>(
        onWillAcceptWithDetails: (d) => playing && !locked && d.data != slot,
        onAcceptWithDetails: (d) => controller.swap(d.data, slot),
        builder: (context, candidates, _) {
          final hovered = candidates.isNotEmpty;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => controller.tap(slot),
            child: Draggable<int>(
              data: slot,
              maxSimultaneousDrags: playing && !locked ? 1 : 0,
              onDragStarted: controller.clearSelection,
              feedback: Material(
                color: Colors.transparent,
                child: Transform.scale(scale: 1.08, child: visual(lifted: true, selected: true)),
              ),
              childWhenDragging: Opacity(opacity: 0.22, child: normal),
              child: AnimatedScale(
                scale: hovered ? 0.94 : 1,
                duration: const Duration(milliseconds: 120),
                child: normal,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A cell-sized box that paints a jigsaw piece which may overflow its edges
/// (the knobs). Only the cell area itself receives touches.
class _Piece extends StatelessWidget {
  final Property property;
  final JigsawShape shape;
  final int id, cols;
  final double width, height, pad;
  final bool selected, locked, lifted;

  const _Piece({
    required this.property,
    required this.shape,
    required this.id,
    required this.cols,
    required this.width,
    required this.height,
    required this.pad,
    required this.selected,
    required this.locked,
    required this.lifted,
  });

  @override
  Widget build(BuildContext context) {
    final w = width + 2 * pad, h = height + 2 * pad;
    return SizedBox(
      width: width,
      height: height,
      child: OverflowBox(
        alignment: Alignment.center,
        minWidth: w,
        maxWidth: w,
        minHeight: h,
        maxHeight: h,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(w, h),
            painter: JigsawPiecePainter(
              property: property,
              shape: shape,
              col: id % cols,
              row: id ~/ cols,
              pad: pad,
              selected: selected,
              locked: locked,
              lifted: lifted,
            ),
          ),
        ),
      ),
    );
  }
}
