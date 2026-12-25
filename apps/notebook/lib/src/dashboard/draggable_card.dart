import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

/// Lets a notebook card be dragged onto another, to take its place
/// (PN-UI-004).
///
/// With a mouse, the card moves as soon as it is dragged. On a touch screen
/// it has to be pressed and held first, so that a swipe still scrolls.
class DraggableCard extends StatelessWidget {
  const DraggableCard({
    required this.notebook,
    required this.size,
    required this.onDropped,
    required this.child,
    super.key,
  });

  final Notebook notebook;

  /// The card's size, for the copy that follows the pointer.
  final Size size;

  /// Called with the notebook that was dropped on this one.
  final ValueChanged<Notebook> onDropped;
  final Widget child;

  static bool get _isTouch => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final feedback = SizedBox.fromSize(
      size: size,
      child: Opacity(opacity: 0.85, child: child),
    );
    final dimmed = Opacity(opacity: 0.35, child: child);
    final source = _isTouch
        ? LongPressDraggable<Notebook>(
            data: notebook,
            feedback: feedback,
            childWhenDragging: dimmed,
            child: child,
          )
        : Draggable<Notebook>(
            data: notebook,
            feedback: feedback,
            childWhenDragging: dimmed,
            child: child,
          );
    return DragTarget<Notebook>(
      onWillAcceptWithDetails: (details) => details.data.id != notebook.id,
      onAcceptWithDetails: (details) => onDropped(details.data),
      builder: (context, candidates, _) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: candidates.isEmpty
              ? null
              : Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 3,
                ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: source,
      ),
    );
  }
}
