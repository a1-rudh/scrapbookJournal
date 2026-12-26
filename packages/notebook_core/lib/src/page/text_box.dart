import '../identity/entity_id.dart';
import 'placement.dart';

/// How a text box looks (owner's choice of 2026-12-27).
///
/// The names are stored, so they must never change.
enum BoxLook {
  /// Ruled lines and a margin line, like a notebook page.
  lined,

  /// Just the text on the page, like a caption.
  plain,

  /// A fixed-width font on a dark panel, for programming notes.
  code,

  /// A yellow note, like a PostIt.
  sticky,
}

/// A text box's look and its name, if it has one.
final class BoxStyle {
  const BoxStyle({this.look = BoxLook.lined, this.label = ''});

  final BoxLook look;

  /// A short name shown at the top of the box, or empty for none.
  final String label;

  BoxStyle withLook(BoxLook value) => BoxStyle(look: value, label: label);

  BoxStyle withLabel(String value) => BoxStyle(look: look, label: value.trim());

  @override
  bool operator ==(Object other) =>
      other is BoxStyle && other.look == look && other.label == label;

  @override
  int get hashCode => Object.hash(look, label);
}

/// A box of writing on a scrapbook page, besides the entry's own writing.
///
/// Its height is not stored: the box grows with its text, so
/// [Placement.height] is 0.
final class TextBox {
  const TextBox({
    required this.id,
    required this.placement,
    this.text = '',
    this.style = const BoxStyle(),
  });

  /// The box's own id (PN-DAT-025).
  final EntityId id;
  final Placement placement;
  final String text;
  final BoxStyle style;

  TextBox place(Placement value) =>
      TextBox(id: id, placement: value, text: text, style: style);

  TextBox withText(String value) =>
      TextBox(id: id, placement: placement, text: value, style: style);

  TextBox withStyle(BoxStyle value) =>
      TextBox(id: id, placement: placement, text: text, style: value);

  @override
  bool operator ==(Object other) =>
      other is TextBox &&
      other.id == id &&
      other.placement == placement &&
      other.text == text &&
      other.style == style;

  @override
  int get hashCode => Object.hash(id, placement, text, style);
}
