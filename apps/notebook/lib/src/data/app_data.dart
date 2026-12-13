import 'package:flutter/foundation.dart';
import 'package:notebook_core/notebook_core.dart';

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
  });

  final NotebookRepository notebooks;
  final JournalRepository journal;
  final TagRepository tags;

  /// False if everything is lost when the app closes.
  final bool keepsNotes;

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
