import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';

/// Loads journal entries a page at a time, and again whenever data changes.
class EntryListController extends ChangeNotifier {
  EntryListController(this._data, {this.notebookId, this.onlyUnfiled = false}) {
    _data.addListener(reload);
  }

  static const pageSize = 50;

  final AppData _data;

  /// Only entries in this notebook, or every entry if null.
  final EntityId? notebookId;

  /// Only entries that are in no notebook. Call [reload] after changing it.
  bool onlyUnfiled;

  List<JournalEntry> _entries = const [];
  Map<EntityId, Notebook> _notebooks = const {};
  Map<EntityId, Tag> _tags = const {};
  bool _isLoaded = false;
  bool _hasMore = false;
  bool _isBusy = false;
  bool _isDisposed = false;

  // Goes up with every reload, so that older results can be ignored.
  int _generation = 0;

  List<JournalEntry> get entries => _entries;

  /// False until the first page has arrived.
  bool get isLoaded => _isLoaded;

  /// The notebook [entry] is in, or null if it is in none.
  Notebook? notebookOf(JournalEntry entry) => _notebooks[entry.notebookId];

  /// The tags on [entry].
  List<Tag> tagsOf(JournalEntry entry) => [
    for (final id in entry.tagIds) ?_tags[id],
  ];

  /// True while the list can't be seen, for example behind the page of an
  /// entry being written. Changes then wait until it can be seen again, so
  /// that each save while writing doesn't reread every entry in the list.
  bool get isHidden => _isHidden;
  bool _isHidden = false;
  bool _isStale = false;

  set isHidden(bool value) {
    if (value == _isHidden) return;
    _isHidden = value;
    if (!value && _isStale) unawaited(reload());
  }

  Future<void> reload() async {
    if (_isHidden && _isLoaded) {
      _isStale = true;
      return;
    }
    _isStale = false;
    final generation = ++_generation;
    _isBusy = true;
    // Ask for as many as are showing now, so the reader keeps their place.
    final limit = _entries.length > pageSize ? _entries.length : pageSize;
    final entries = await _data.journal.page(
      limit: limit,
      notebookId: notebookId,
      onlyUnfiled: onlyUnfiled,
    );
    final notebooks = [
      ...await _data.notebooks.list(),
      ...await _data.notebooks.list(archived: true),
    ];
    final tags = await _data.tags.list();
    if (_isDisposed || generation != _generation) return;
    _tags = {for (final tag in tags) tag.id: tag};
    _entries = entries;
    _notebooks = {for (final notebook in notebooks) notebook.id: notebook};
    _hasMore = entries.length == limit;
    _isLoaded = true;
    _isBusy = false;
    notifyListeners();
  }

  /// Adds the next page, if there is one.
  Future<void> loadMore() async {
    if (_isBusy || !_hasMore) return;
    final generation = _generation;
    _isBusy = true;
    final next = await _data.journal.page(
      limit: pageSize,
      after: _entries.last,
      notebookId: notebookId,
      onlyUnfiled: onlyUnfiled,
    );
    if (_isDisposed || generation != _generation) return;
    _entries = [..._entries, ...next];
    _hasMore = next.length == pageSize;
    _isBusy = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _data.removeListener(reload);
    super.dispose();
  }
}
