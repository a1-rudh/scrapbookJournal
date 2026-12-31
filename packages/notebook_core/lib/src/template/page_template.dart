import '../identity/entity_id.dart';
import '../journal/journal_entry.dart';
import '../page/page_layout.dart';
import '../page/picture.dart';
import '../page/placement.dart';
import '../page/text_box.dart';

/// One thing on a template: a box to write in or a place for a picture.
sealed class TemplatePart {
  const TemplatePart();

  /// About how tall it is while empty, in page units. A box that turns out
  /// taller moves what is below it down when it is shown.
  double get height;
}

/// A named box that asks something.
final class WritingPart extends TemplatePart {
  const WritingPart(
    this.label,
    this.prompt, {
    this.look = BoxLook.lined,
    this.colour,
  });

  final String label;

  /// Shown in the empty box, and gone once something is written.
  final String prompt;
  final BoxLook look;
  final BoxColour? colour;

  BoxStyle get style =>
      BoxStyle(look: look, label: label, colour: colour, prompt: prompt);

  @override
  double get height => look == BoxLook.lined ? 140 : 125;
}

/// A place that waits for a picture.
final class PicturePart extends TemplatePart {
  const PicturePart({this.height = 220});

  @override
  final double height;
}

/// A page to start an entry from, with boxes that say what to write
/// (PN-UI-009). The entry is an ordinary one from then on: every box can be
/// moved, renamed or removed.
final class PageTemplate {
  const PageTemplate({
    required this.id,
    required this.name,
    required this.about,
    required this.writing,
    required this.rows,
    this.moodSpot = MoodSpot.none,
  });

  /// A short name that never changes, such as `gratitude`.
  final String id;

  /// Also the title a new entry starts with.
  final String name;

  /// What it is for, in one line.
  final String about;

  /// The entry's own writing, at the top. Cards show the start of it.
  final WritingPart writing;

  /// What is below it. The parts of a row share its width.
  final List<List<TemplatePart>> rows;

  /// Whether, and where, the entry asks for a mood.
  final MoodSpot moodSpot;

  static const _side = 40.0, _top = 24.0, _gap = 48.0;
  static const _writingHeight = 220.0;

  /// A new page like this one, with ids of its own.
  PageLayout newPage() {
    const width = Placement.pageWidth - 2 * _side;
    final boxes = <TextBox>[];
    final pictures = <PicturePiece>[];
    final order = <EntityId>[];
    var y = _top + _writingHeight + _gap;
    for (final row in rows) {
      final each = (width - _side * (row.length - 1)) / row.length;
      var tallest = 0.0;
      for (final (index, part) in row.indexed) {
        final id = EntityId.generate();
        order.add(id);
        final placement = Placement(
          x: _side + index * (each + _side),
          y: y,
          width: each,
          height: part.height,
          z: order.length,
        );
        switch (part) {
          case WritingPart():
            boxes.add(TextBox(id: id, placement: placement, style: part.style));
          case PicturePart():
            pictures.add(PicturePiece.spot(id: id, placement: placement));
        }
        if (part.height > tallest) tallest = part.height;
      }
      y += tallest + _gap;
    }
    return PageLayout(
      writing: const Placement(
        x: _side,
        y: _top,
        width: width,
        height: _writingHeight,
      ),
      writingStyle: writing.style,
      boxes: boxes,
      pictures: pictures,
      order: order,
    );
  }
}
