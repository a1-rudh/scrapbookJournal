import 'dart:async';
import 'dart:math';

import 'package:fleather/fleather.dart';
import 'package:flutter/widgets.dart';
import 'package:notebook_core/notebook_core.dart';

import '../journal/code_text_controller.dart';
import 'line_shortcuts.dart';
import 'parchment_writing.dart';

/// The writing in one box while it is written: its text and formatting.
///
/// The box shows either [rich], with formatting, or [code], which is plain.
/// Only this class and the files next to it know which editor is used
/// (ADR-0011).
class WritingController extends ChangeNotifier {
  WritingController({String? text, this._format = TextFormat.none})
    : _text = text ?? '' {
    focusNode.addListener(_noteFocus);
  }

  /// Told which box is being written in, for the formatting bar.
  ValueNotifier<WritingController?>? writingIn;

  /// The box's keyboard focus.
  final focusNode = FocusNode();

  /// On the writing itself, which can be shorter than its box.
  final contentKey = GlobalKey();

  // As last read from the editor, unless that [_isStale].
  String _text;
  TextFormat _format;
  bool _isStale = false;

  _RichController? _rich;
  StreamSubscription<void>? _changes;
  CodeTextController? _code;

  /// The plain text, without any symbols for its formatting.
  String get text {
    _read();
    return _text;
  }

  TextFormat get format {
    _read();
    return _format;
  }

  bool get isEmpty => text.isEmpty && format.isEmpty;

  void _read() {
    if (!_isStale) return;
    _isStale = false;
    final (text, format) = fromParchment(_rich!.document);
    _text = text;
    _format = format;
  }

  /// Shows other writing. It isn't a change by the user, so nobody is told.
  void show(String text, TextFormat format) {
    _dropEditors();
    _text = text;
    _format = format;
  }

  /// What the editor with formatting shows. The code editor is let go.
  FleatherController get rich {
    if (_rich case final rich?) return rich;
    _dropEditors();
    final rich = _RichController(toParchment(_text, _format))
      ..addListener(_changed);
    // A ticked box is only heard of here.
    _changes = rich.document.changes.listen((_) {
      final before = (_text, _format);
      _isStale = true;
      if (before != (text, format)) notifyListeners();
    });
    return _rich = rich;
  }

  /// What a code box shows: the plain text. The formatting is kept until
  /// something is typed, in case the box becomes paper again.
  CodeTextController get code {
    if (_code case final code?) return code;
    _dropEditors();
    final code = CodeTextController(text: _text);
    code.addListener(() {
      if (code.text != _text) {
        _text = code.text;
        _format = TextFormat.none;
      }
      notifyListeners();
    });
    return _code = code;
  }

  void _changed() {
    _isStale = true;
    notifyListeners();
  }

  void _dropEditors() {
    _read();
    final (rich, code, changes) = (_rich, _code, _changes);
    _rich = null;
    _code = null;
    _changes = null;
    if (rich == null && code == null) return;
    rich?.removeListener(_changed);
    unawaited(changes?.cancel());
    // Their fields go away with this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      rich?.dispose();
      code?.dispose();
      // A box that became code while it was written in has no formatting.
      if (!_isDisposed) _noteFocus();
    });
  }

  void _noteFocus() {
    final writingIn = this.writingIn;
    if (writingIn == null) return;
    if (focusNode.hasFocus && _rich != null) {
      writingIn.value = this;
    } else if (writingIn.value == this) {
      writingIn.value = null;
    }
  }

  /// Puts the cursor after the last letter, ready for writing.
  void writeAtEnd() {
    rich.updateSelection(
      TextSelection.collapsed(offset: rich.document.length - 1),
    );
    focusNode.requestFocus();
  }

  // What the formatting bar shows and does, for the chosen letters or the
  // line with the cursor.

  Set<TextMark> get marks {
    final style = rich.getSelectionStyle();
    return {
      for (final MapEntry(:key, :value) in markAttributes.entries)
        if (style.containsSame(value)) key,
    };
  }

  LineFormat get line => lineFormatOf(rich.getSelectionStyle());

  void toggleMark(TextMark mark) {
    final attribute = markAttributes[mark]!;
    rich.formatSelection(marks.contains(mark) ? attribute.unset : attribute);
  }

  /// Makes the lines [kind], or ordinary if they are that already.
  void toggleKind(LineKind kind) {
    final before = line;
    final next = before.kind == kind ? LineKind.normal : kind;
    final attribute = kindAttributes[next];
    if (before.isDone) rich.formatSelection(ParchmentAttribute.checked.unset);
    // A heading isn't also an item of a list.
    if (attribute?.key != ParchmentAttribute.heading.key) {
      rich.formatSelection(ParchmentAttribute.heading.unset);
    }
    if (attribute?.key != ParchmentAttribute.block.key) {
      rich.formatSelection(ParchmentAttribute.block.unset);
    }
    if (attribute != null) rich.formatSelection(attribute);
  }

  /// Moves the lines [by] steps to the right, or to the left if negative.
  void indent(int by) {
    final now = line.indent;
    final next = (now + by).clamp(0, LineFormat.maxIndent);
    if (next == now) return;
    rich.formatSelection(
      next == 0
          ? ParchmentAttribute.indent.unset
          : ParchmentAttribute.indent.withLevel(next),
    );
  }

  bool get canUndo => rich.canUndo;
  bool get canRedo => rich.canRedo;
  void undo() => rich.undo();
  void redo() => rich.redo();

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    if (writingIn?.value == this) writingIn!.value = null;
    unawaited(_changes?.cancel());
    _rich?.dispose();
    _code?.dispose();
    focusNode.dispose();
    super.dispose();
  }
}

/// The editor's controller, with MindScribe's shortcuts.
class _RichController extends FleatherController {
  _RichController(ParchmentDocument document)
    : this._(document, AutoFormats(autoFormats: const [LineShortcuts()]));

  _RichController._(ParchmentDocument document, this._shortcuts)
    : super(document: document, autoFormats: _shortcuts);

  final AutoFormats _shortcuts;

  @override
  void replaceText(
    int index,
    int length,
    Object data, {
    TextSelection? selection,
  }) {
    if (data == '' && length == 1 && _makeOrdinary(index)) return;
    super.replaceText(index, length, data, selection: selection);
  }

  /// Backspace at the start of a list item or heading first makes it an
  /// ordinary line, one step at a time. False means there was nothing to do.
  bool _makeOrdinary(int index) {
    final cursor = selection;
    final start = index + 1;
    if (!cursor.isCollapsed || cursor.baseOffset != start) return false;
    // Backspace straight after a shortcut takes that back instead.
    if (_shortcuts.hasActiveSuggestion && _shortcuts.undoPosition == index) {
      return false;
    }
    if (document.lookupLine(start).offset != 0) return false;
    final line = lineFormatOf(document.collectStyle(start, 0));
    if (line == LineFormat.plain) return false;
    void format(ParchmentAttribute<dynamic> attribute) =>
        formatText(start, 0, attribute);
    if (line.indent > 0) {
      format(
        line.indent == 1
            ? ParchmentAttribute.indent.unset
            : ParchmentAttribute.indent.withLevel(max(1, line.indent - 1)),
      );
    } else {
      if (line.isDone) format(ParchmentAttribute.checked.unset);
      format(kindAttributes[line.kind]!.unset);
    }
    return true;
  }
}
