import 'package:flutter/foundation.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';

/// Does the dashboard's work: loads its shelves, changes notebooks,
/// saves them, and tells the page to redraw. Loads everything again whenever
/// data changes, for example after a restore.
class DashboardController extends ChangeNotifier {
  DashboardController(this._data) {
    _data.addListener(load);
  }

  /// How many entries the journal shelf shows (owner's choice, 2026-12-25).
  static const journalShelfSize = 10;

  /// How many collections the middle shelf shows. "See all" lists the rest.
  static const collectionShelfSize = 10;

  final AppData _data;

  List<Notebook> _active = const [];
  List<Notebook> _archived = const [];
  List<JournalEntry> _looseEntries = const [];
  List<DocumentSummary> _looseDocuments = const [];
  List<Collection> _recent = const [];
  Set<EntityId> _filed = const {};
  bool _isLoaded = false;
  bool _isDisposed = false;

  /// Every notebook that isn't archived, pinned ones first.
  List<Notebook> get active => _active;

  List<Notebook> get archived => _archived;

  /// The bottom shelf: notebooks in no collection, and every pinned one
  /// (owner's choice, 2026-12-25).
  List<Notebook> get shelf => [
    for (final notebook in _active)
      if (notebook.isPinned || !_filed.contains(notebook.id)) notebook,
  ];

  /// The top shelf: the newest entries in no notebook and no collection.
  List<JournalEntry> get looseEntries => _looseEntries;

  /// The documents in no notebook, the one changed last first.
  List<DocumentSummary> get looseDocuments => _looseDocuments;

  /// The collections shelf, the most recently opened or changed first.
  List<Collection> get recentCollections => _recent;

  bool get isLoaded => _isLoaded;

  /// How many things are in the trash, not counting what went with a notebook
  /// or a document.
  int get trashCount => _trashCount;
  int _trashCount = 0;

  Future<void> load() async {
    final active = await _data.notebooks.list();
    final archived = await _data.notebooks.list(archived: true);
    final loose = await _data.journal.page(
      limit: journalShelfSize,
      onlyUnfiled: true,
      outsideCollections: true,
    );
    final documents = await _data.documents.list(onlyUnfiled: true);
    final recent = await _data.collections.recent();
    final filed = await _data.collections.filed();
    final trash = await _data.trash.list();
    if (_isDisposed) return;
    _active = active;
    _archived = archived;
    _looseEntries = loose;
    _looseDocuments = documents;
    _recent = recent.take(collectionShelfSize).toList();
    _filed = filed;
    _trashCount = trash.length;
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> create(String name) => _save(Notebook.create(name: name));

  Future<void> rename(Notebook notebook, String name) =>
      _save(notebook.rename(name));

  Future<void> togglePin(Notebook notebook) =>
      _save(notebook.isPinned ? notebook.unpin() : notebook.pin());

  Future<void> archive(Notebook notebook) => _save(notebook.archive());

  Future<void> restore(Notebook notebook) => _save(notebook.restore());

  Future<void> createCollection(String name) =>
      _data.saveCollection(Collection.create(name: name));

  /// The cards that [notebook] can move among: the pinned ones or the others.
  List<Notebook> groupOf(Notebook notebook) => [
    for (final other in shelf)
      if (other.isPinned == notebook.isPinned) other,
  ];

  /// Puts [notebook] where [target] is on the shelf (PN-UI-004). Pinned
  /// notebooks stay before the others, so a card dropped on the other group
  /// goes to the nearest end of its own.
  Future<void> moveTo(Notebook notebook, Notebook target) async {
    final group = groupOf(notebook);
    final from = group.indexWhere((n) => n.id == notebook.id);
    if (from < 0) return;
    final to = target.isPinned == notebook.isPinned
        ? group.indexWhere((n) => n.id == target.id)
        : notebook.isPinned
        ? group.length - 1
        : 0;
    await _move(group, from, to);
  }

  /// Moves [notebook] one place earlier (-1) or later (+1) in its group.
  Future<void> moveBy(Notebook notebook, int step) async {
    final group = groupOf(notebook);
    final from = group.indexWhere((n) => n.id == notebook.id);
    final to = from + step;
    if (from < 0 || to < 0 || to >= group.length) return;
    await _move(group, from, to);
  }

  Future<void> _move(List<Notebook> group, int from, int to) async {
    final moved = Notebook.reorder(group, from, to);
    if (moved.isEmpty) return;
    // Show the new order straight away, before it is saved.
    final byId = {for (final n in moved) n.id: n};
    _active = [for (final n in _active) byId[n.id] ?? n]
      ..sort(Notebook.compareForDashboard);
    notifyListeners();
    await _data.moveNotebooks(moved);
  }

  Future<void> _save(Notebook notebook) => _data.saveNotebook(notebook);

  @override
  void dispose() {
    _isDisposed = true;
    _data.removeListener(load);
    super.dispose();
  }
}
