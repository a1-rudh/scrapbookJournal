import 'dart:math';

import '../identity/entity_id.dart';
import 'placement.dart';
import 'text_format.dart';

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
  sticky;

  /// About how tall a named box is with [lines] lines of writing, in page
  /// units. An empty box has room for two.
  double heightFor(int lines) => switch (this) {
    code => 62 + 22.0 * max(2, lines),
    lined => 112 + 28.0 * max(2, lines),
    plain => 54 + 28.0 * max(2, lines),
    sticky => 72 + 28.0 * max(2, lines),
  };
}

/// A soft colour for a text box (owner's choice of 2026-12-27). Each look
/// shows it its own way: a tinted sheet, a coloured note or a dark panel.
///
/// The names are stored, so they must never change.
enum BoxColour { yellow, orange, red, pink, purple, blue, teal, green, grey }

/// The programming language in a code box, which decides how its words are
/// coloured (owner's choice of 2026-12-27).
///
/// The names are stored, so they must never change.
enum CodeLanguage {
  c('C'),
  cpp('C++'),
  csharp('C#'),
  java('Java'),
  python('Python'),
  matlab('MATLAB'),
  bash('Bash'),
  shell('Shell'),
  powershell('PowerShell'),
  batch('Batch'),
  make('Make'),
  html('HTML'),
  xml('XML'),
  markdown('Markdown');

  const CodeLanguage(this.title);

  /// The language's name, as people write it.
  final String title;
}

/// A text box's look, its name if it has one, its colour and, in a code box,
/// its language.
final class BoxStyle {
  const BoxStyle({
    this.look = BoxLook.lined,
    this.label = '',
    this.colour,
    this.language,
    this.prompt = '',
  });

  final BoxLook look;

  /// A short name shown at the top of the box, or empty for none.
  final String label;

  /// The box's colour, or null for the look's own.
  final BoxColour? colour;

  /// The language of the code, or null for none. It is kept when the look
  /// changes, but only a code box uses it.
  final CodeLanguage? language;

  /// What an empty box asks, from a template, or empty for the usual hint.
  /// It isn't part of the writing.
  final String prompt;

  BoxStyle withLook(BoxLook value) => _copy(look: value);

  BoxStyle withLabel(String value) => _copy(label: value.trim());

  BoxStyle withColour(BoxColour? value) => BoxStyle(
    look: look,
    label: label,
    colour: value,
    language: language,
    prompt: prompt,
  );

  BoxStyle withLanguage(CodeLanguage? value) => BoxStyle(
    look: look,
    label: label,
    colour: colour,
    language: value,
    prompt: prompt,
  );

  BoxStyle _copy({BoxLook? look, String? label}) => BoxStyle(
    look: look ?? this.look,
    label: label ?? this.label,
    colour: colour,
    language: language,
    prompt: prompt,
  );

  @override
  bool operator ==(Object other) =>
      other is BoxStyle &&
      other.look == look &&
      other.label == label &&
      other.colour == colour &&
      other.language == language &&
      other.prompt == prompt;

  @override
  int get hashCode => Object.hash(look, label, colour, language, prompt);
}

/// A box of writing on a scrapbook page, besides the entry's own writing.
///
/// The box grows with its text, so [Placement.height] is only how tall it was
/// when last shown on the whole page, or 0 if that isn't known.
final class TextBox {
  const TextBox({
    required this.id,
    required this.placement,
    this.text = '',
    this.format = TextFormat.none,
    this.style = const BoxStyle(),
  });

  /// The box's own id (PN-DAT-025).
  final EntityId id;
  final Placement placement;
  final String text;

  /// The formatting of [text]. A code box shows its text without it.
  final TextFormat format;
  final BoxStyle style;

  TextBox place(Placement value) => TextBox(
    id: id,
    placement: value,
    text: text,
    format: format,
    style: style,
  );

  /// The box with other writing in it. Without a [format] that is plain.
  TextBox withText(String value, [TextFormat format = TextFormat.none]) =>
      TextBox(
        id: id,
        placement: placement,
        text: value,
        format: format,
        style: style,
      );

  TextBox withStyle(BoxStyle value) => TextBox(
    id: id,
    placement: placement,
    text: text,
    format: format,
    style: value,
  );

  @override
  bool operator ==(Object other) =>
      other is TextBox &&
      other.id == id &&
      other.placement == placement &&
      other.text == text &&
      other.format == format &&
      other.style == style;

  @override
  int get hashCode => Object.hash(id, placement, text, format, style);
}
