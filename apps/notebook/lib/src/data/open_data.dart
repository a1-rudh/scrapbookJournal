import 'package:notebook_storage/notebook_storage.dart';

import '../vault/device_locks.dart';
import 'app_data.dart';
import 'in_memory_journal_repository.dart';
import 'in_memory_notebook_repository.dart';
import 'in_memory_tag_repository.dart';

/// Opens the user's saved notes.
///
/// On a device that can't protect them yet, everything stays in memory, and
/// the app says so (PN-SEC-001).
Future<AppData> openData() async {
  final lock = deviceLock();
  if (lock == null) return memoryData();
  final vault = await Vault.open(await appFolder(), lock);
  return AppData(
    notebooks: SqlNotebookRepository(vault.database),
    journal: SqlJournalRepository(vault.database),
    tags: SqlTagRepository(vault.database),
    keepsNotes: true,
  );
}

/// Keeps nothing after the app closes.
AppData memoryData() => AppData(
  notebooks: InMemoryNotebookRepository(),
  journal: InMemoryJournalRepository(),
  tags: InMemoryTagRepository(),
  keepsNotes: false,
);
