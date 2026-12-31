import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import 'code_text_controller.dart';
import 'post_it.dart';

/// An entry while it is being written. It saves itself shortly after each
/// change (PN-HIS-003).
///
/// The page and the tools beside it share one draft, so a change in one shows
/// up in the other.
class EntryDraft extends ChangeNotifier {
  /// A new entry can start from a [template]. Until something is written in
  /// it, it counts as blank.
  EntryDraft(
    this._data, {
    JournalEntry? entry,
    EntityId? notebookId,
    EntryTemplate? template,
  }) : isNew = entry == null,
       _startTitle = entry == null ? template?.name ?? '' : '',
       _startText = entry == null ? template?.startText ?? '' : '',
       moodSpot = entry?.moodSpot ?? template?.moodSpot ?? MoodSpot.tools,
       _stored = entry,
       title = TextEditingController(text: entry?.title ?? template?.name),
       text = CodeTextController(text: entry?.text ?? template?.startText),
       upTo = TextEditingController(text: entry?.upTo),
       _startDate = entry?.date ?? JournalDate.fromDateTime(DateTime.now()),
       _startNotebookId = entry?.notebookId ?? notebookId {
    if (entry == null && template != null) {
      _layout = _startLayout = template.newPage();
    }
    title.addListener(_changed);
    text.addListener(_changed);
    upTo.addListener(_changed);
  }

  /// At most this much time passes between a change and saving it.
  static const saveDelay = Duration(seconds: 2);

  final AppData _data;

  /// Where the entry is saved, for tools that need more than the draft.
  AppData get data => _data;

  /// Whether this started as a new entry.
  final bool isNew;

  /// The entry as it was last saved, or null if it never was.
  JournalEntry? _stored;
  final JournalDate _startDate;
  final EntityId? _startNotebookId;

  /// The title, writing and page the template gave a new entry.
  final String _startTitle;
  final String _startText;
  PageLayout _startLayout = PageLayout.plain;

  /// Whether and where the entry asks for a mood.
  final MoodSpot moodSpot;

  final TextEditingController title;
  final CodeTextController text;

  /// What the user was doing.
  final TextEditingController upTo;

  late JournalDate _date = _startDate;
  late EntityId? _notebookId = _startNotebookId;
  late Mood? _mood = _stored?.mood;
  late Cover? _cover = _stored?.cover;
  late final Set<EntityId> _tagIds = {...?_stored?.tagIds};

  List<Notebook> _notebooks = const [];
  List<Tag> _allTags = const [];
  List<Collection> _allCollections = const [];

  /// The collections the entry is in as last saved, and as chosen now.
  Set<EntityId> _storedCollectionIds = const {};
  Set<EntityId> _collectionIds = const {};

  /// The page's layout as last saved, and as it is now.
  PageLayout _storedLayout = PageLayout.plain;
  PageLayout _layout = PageLayout.plain;
  bool _hasLoadedLayout = false;
  Timer? _saveTimer;
  Future<void>? _saving;
  bool _hasFailed = false;
  bool _isDisposed = false;

  /// The entry's name while it has no title, if it was a quick capture.
  String? get postIt => postItName(_stored);

  /// Whether the page was closed and this draft let go.
  bool get isDisposed => _isDisposed;

  /// Whether the last try to save failed.
  bool get hasFailed => _hasFailed;

  bool get isStored => _stored != null;

  /// The entry as it was last saved, or null if it never was.
  JournalEntry? get stored => _stored;

  /// An entry with nothing in it: no title, no writing, no pictures, no
  /// cover and no drawing. What a template put there doesn't count.
  bool get isBlank =>
      (title.text.trim().isEmpty || title.text.trim() == _startTitle) &&
      // Where the page asks for a mood, an answer is worth keeping.
      (moodSpot != MoodSpot.page || _mood == null) &&
      (text.text.trim().isEmpty || text.text == _startText) &&
      _cover == null &&
      _layout.pictures.every(
        (piece) => piece.isSpot || piece.pictureId == _startPictureOf(piece.id),
      ) &&
      _layout.drawings.every(_isAsStarted) &&
      _layout.boxes.every(
        (box) => box.text.trim().isEmpty || box.text == _startTextOf(box.id),
      );

  /// What the template put in the box with [id], if anything.
  String? _startTextOf(EntityId id) =>
      _startLayout.boxes.where((box) => box.id == id).firstOrNull?.text;

  EntityId? _startPictureOf(EntityId id) => _startLayout.pictures
      .where((piece) => piece.id == id)
      .firstOrNull
      ?.pictureId;

  /// Whether there is nothing in [drawing] but what the template put there.
  bool _isAsStarted(DrawingBox drawing) {
    if (drawing.strokes.isEmpty && drawing.labels.isEmpty) return true;
    final start = _startLayout.drawings
        .where((box) => box.id == drawing.id)
        .firstOrNull;
    return start != null && start.place(drawing.placement) == drawing;
  }

  /// Whether anything is different from what was last saved.
  bool get isChanged =>
      title.text.trim() != (_stored?.title ?? _startTitle) ||
      text.text != (_stored?.text ?? _startText) ||
      upTo.text.trim() != (_stored?.upTo ?? '') ||
      date != (_stored?.date ?? _startDate) ||
      notebookId !=
          (_stored == null ? _startNotebookId : _stored?.notebookId) ||
      mood != _stored?.mood ||
      cover != _stored?.cover ||
      !setEquals(_tagIds, _stored?.tagIds ?? const {}) ||
      !setEquals(_collectionIds, _storedCollectionIds) ||
      _layout != (_stored == null ? _startLayout : _storedLayout);

  /// An entry needs a title or some writing before it is saved.
  bool get needsSaving => isChanged && !isBlank;

  /// Whether the user chose another notebook.
  bool get wasMoved => notebookId != _startNotebookId;

  JournalDate get date => _date;
  set date(JournalDate value) {
    _date = value;
    _changed();
  }

  EntityId? get notebookId => _notebookId;
  set notebookId(EntityId? value) {
    _notebookId = value;
    _changed();
  }

  Mood? get mood => _mood;
  set mood(Mood? value) {
    _mood = value;
    _changed();
  }

  /// The picture on the entry's card (PN-UI-018).
  Cover? get cover => _cover;
  set cover(Cover? value) {
    _cover = value;
    _changed();
  }

  /// The notebooks the entry can go in.
  List<Notebook> get notebooks => _notebooks;

  /// The chosen notebook, or null if there is none or it hasn't loaded.
  Notebook? get notebook =>
      _notebooks.where((notebook) => notebook.id == _notebookId).firstOrNull;

  /// The tags on this entry.
  List<Tag> get tags =>
      _allTags.where((tag) => _tagIds.contains(tag.id)).toList();

  /// Tags used before that aren't on this entry, and contain [typed].
  List<Tag> suggestions(String typed) {
    final wanted = Tag.cleanName(typed).toLowerCase();
    return _allTags
        .where(
          (tag) =>
              !_tagIds.contains(tag.id) &&
              tag.name.toLowerCase().contains(wanted),
        )
        .toList();
  }

  /// Adds the tag called [name], making a new one if there is none yet.
  void addTag(String name) {
    if (Tag.cleanName(name).isEmpty) return;
    var tag = _allTags.where((tag) => tag.isNamed(name)).firstOrNull;
    if (tag == null) {
      tag = Tag.create(name);
      _allTags = [..._allTags, tag]..sort(Tag.compareByName);
    }
    _tagIds.add(tag.id);
    _changed();
  }

  void removeTag(Tag tag) {
    _tagIds.remove(tag.id);
    _changed();
  }

  /// The collections the entry is in (PN-UI-006), by name.
  List<Collection> get collections => _allCollections
      .where((collection) => _collectionIds.contains(collection.id))
      .toList();

  Set<EntityId> get collectionIds => _collectionIds;
  set collectionIds(Set<EntityId> value) {
    _collectionIds = {...value};
    _changed();
  }

  /// How the page is laid out: plain writing, or a scrapbook page.
  PageLayout get layout => _layout;
  set layout(PageLayout value) {
    _layout = value;
    _changed();
  }

  /// Whether the layout has been read, so that the page can be shown.
  bool get hasLoadedLayout => _hasLoadedLayout || _stored == null;

  /// Takes a [value] in which boxes moved by themselves, to make room. On a
  /// page still as its template gave it, that isn't the owner's change.
  void makeRoom(PageLayout value) {
    if (_stored == null && _layout == _startLayout) _startLayout = value;
    layout = value;
  }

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

  /// Loads the collections again, after one was made.
  Future<void> reloadCollections() async {
    final all = await _data.collections.list();
    if (_isDisposed) return;
    _allCollections = all;
    notifyListeners();
  }

  /// Loads the notebooks and tags to choose from.
  Future<void> load() async {
    final active = await _data.notebooks.list();
    // An entry can be in an archived notebook. Offer that one too, so that
    // the entry can stay where it is.
    final startId = _startNotebookId;
    final current = startId == null
        ? null
        : await _data.notebooks.find(startId);
    final stored = await _data.tags.list();
    final collections = await _data.collections.list();
    final entryId = _stored?.id;
    final inCollections = entryId == null
        ? const <EntityId>{}
        : await _data.collections.collectionsOf(entryId);
    final layout = entryId == null
        ? PageLayout.plain
        : await _data.pages.layoutOf(entryId);
    if (_isDisposed) return;
    // Keep a change made while loading.
    if (_layout == _storedLayout) _layout = layout;
    _storedLayout = layout;
    _hasLoadedLayout = true;
    _notebooks = [
      ...active,
      if (current != null && current.isArchived) current,
    ];
    _allTags = stored;
    _allCollections = collections;
    // Keep a choice made while loading.
    if (setEquals(_collectionIds, _storedCollectionIds)) {
      _collectionIds = inCollections;
    }
    _storedCollectionIds = inCollections;
    notifyListeners();
  }

  // The timer isn't started again by later changes. Otherwise someone who
  // never stops typing would never have their writing saved.
  void _changed() {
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
    final entry = (_stored ?? JournalEntry.create(moodSpot: moodSpot))
        .edit(
          title: title.text.trim(),
          text: text.text,
          date: _date,
          upTo: upTo.text.trim(),
        )
        .moveTo(_notebookId)
        .withMood(_mood)
        .withCover(_cover)
        .withTags(_tagIds);
    final layout = _layout;
    try {
      // Saving a tag that is already stored changes nothing.
      await _data.saveEntry(entry, tags: tags);
      _stored = entry;
      if (layout != _storedLayout) {
        await _data.savePageLayout(entry.id, layout);
        _storedLayout = layout;
      }
      final collectionIds = _collectionIds;
      if (!setEquals(collectionIds, _storedCollectionIds)) {
        await _data.setCollectionsOf(entry.id, collectionIds);
        _storedCollectionIds = collectionIds;
      }
      _hasFailed = false;
    } on Exception {
      // The writing is still on the page. The next change tries again.
      _hasFailed = true;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _saveTimer?.cancel();
    title.dispose();
    text.dispose();
    upTo.dispose();
    super.dispose();
  }
}
