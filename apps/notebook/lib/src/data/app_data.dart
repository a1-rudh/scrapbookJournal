import 'package:flutter/foundation.dart';
import 'package:notebook_core/notebook_core.dart';

import '../backup/backup_service.dart';

/// The notebooks, journal entries and tags that every page shares.
///
/// Save changes through here rather than through a repository, so that every
/// page showing them hears about the change and reloads.
class AppData extends ChangeNotifier {
  AppData({
    required this.notebooks,
    required this.journal,
    required this.tags,
    required this.collections,
    required this.trash,
    required this.keepsNotes,
    this.backups,
  });

  final NotebookRepository notebooks;
  final JournalRepository journal;
  final TagRepository tags;
  final CollectionRepository collections;
  final TrashRepository trash;

  /// False if everything is lost when the app closes.
  final bool keepsNotes;

  /// Null if the notes can't be backed up on this device.
  final BackupService? backups;

  /// Tells every page to read the notes again, after a restore.
  void reload() => notifyListeners();

  Future<void> saveNotebook(Notebook notebook) async {
    await notebooks.save(notebook);
    notifyListeners();
  }

  /// Stores [entry], after the [tags] it uses.
  Future<void> saveEntry(
    JournalEntry entry, {
    List<Tag> tags = const [],
  }) async {
    for (final tag in tags) {
      await this.tags.save(tag);
    }
    await journal.save(entry);
    notifyListeners();
  }

  /// Saves notebooks whose cards moved (PN-UI-004).
  Future<void> moveNotebooks(List<Notebook> moved) async {
    for (final notebook in moved) {
      await notebooks.save(notebook);
    }
    notifyListeners();
  }

  Future<void> saveCollection(Collection collection) async {
    await collections.save(collection);
    notifyListeners();
  }

  /// Puts a notebook or entry in exactly [chosen] collections.
  Future<void> setCollectionsOf(EntityId item, Set<EntityId> chosen) async {
    await collections.setCollectionsOf(item, chosen);
    notifyListeners();
  }

  /// For "Recent collections".
  Future<void> openedCollection(EntityId id) async {
    await collections.markOpened(id);
    notifyListeners();
  }

  Future<void> trashCollection(EntityId id) =>
      _changeTrash(trash.trashCollection(id));

  /// Every entry in the notebook [notebookId], newest first.
  Future<List<JournalEntry>> entriesIn(EntityId notebookId) async {
    const pageSize = 200;
    final all = <JournalEntry>[];
    while (true) {
      final page = await journal.page(
        limit: pageSize,
        after: all.lastOrNull,
        notebookId: notebookId,
      );
      all.addAll(page);
      if (page.length < pageSize) return all;
    }
  }

  Future<void> trashEntry(EntityId id) => _changeTrash(trash.trashEntry(id));

  /// Moves a notebook to the trash with the chosen [entries] of it. Its other
  /// entries stay (PN-DAT-009).
  Future<void> trashNotebook(EntityId id, {Set<EntityId> entries = const {}}) =>
      _changeTrash(trash.trashNotebook(id, entries: entries));

  Future<void> restoreFromTrash(EntityId id) => _changeTrash(trash.restore(id));

  Future<void> deleteForever(EntityId id) =>
      _changeTrash(trash.deleteForever(id));

  Future<void> emptyTrash() => _changeTrash(trash.empty());

  /// "Not now" to the reminder to empty the trash.
  Future<void> remindAboutTrashLater() => _changeTrash(trash.remindLater());

  Future<void> _changeTrash(Future<void> change) async {
    await change;
    notifyListeners();
  }

  /// Stores a quick capture as the next PostIt, dated today and in no
  /// notebook (PN-UI-011).
  Future<JournalEntry> capture(String text) async {
    final number = await journal.lastPostItNumber() + 1;
    final entry = JournalEntry.create(text: text, postItNumber: number);
    await saveEntry(entry);
    return entry;
  }
}
