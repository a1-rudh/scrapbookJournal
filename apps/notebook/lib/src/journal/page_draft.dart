import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../writing/writing_controller.dart';

/// A page while it is being written: a title, writing, and the boxes, pictures
/// and drawings on it. It saves itself shortly after each change (PN-HIS-003).
///
/// An entry and a page of a document are both written on one. Everything that
/// shows the page shares its draft, so a change in one place shows up in the
/// others.
abstract class PageDraft extends ChangeNotifier {
  PageDraft(this.data, {String? title, String? text, PageLayout? layout})
    : title = TextEditingController(text: title),
      text = WritingController(
        text: text,
        format: layout?.writingFormat ?? TextFormat.none,
      ),
      _layout = layout ?? PageLayout.plain {
    this.title.addListener(changed);
    this.text
      ..writingIn = writingIn
      ..addListener(_written);
  }

  /// At most this much time passes between a change and saving it.
  static const saveDelay = Duration(seconds: 2);

  /// Where the page is saved.
  final AppData data;

  final TextEditingController title;

  /// The page's own writing, apart from its text boxes.
  final WritingController text;

  /// The box being written in, if it can have formatting. It can be the
  /// page's own writing or a text box.
  final writingIn = ValueNotifier<WritingController?>(null);

  PageLayout _layout;
  Timer? _saveTimer;
  Future<void>? _saving;
  bool _hasFailed = false;
  bool _isDisposed = false;

  /// Whether the page was closed and this draft let go.
  bool get isDisposed => _isDisposed;

  /// Whether the last try to save failed.
  bool get hasFailed => _hasFailed;

  /// Whether it was ever saved.
  bool get isStored;

  /// Whether there is anything to save.
  bool get needsSaving;

  /// Whether the layout has been read, so that the page can be shown.
  bool get hasLoadedLayout => true;

  /// How the page is laid out: plain writing, or a scrapbook page.
  PageLayout get layout => _layout;
  set layout(PageLayout value) {
    _layout = value;
    changed();
  }

  /// Takes a layout that was read, which isn't a change to save.
  @protected
  void showLayout(PageLayout value) {
    _layout = value;
    if (text.format != value.writingFormat) {
      text.show(text.text, value.writingFormat);
    }
  }

  /// The formatting of the page's own writing is part of its layout.
  void _written() {
    if (text.format != _layout.writingFormat) {
      _layout = _layout.formatWriting(text.format);
    }
    changed();
  }

  /// Takes a [value] in which boxes moved by themselves, to make room.
  void makeRoom(PageLayout value) => layout = value;

  /// Puts [picture] on the page, below everything else, and returns its
  /// piece. [textBottom] is how far down the writing reaches now, in page
  /// units.
  PicturePiece addPicture(Picture picture, {required double textBottom}) {
    layout = _layout.withPicture(picture, textBottom: textBottom);
    return _layout.pictures.last;
  }

  /// Puts [picture] in the spot with [spotId] that waited for one.
  void fillSpot(EntityId spotId, Picture picture) {
    final spot = _layout.pictures
        .where((piece) => piece.id == spotId && piece.isSpot)
        .firstOrNull;
    if (spot != null) layout = _layout.updatePiece(spot.fill(picture));
  }

  /// Remembers how tall the box with [id] is, or the writing if it is null,
  /// but only while there is something to save anyway: opening a page on
  /// another device must not count as a change.
  void noteHeight(EntityId? id, double height) {
    if (needsSaving) layout = _layout.withHeight(id, height);
  }

  /// Puts an empty text box on the page, below everything else, and returns
  /// it.
  TextBox addTextBox({required double textBottom}) {
    layout = _layout.withTextBox(textBottom: textBottom);
    return _layout.boxes.last;
  }

  /// Puts an empty drawing box on the page, below everything else, and
  /// returns it.
  DrawingBox addDrawingBox({required double textBottom}) {
    layout = _layout.withDrawingBox(textBottom: textBottom);
    return _layout.drawings.last;
  }

  /// Call it after every change.
  ///
  /// The timer isn't started again by later changes. Otherwise someone who
  /// never stops typing would never have their writing saved.
  @protected
  void changed() {
    if (needsSaving) _saveTimer ??= Timer(saveDelay, () => unawaited(save()));
    notifyListeners();
  }

  /// Saves now if there is anything to save. True means nothing is left
  /// unsaved, apart from an entry that is blank.
  Future<bool> save() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    // Let a save that is already running finish first, so that an older
    // version can't replace a newer one.
    while (_saving != null) {
      await _saving;
    }
    if (_isDisposed || !needsSaving) return !needsSaving;
    final saving = _store();
    _saving = saving;
    await saving;
    _saving = null;
    if (!_isDisposed) notifyListeners();
    return !_hasFailed;
  }

  Future<void> _store() async {
    try {
      await store();
      _hasFailed = false;
    } on Exception {
      // The writing is still on the page. The next change tries again.
      _hasFailed = true;
    }
  }

  /// Saves everything as it is now. Throws an [Exception] if that fails.
  @protected
  Future<void> store();

  @override
  void dispose() {
    _isDisposed = true;
    _saveTimer?.cancel();
    title.dispose();
    text.dispose();
    writingIn.dispose();
    super.dispose();
  }
}
