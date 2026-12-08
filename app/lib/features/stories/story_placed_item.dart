import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'story_text.dart';

/// The touch area of the corner buttons on a selected item, in screen points.
const _handleSize = 48.0;

/// A text, emoji or sticker on the story photo. Drag it to move it; pinch, or drag its corner arrows, to resize it.
/// While selected it shows a frame, the arrows, and a button to remove it.
class PlacedStoryItem extends StatefulWidget {
  const PlacedStoryItem({
    super.key,
    required this.item,
    required this.selected,
    required this.canvasKey,
    required this.onTap,
    required this.onSelect,
    required this.onChanged,
    required this.onRemove,
  });

  final StoryText item;
  final bool selected;

  /// The photo the item sits on; its position is in the photo's coordinates.
  final GlobalKey canvasKey;
  final VoidCallback onTap;
  final VoidCallback onSelect;

  /// Called after the item moved or changed size, to redraw it.
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  State<PlacedStoryItem> createState() => _PlacedStoryItemState();
}

class _PlacedStoryItemState extends State<PlacedStoryItem> {
  // Where a pinch or arrows drag started, to scale from there.
  double _scaleAtStart = 1;
  double _arrowsDistanceAtStart = 1;
  Offset _lastFocalPoint = Offset.zero;

  StoryText get _item => widget.item;

  Offset _onCanvas(Offset global) => (widget.canvasKey.currentContext!.findRenderObject()! as RenderBox).globalToLocal(global);

  double _distanceFromCentre(Offset global) => math.max((_onCanvas(global) - _item.centre).distance, 1);

  void _resize(double scale) {
    _item.scale = scale.clamp(0.4, 4.0);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Positioned(
      left: _item.centre.dx,
      top: _item.centre.dy,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        // The gestures sit inside the scaling, so an item that has grown can be touched all over, not just where it began.
        child: Transform.scale(
          scale: _item.scale,
          child: GestureDetector(
            onTap: widget.onTap,
            onScaleStart: (details) {
              _scaleAtStart = _item.scale;
              _lastFocalPoint = details.focalPoint;
              widget.onSelect();
            },
            onScaleUpdate: (details) {
              // Screen positions, not the item's own (scaled) ones, so it follows the finger at any size.
              _item.centre += details.focalPoint - _lastFocalPoint;
              _lastFocalPoint = details.focalPoint;
              _resize(_scaleAtStart * details.scale);
            },
            child: Stack(
              children: [
                // Room around the item for the corner buttons to sit on its corners and still catch the finger.
                Padding(
                  padding: const EdgeInsets.all(_handleSize / 2),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: widget.selected ? Border.all(color: Colors.white70, width: 1.5 / _item.scale) : null,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: StoryTextView(text: _item.text, style: _item.style, colour: _item.colour),
                      ),
                    ),
                  ),
                ),
                if (widget.selected) ...[
                  Positioned(
                    left: 0,
                    top: 0,
                    child: _CornerHandle(icon: Icons.close, label: l10n.storyRemove, scale: _item.scale, onTap: widget.onRemove),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: _CornerHandle(
                      icon: Icons.open_in_full,
                      label: l10n.storyResizeText,
                      scale: _item.scale,
                      onIncrease: () => _resize(_item.scale * 1.2),
                      onDecrease: () => _resize(_item.scale / 1.2),
                      onPanStart: (details) {
                        _scaleAtStart = _item.scale;
                        _arrowsDistanceAtStart = _distanceFromCentre(details.globalPosition);
                      },
                      // Away from the middle makes it bigger, towards it smaller.
                      onPanUpdate: (details) => _resize(_scaleAtStart * _distanceFromCentre(details.globalPosition) / _arrowsDistanceAtStart),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round white button on a corner of the selected item. Stays the same size on screen however big the item is.
class _CornerHandle extends StatelessWidget {
  const _CornerHandle({
    required this.icon,
    required this.label,
    required this.scale,
    this.onTap,
    this.onIncrease,
    this.onDecrease,
    this.onPanStart,
    this.onPanUpdate,
  });

  final IconData icon;
  final String label;

  /// The item's scale, undone here so the button keeps its size.
  final double scale;
  final VoidCallback? onTap;
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;
  final GestureDragStartCallback? onPanStart;
  final GestureDragUpdateCallback? onPanUpdate;

  @override
  Widget build(BuildContext context) => Transform.scale(
        scale: 1 / scale,
        child: Semantics(
          container: true,
          button: onTap != null,
          label: label,
          onIncrease: onIncrease,
          onDecrease: onDecrease,
          child: GestureDetector(
            onTap: onTap,
            // Measured from where the finger went down, so the item does not jump once the drag is recognised.
            dragStartBehavior: DragStartBehavior.down,
            onPanStart: onPanStart,
            onPanUpdate: onPanUpdate,
            child: SizedBox.square(
              dimension: _handleSize,
              child: Center(
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x55000000), blurRadius: 4)]),
                  // The arrows icon points corner to corner along the bottom-right diagonal once turned.
                  child: RotatedBox(quarterTurns: icon == Icons.open_in_full ? 1 : 0, child: Icon(icon, size: 16, color: procapNavy)),
                ),
              ),
            ),
          ),
        ),
      );
}
