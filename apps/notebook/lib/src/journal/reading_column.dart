import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import 'box_controllers.dart';
import 'drawing_canvas.dart';
import 'drawing_tools.dart';
import 'entry_draft.dart';
import 'page_photo.dart';
import 'text_box_field.dart';

/// A scrapbook page as one column, for a narrow screen (PN-EDT-019).
///
/// The entry's own writing comes first, then the boxes and pictures in the
/// order they were added (owner's choices of 2026-12-27). Every box can be
/// written or drawn in, but nothing is moved, resized or turned here: that
/// happens on the whole page. A drawing box is shrunk to fit the column.
class ReadingColumn extends StatefulWidget {
  const ReadingColumn({
    required this.draft,
    required this.writing,
    required this.selected,
    required this.onSelect,
    required this.tools,
    required this.onFillSpot,
    super.key,
  });

  final ValueChanged<EntityId?> onSelect;

  /// Chooses the picture for a spot that waits for one.
  final ValueChanged<EntityId> onFillSpot;

  /// The pen, colours and Undo for drawing boxes.
  final DrawingTools tools;

  final EntryDraft draft;

  /// The entry's own writing, in the given look.
  final Widget Function(BoxStyle style) writing;

  /// The box or picture just added, to show it and, for a box, to write in
  /// it.
  final EntityId? selected;

  /// The space between two things in the column.
  static const gap = 24.0;

  @override
  State<ReadingColumn> createState() => ReadingColumnState();
}

class ReadingColumnState extends State<ReadingColumn> {
  late final _controllers = BoxControllers(widget.draft);
  final _keys = <EntityId?, GlobalKey>{};

  PageLayout get _layout => widget.draft.layout;

  @override
  void initState() {
    super.initState();
    _reveal(widget.selected);
  }

  @override
  void didUpdateWidget(ReadingColumn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected) _reveal(widget.selected);
  }

  @override
  void dispose() {
    _controllers.dispose();
    super.dispose();
  }

  /// Scrolls to something just added, which is at the end of the column.
  void _reveal(EntityId? id) {
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final item = _keys[id]?.currentContext;
      if (item != null && item.mounted) {
        unawaited(
          Scrollable.ensureVisible(
            item,
            alignment: 0.5,
            duration: const Duration(milliseconds: 300),
          ),
        );
      }
    });
  }

  /// How far down the lowest writing reaches on the whole page, in page
  /// units, so that something added here can go below it there.
  ///
  /// The column is narrower than the page, so writing is at least as tall
  /// here as there. Using its height here can leave a larger gap on the
  /// page, but never makes things overlap.
  double textBottom() {
    double bottomOf(EntityId? id, Placement placement) {
      final box = _keys[id]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return placement.y;
      return placement.y + box.size.height;
    }

    return [
      bottomOf(null, _layout.writing!),
      for (final box in _layout.boxes) bottomOf(box.id, box.placement),
    ].fold(0, max);
  }

  @override
  Widget build(BuildContext context) {
    final layout = _layout;
    final boxes = {for (final box in layout.boxes) box.id: box};
    final pictures = {for (final piece in layout.pictures) piece.id: piece};
    final drawings = {
      for (final drawing in layout.drawings) drawing.id: drawing,
    };
    _controllers.keepOnly(boxes.keys.toSet());
    _keys.removeWhere(
      (id, _) =>
          id != null &&
          !boxes.containsKey(id) &&
          !pictures.containsKey(id) &&
          !drawings.containsKey(id),
    );
    GlobalKey keyOf(EntityId? id) => _keys.putIfAbsent(id, GlobalKey.new);

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, id) in layout.readingOrder.indexed) ...[
            if (index > 0) const SizedBox(height: ReadingColumn.gap),
            if (id == null)
              KeyedSubtree(
                key: keyOf(null),
                child: widget.writing(layout.writingStyle),
              )
            else if (boxes[id] case final box?)
              KeyedSubtree(
                key: keyOf(id),
                child: TextBoxField(
                  key: ValueKey(id),
                  controller: _controllers.of(box),
                  style: box.style,
                  minLines: 2,
                  // A box just added is ready for writing.
                  autofocus: widget.selected == id && box.text.isEmpty,
                ),
              )
            else if (pictures[id] case final piece?)
              _picture(piece, keyOf(id), constraints.maxWidth)
            else if (drawings[id] case final drawing?)
              _drawing(drawing, keyOf(id), constraints.maxWidth),
          ],
        ],
      ),
    );
  }

  /// A drawing box, shrunk to the column's width if it is wider.
  Widget _drawing(DrawingBox drawing, GlobalKey key, double columnWidth) {
    final placement = drawing.placement;
    final scale = min(1.0, columnWidth / placement.width);
    final isChosen = widget.selected == drawing.id;
    final colors = Theme.of(context).colorScheme;
    return Center(
      key: key,
      child: Container(
        width: placement.width * scale,
        height: placement.height * scale,
        foregroundDecoration: BoxDecoration(
          border: Border.all(
            color: isChosen ? colors.primary : colors.outlineVariant,
            width: isChosen ? 2 : 1,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.fill,
          child: DrawingCanvas(
            drawing: drawing,
            tools: widget.tools,
            onChosen: () => widget.onSelect(drawing.id),
          ),
        ),
      ),
    );
  }

  /// A picture as wide as it is on the page, or as the column if that is
  /// narrower, turned as it is on the page.
  Widget _picture(PicturePiece piece, GlobalKey key, double columnWidth) {
    final placement = piece.placement;
    final turn = placement.rotation * pi / 180;
    final (sin_, cos_) = (sin(turn).abs(), cos(turn).abs());
    // The space the turned picture takes up.
    final wide = placement.width * cos_ + placement.height * sin_;
    final high = placement.width * sin_ + placement.height * cos_;
    final scale = min(1.0, columnWidth / wide);
    final width = placement.width * scale;
    return Center(
      key: key,
      child: SizedBox(
        width: wide * scale,
        height: high * scale,
        child: OverflowBox(
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: Transform.rotate(
            angle: turn,
            child: SizedBox(
              width: width,
              height: placement.height * scale,
              child: GestureDetector(
                onTap: piece.isSpot ? () => widget.onFillSpot(piece.id) : null,
                child: PagePhoto(
                  pages: widget.draft.data.pages,
                  piece: piece,
                  pixelsWide: width,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
