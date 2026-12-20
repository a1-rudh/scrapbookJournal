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
    required this.keepsNotes,
    this.backups,
  });

  final NotebookRepository notebooks;
  final JournalRepository journal;
  final TagRepository tags;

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

  /// Stores a quick capture as the next PostIt, dated today and in no
  /// notebook (PN-UI-011).
  Future<JournalEntry> capture(String text) async {
    final number = await journal.lastPostItNumber() + 1;
    final entry = JournalEntry.create(text: text, postItNumber: number);
    await saveEntry(entry);
    return entry;
  }
}
