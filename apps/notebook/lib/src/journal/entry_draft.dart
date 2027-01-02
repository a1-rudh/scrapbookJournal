import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import 'page_draft.dart';
import 'post_it.dart';

/// An entry while it is being written: its page, and what the entry is about.
class EntryDraft extends PageDraft {
  /// A new entry can start from a [template]. Until something is written in
  /// it, it counts as blank.
  EntryDraft(
    AppData data, {
    JournalEntry? entry,
    EntityId? notebookId,
    EntryTemplate? template,
  }) : this._(
         data,
         entry: entry,
         notebookId: notebookId,
         // An entry that exists doesn't start from a template.
         template: entry == null ? template : null,
         startLayout: entry == null ? template?.newPage() : null,
       );

  EntryDraft._(
    super.data, {
    required JournalEntry? entry,
    required EntityId? notebookId,
    required EntryTemplate? template,
    required PageLayout? startLayout,
  }) : isNew = entry == null,
       _startTitle = template?.name ?? '',
       _startText = template?.startText ?? '',
       _startLayout = startLayout ?? PageLayout.plain,
       moodSpot = entry?.moodSpot ?? template?.moodSpot ?? MoodSpot.tools,
       _stored = entry,
       upTo = TextEditingController(text: entry?.upTo),
       _startDate = entry?.date ?? JournalDate.fromDateTime(DateTime.now()),
       _startNotebookId = entry?.notebookId ?? notebookId,
       super(
         title: entry?.title ?? template?.name,
         text: entry?.text ?? template?.startText,
         layout: startLayout,
       ) {
    upTo.addListener(changed);
  }

  /// Whether this started as a new entry.
  final bool isNew;

  /// The entry as it was last saved, or null if it never was.
  JournalEntry? _stored;
  final JournalDate _startDate;
  final EntityId? _startNotebookId;

  /// The title, writing and page the template gave a new entry.
  final String _startTitle;
  final String _startText;
  PageLayout _startLayout;

  /// Whether and where the entry asks for a mood.
  final MoodSpot moodSpot;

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

  /// The page's layout as last saved.
  PageLayout _storedLayout = PageLayout.plain;
  bool _hasLoadedLayout = false;

  /// The entry's name while it has no title, if it was a quick capture.
  String? get postIt => postItName(_stored);

  @override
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
      layout.pictures.every(
        (piece) => piece.isSpot || piece.pictureId == _startPictureOf(piece.id),
      ) &&
      layout.drawings.every(_isAsStarted) &&
      layout.boxes.every(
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
      layout != (_stored == null ? _startLayout : _storedLayout);

  /// An entry needs a title or some writing before it is saved.
  @override
  bool get needsSaving => isChanged && !isBlank;

  /// Whether the user chose another notebook.
  bool get wasMoved => notebookId != _startNotebookId;

  JournalDate get date => _date;
  set date(JournalDate value) {
    _date = value;
    changed();
  }

  EntityId? get notebookId => _notebookId;
  set notebookId(EntityId? value) {
    _notebookId = value;
    changed();
  }

  Mood? get mood => _mood;
  set mood(Mood? value) {
    _mood = value;
    changed();
  }

  /// The picture on the entry's card (PN-UI-018).
  Cover? get cover => _cover;
  set cover(Cover? value) {
    _cover = value;
    changed();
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
    changed();
  }

  void removeTag(Tag tag) {
    _tagIds.remove(tag.id);
    changed();
  }

  /// The collections the entry is in (PN-UI-006), by name.
  List<Collection> get collections => _allCollections
      .where((collection) => _collectionIds.contains(collection.id))
      .toList();

  Set<EntityId> get collectionIds => _collectionIds;
  set collectionIds(Set<EntityId> value) {
    _collectionIds = {...value};
    changed();
  }

  @override
  bool get hasLoadedLayout => _hasLoadedLayout || _stored == null;

  /// On a page still as its template gave it, boxes that made room aren't the
  /// owner's change.
  @override
  void makeRoom(PageLayout value) {
    if (_stored == null && layout == _startLayout) _startLayout = value;
    super.makeRoom(value);
  }

  /// Loads the collections again, after one was made.
  Future<void> reloadCollections() async {
    final all = await data.collections.list();
    if (isDisposed) return;
    _allCollections = all;
    notifyListeners();
  }

  /// Loads the notebooks and tags to choose from.
  Future<void> load() async {
    final active = await data.notebooks.list();
    // An entry can be in an archived notebook. Offer that one too, so that
    // the entry can stay where it is.
    final startId = _startNotebookId;
    final current = startId == null ? null : await data.notebooks.find(startId);
    final stored = await data.tags.list();
    final collections = await data.collections.list();
    final entryId = _stored?.id;
    final inCollections = entryId == null
        ? const <EntityId>{}
        : await data.collections.collectionsOf(entryId);
    final layout = entryId == null
        ? PageLayout.plain
        : await data.pages.layoutOf(entryId);
    if (isDisposed) return;
    // Keep a change made while loading.
    if (this.layout == _storedLayout) showLayout(layout);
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

  @override
  Future<void> store() async {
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
    final layout = this.layout;
    // Saving a tag that is already stored changes nothing.
    await data.saveEntry(entry, tags: tags);
    _stored = entry;
    if (layout != _storedLayout) {
      await data.savePageLayout(entry.id, layout);
      _storedLayout = layout;
    }
    final collectionIds = _collectionIds;
    if (!setEquals(collectionIds, _storedCollectionIds)) {
      await data.setCollectionsOf(entry.id, collectionIds);
      _storedCollectionIds = collectionIds;
    }
  }

  @override
  void dispose() {
    upTo.dispose();
    super.dispose();
  }
}
