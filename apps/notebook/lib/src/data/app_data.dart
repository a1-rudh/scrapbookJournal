import 'package:flutter/foundation.dart';
import 'package:notebook_core/notebook_core.dart';

/// The notebooks and journal entries that every page shares.
///
/// Save changes through here rather than through a repository, so that every
/// page showing them hears about the change and reloads.
class AppData extends ChangeNotifier {
  AppData({required this.notebooks, required this.journal});

  final NotebookRepository notebooks;
  final JournalRepository journal;

  Future<void> saveNotebook(Notebook notebook) async {
    await notebooks.save(notebook);
    notifyListeners();
  }

  Future<void> saveEntry(JournalEntry entry) async {
    await journal.save(entry);
    notifyListeners();
  }
}
