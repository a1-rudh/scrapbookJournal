import '../identity/entity_id.dart';
import '../journal/journal_entry.dart';
import '../page/drawing.dart';
import '../page/page_layout.dart';
import '../page/picture.dart';
import '../page/placement.dart';
import '../page/text_box.dart';
import 'entry_template.dart';

/// What a template is for. The app lists the templates under these.
enum TemplateGroup { wellbeing, progress, learning, ideas, writing, leisure }

/// One thing on a template: a box to write in, a place for a picture or a box
/// to draw in.
sealed class TemplatePart {
  const TemplatePart({this.share = 1});

  /// How much of its row it takes, next to the others. One with 2 is twice as
  /// wide as one with 1.
  final int share;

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
    this.text = '',
    super.share,
  });

  final String label;

  /// Shown in the empty box, and gone once something is written.
  final String prompt;
  final BoxLook look;
  final BoxColour? colour;

  /// What is already in the box, such as the empty lines of a guitar tab. The
  /// entry's own writing can't have any.
  final String text;

  BoxStyle get style =>
      BoxStyle(look: look, label: label, colour: colour, prompt: prompt);

  @override
  double get height => look.heightFor('\n'.allMatches(text).length + 1);
}

/// A place that waits for a picture.
final class PicturePart extends TemplatePart {
  const PicturePart({this.height = 220, super.share});

  @override
  final double height;
}

/// A box to draw in.
final class DrawingPart extends TemplatePart {
  const DrawingPart({this.height = 280, super.share});

  @override
  final double height;
}

/// A page to start an entry from, with boxes that say what to write
/// (PN-UI-009). The entry is an ordinary one from then on: every box can be
/// moved, renamed or removed.
final class PageTemplate implements EntryTemplate {
  const PageTemplate({
    required this.id,
    required this.name,
    required this.about,
    required this.group,
    required this.writing,
    required this.rows,
    this.moodSpot = MoodSpot.none,
  });

  /// A short name that never changes, such as `gratitude`.
  final String id;

  @override
  final String name;

  /// What it is for, in one line.
  final String about;
  final TemplateGroup group;

  /// The entry's own writing, at the top. Cards show the start of it.
  final WritingPart writing;

  /// What is below it. The parts of a row share its width.
  final List<List<TemplatePart>> rows;

  @override
  final MoodSpot moodSpot;

  /// [writing] can't have any text.
  @override
  String get startText => '';

  static const _side = 40.0, _top = 24.0, _gap = 48.0;
  static const _writingHeight = 220.0;

  @override
  PageLayout newPage() {
    const width = Placement.pageWidth - 2 * _side;
    final boxes = <TextBox>[];
    final pictures = <PicturePiece>[];
    final drawings = <DrawingBox>[];
    final order = <EntityId>[];
    var y = _top + _writingHeight + _gap;
    for (final row in rows) {
      final shares = row.fold(0, (sum, part) => sum + part.share);
      final one = (width - _side * (row.length - 1)) / shares;
      var x = _side;
      var tallest = 0.0;
      for (final part in row) {
        final id = EntityId.generate();
        order.add(id);
        final placement = Placement(
          x: x,
          y: y,
          width: one * part.share,
          height: part.height,
          z: order.length,
        );
        switch (part) {
          case WritingPart():
            boxes.add(
              TextBox(
                id: id,
                placement: placement,
                text: part.text,
                style: part.style,
              ),
            );
          case PicturePart():
            pictures.add(PicturePiece.spot(id: id, placement: placement));
          case DrawingPart():
            drawings.add(DrawingBox(id: id, placement: placement));
        }
        x += placement.width + _side;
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
      drawings: drawings,
      order: order,
    );
  }
}
