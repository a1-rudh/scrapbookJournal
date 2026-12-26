import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A lazy list, like [SliverList.builder], that goes back to its start
/// without laying out every item on the way.
///
/// Flutter's list only knows where an item is by measuring the ones before
/// it. Jumping from the oldest of 1,000 entries back to the newest measured all
/// of them in one frame, freezing the app for up to a second (ADR-0002). The
/// first item is always at the start, so when the start comes into view this
/// list drops what it has and begins again from there.
class QuickTopSliverList extends SliverList {
  QuickTopSliverList.builder({
    required NullableIndexedWidgetBuilder itemBuilder,
    required int itemCount,
    super.key,
  }) : super(
         delegate: SliverChildBuilderDelegate(
           itemBuilder,
           childCount: itemCount,
         ),
       );

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      _RenderQuickTopSliverList(
        childManager: context as SliverMultiBoxAdaptorElement,
      );
}

class _RenderQuickTopSliverList extends RenderSliverList {
  _RenderQuickTopSliverList({required super.childManager});

  @override
  void performLayout() {
    final first = firstChild;
    final needsStart = constraints.scrollOffset + constraints.cacheOrigin <= 0;
    if (first != null && needsStart && indexOf(first) > 0) {
      // Let go of every item, so that layout starts again at the first one.
      collectGarbage(childCount, 0);
    }
    super.performLayout();
  }
}
