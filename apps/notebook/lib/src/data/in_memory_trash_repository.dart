import 'package:notebook_core/notebook_core.dart';

import 'in_memory_collection_repository.dart';
import 'in_memory_document_repository.dart';
import 'in_memory_journal_repository.dart';
import 'in_memory_notebook_repository.dart';
import 'in_memory_template_repository.dart';

/// Keeps the trash in memory, for tests and for devices that the app can't
/// save on yet. It hides what it holds from [notebooks], [journal],
/// [documents], [collections] and [templates].
final class InMemoryTrashRepository implements TrashRepository {
  InMemoryTrashRepository(
    this.notebooks,
    this.journal,
    this.documents,
    this.collections,
    this.templates,
  ) {
    notebooks.isTrashed = journal.isTrashed = documents.isTrashed =
        collections.isTrashed = templates.isTrashed = _trashed.containsKey;
  }

  final InMemoryNotebookRepository notebooks;
  final InMemoryJournalRepository journal;
  final InMemoryDocumentRepository documents;
  final InMemoryCollectionRepository collections;
  final InMemoryTemplateRepository templates;

  /// When each thing went to the trash, and the notebook it went with.
  final Map<EntityId, ({DateTime at, EntityId? withNotebook})> _trashed = {};
  DateTime? _notBefore;

  @override
  Future<List<TrashedItem>> list() async {
    final items = <TrashedItem>[];
    for (final MapEntry(key: id, value: (:at, :withNotebook))
        in _trashed.entries) {
      if (withNotebook != null) continue;
      final notebook = await notebooks.find(id, includeTrashed: true);
      final entry = await journal.find(id, includeTrashed: true);
      final collection = collections.findAny(id);
      final page = documents.findAnyPage(id);
      if (page != null) {
        // While its document is here too, it goes wherever that goes.
        if (_trashed.containsKey(page.documentId)) continue;
        final document = documents.findAny(page.documentId)!;
        items.add(TrashedItem.page(page, document: document, trashedAt: at));
      } else if (documents.findAny(id) case final document?) {
        items.add(
          TrashedItem.document(
            document,
            trashedAt: at,
            pageCount: documents
                .allPagesOf(id)
                .where((page) => !_trashed.containsKey(page.id))
                .length,
          ),
        );
      } else if (templates.findAny(id) case final template?) {
        items.add(TrashedItem.template(template, trashedAt: at));
      } else if (collection != null) {
        items.add(TrashedItem.collection(collection, trashedAt: at));
      } else if (notebook != null) {
        items.add(
          TrashedItem.notebook(
            notebook,
            trashedAt: at,
            entryCount: _wentWith(id)
                .where((with_) => documents.findAny(with_) == null)
                .length,
            documentCount: _wentWith(id)
                .where((with_) => documents.findAny(with_) != null)
                .length,
          ),
        );
      } else if (entry != null) {
        items.add(TrashedItem.entry(entry, trashedAt: at));
      }
    }
    return items..sort((a, b) => b.trashedAt.compareTo(a.trashedAt));
  }

  @override
  Future<void> trashEntry(EntityId id, {DateTime? now}) async {
    if (_trashed.containsKey(id) || await journal.find(id) == null) return;
    _trashed[id] = (at: (now ?? DateTime.now()).toUtc(), withNotebook: null);
  }

  @override
  Future<void> trashDocument(EntityId id, {DateTime? now}) async {
    if (_trashed.containsKey(id) || await documents.find(id) == null) return;
    _trashed[id] = (at: (now ?? DateTime.now()).toUtc(), withNotebook: null);
  }

  @override
  Future<void> trashPage(EntityId id, {DateTime? now}) async {
    if (await documents.findPage(id) == null) return;
    _trashed[id] = (at: (now ?? DateTime.now()).toUtc(), withNotebook: null);
  }

  @override
  Future<void> trashNotebook(
    EntityId id, {
    Set<EntityId> entries = const {},
    Set<EntityId> documents = const {},
    DateTime? now,
  }) async {
    if (_trashed.containsKey(id) || await notebooks.find(id) == null) return;
    final at = (now ?? DateTime.now()).toUtc();
    _trashed[id] = (at: at, withNotebook: null);
    for (final entryId in entries) {
      final entry = await journal.find(entryId);
      if (entry != null && entry.notebookId == id) {
        _trashed[entryId] = (at: at, withNotebook: id);
      }
    }
    for (final documentId in documents) {
      final document = await this.documents.find(documentId);
      if (document != null && document.notebookId == id) {
        _trashed[documentId] = (at: at, withNotebook: id);
      }
    }
  }

  @override
  Future<void> trashCollection(EntityId id, {DateTime? now}) async {
    if (_trashed.containsKey(id) || await collections.find(id) == null) return;
    _trashed[id] = (at: (now ?? DateTime.now()).toUtc(), withNotebook: null);
  }

  @override
  Future<void> trashTemplate(EntityId id, {DateTime? now}) async {
    if (_trashed.containsKey(id) || await templates.find(id) == null) return;
    _trashed[id] = (at: (now ?? DateTime.now()).toUtc(), withNotebook: null);
  }

  @override
  Future<void> restore(EntityId id) async {
    _wentWith(id).forEach(_trashed.remove);
    _trashed.remove(id);
  }

  @override
  Future<void> deleteForever(EntityId id) async {
    if (!_trashed.containsKey(id)) return;
    templates.remove(id);
    documents.removePage(id);
    if (collections.findAny(id) != null) {
      // What it held stays where it is (PN-DAT-010).
      _trashed.remove(id);
      collections.remove(id);
      return;
    }
    for (final entryId in [..._wentWith(id), id]) {
      _trashed.remove(entryId);
      documents.remove(entryId).forEach(_trashed.remove);
      journal.remove(entryId);
      collections.forget(entryId);
    }
    if (notebooks.remove(id)) {
      collections.forget(id);
      // The other things in it stay, in no notebook.
      for (final document in documents.all) {
        if (document.notebookId == id) {
          await documents.save(document.moveTo(null));
        }
      }
      for (final entry in journal.all) {
        if (entry.notebookId == id) await journal.save(entry.moveTo(null));
      }
    }
  }

  @override
  Future<void> empty() async {
    for (final id in [..._trashed.keys]) {
      await deleteForever(id);
    }
  }

  @override
  Future<bool> isReminderDue([DateTime? now]) async => isTrashReminderDue(
    oldest: _trashed.values
        .map((trashed) => trashed.at)
        .fold<DateTime?>(
          null,
          (oldest, at) => oldest == null || at.isBefore(oldest) ? at : oldest,
        ),
    notBefore: _notBefore,
    now: (now ?? DateTime.now()).toUtc(),
  );

  @override
  Future<void> remindLater([DateTime? now]) async {
    _notBefore = (now ?? DateTime.now()).toUtc().add(trashReminderAfter);
  }

  List<EntityId> _wentWith(EntityId notebook) => [
    for (final MapEntry(key: id, value: trashed) in _trashed.entries)
      if (trashed.withNotebook == notebook) id,
  ];
}
