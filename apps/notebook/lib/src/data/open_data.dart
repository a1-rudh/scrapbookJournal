import 'package:notebook_storage/notebook_storage.dart';

import '../backup/backup_files.dart';
import '../backup/backup_service.dart';
import '../pictures/picture_files.dart';
import '../vault/device_locks.dart';
import 'app_data.dart';
import 'in_memory_collection_repository.dart';
import 'in_memory_document_repository.dart';
import 'in_memory_journal_repository.dart';
import 'in_memory_notebook_repository.dart';
import 'in_memory_page_repository.dart';
import 'in_memory_tag_repository.dart';
import 'in_memory_template_repository.dart';
import 'in_memory_trash_repository.dart';

/// Opens the user's saved notes.
///
/// On a device that can't protect them yet, everything stays in memory, and
/// the app says so (PN-SEC-001).
Future<AppData> openData() async {
  final lock = deviceLock();
  if (lock == null) return memoryData();
  final folder = await appFolder();
  final vault = await Vault.open(folder, lock);
  final files = backupFiles();
  return AppData(
    notebooks: SqlNotebookRepository(vault.database),
    journal: SqlJournalRepository(vault.database),
    documents: SqlDocumentRepository(vault.database),
    tags: SqlTagRepository(vault.database),
    collections: SqlCollectionRepository(vault.database),
    trash: SqlTrashRepository(vault.database),
    pages: SqlPageRepository(vault.database),
    templates: SqlTemplateRepository(vault.database),
    keepsNotes: true,
    backups: files == null ? null : BackupService(vault.backups, files, folder),
  );
}

/// Puts notes that can't be opened aside, so that the app can start again.
Future<void> setNotesAside() async => Vault.setAside(await appFolder());

/// Keeps nothing after the app closes.
AppData memoryData({PictureFiles? pictureFiles}) {
  final notebooks = InMemoryNotebookRepository();
  final journal = InMemoryJournalRepository();
  final collections = InMemoryCollectionRepository(notebooks, journal);
  final templates = InMemoryTemplateRepository();
  final documents = InMemoryDocumentRepository();
  return AppData(
    notebooks: notebooks,
    journal: journal,
    documents: documents,
    tags: InMemoryTagRepository(),
    collections: collections,
    trash: InMemoryTrashRepository(
      notebooks,
      journal,
      documents,
      collections,
      templates,
    ),
    pages: InMemoryPageRepository(),
    templates: templates,
    keepsNotes: false,
    pictureFiles: pictureFiles,
  );
}
