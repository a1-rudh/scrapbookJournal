import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import 'post_it.dart';

/// An entry while it is being written. Nothing is stored until [save].
///
/// The page and the tools beside it share one draft, so a change in one shows
/// up in the other.
class EntryDraft extends ChangeNotifier {
  EntryDraft(this._data, {JournalEntry? entry, EntityId? notebookId})
    : _entry = entry,
      title = TextEditingController(text: entry?.title),
      text = TextEditingController(text: entry?.text),
      upTo = TextEditingController(text: entry?.upTo),
      _startDate = entry?.date ?? JournalDate.fromDateTime(DateTime.now()),
      _startNotebookId = entry?.notebookId ?? notebookId {
    title.addListener(notifyListeners);
    text.addListener(notifyListeners);
    upTo.addListener(notifyListeners);
  }

  final AppData _data;
  final JournalEntry? _entry;
  final JournalDate _startDate;
  final EntityId? _startNotebookId;

  final TextEditingController title;
  final TextEditingController text;

  /// What the user was doing.
  final TextEditingController upTo;

  late JournalDate _date = _startDate;
  late EntityId? _notebookId = _startNotebookId;
  late Mood? _mood = _entry?.mood;
  late final Set<EntityId> _tagIds = {...?_entry?.tagIds};

  List<Notebook> _notebooks = const [];
  List<Tag> _allTags = const [];
  bool _isSaving = false;
  bool _isDisposed = false;

  bool get isNew => _entry == null;

  /// The entry's name while it has no title, if it was a quick capture.
  String? get postIt => postItName(_entry);

  bool get isSaving => _isSaving;

  bool get isBlank => title.text.trim().isEmpty && text.text.trim().isEmpty;

  bool get isChanged =>
      title.text != (_entry?.title ?? '') ||
      text.text != (_entry?.text ?? '') ||
      upTo.text.trim() != (_entry?.upTo ?? '') ||
      date != _startDate ||
      wasMoved ||
      mood != _entry?.mood ||
      !setEquals(_tagIds, _entry?.tagIds ?? const {});

  bool get canSave => isChanged && !isBlank && !isSaving;

  /// Whether the user chose another notebook.
  bool get wasMoved => notebookId != _startNotebookId;

  JournalDate get date => _date;
  set date(JournalDate value) {
    _date = value;
    notifyListeners();
  }

  EntityId? get notebookId => _notebookId;
  set notebookId(EntityId? value) {
    _notebookId = value;
    notifyListeners();
  }

  Mood? get mood => _mood;
  set mood(Mood? value) {
    _mood = value;
    notifyListeners();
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
    notifyListeners();
  }

  void removeTag(Tag tag) {
    _tagIds.remove(tag.id);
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
    if (_isDisposed) return;
    _notebooks = [
      ...active,
      if (current != null && current.isArchived) current,
    ];
    _allTags = stored;
    notifyListeners();
  }

  Future<void> save() async {
    _isSaving = true;
    notifyListeners();
    final entry = _entry ?? JournalEntry.create();
    await _data.saveEntry(
      entry
          .edit(
            title: title.text.trim(),
            text: text.text,
            date: _date,
            upTo: upTo.text.trim(),
          )
          .moveTo(_notebookId)
          .withMood(_mood)
          .withTags(_tagIds),
      // Saving a tag that is already stored changes nothing.
      tags: tags,
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    title.dispose();
    text.dispose();
    upTo.dispose();
    super.dispose();
  }
}
