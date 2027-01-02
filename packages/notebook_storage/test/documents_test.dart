import 'dart:io';
import 'dart:typed_data';

import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';
import 'package:notebook_storage/src/connection.dart';
import 'package:notebook_storage/src/schema.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'fake_device_lock.dart';

void main() {
  late Directory folder;
  late Vault vault;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('documents_test');
    vault = await Vault.open(folder, FakeDeviceLock());
  });

  tearDown(() {
    vault.close();
    folder.deleteSync(recursive: true);
  });

  SqlDocumentRepository documents([Vault? of]) =>
      SqlDocumentRepository((of ?? vault).database);
  SqlPageRepository layouts([Vault? of]) =>
      SqlPageRepository((of ?? vault).database);
  SqlNotebookRepository notebooks([Vault? of]) =>
      SqlNotebookRepository((of ?? vault).database);
  SqlTrashRepository trash([Vault? of]) =>
      SqlTrashRepository((of ?? vault).database);

  int count(String table, [String where = '1']) =>
      vault.database
              .select('SELECT count(*) AS n FROM $table WHERE $where')
              .single['n']
          as int;

  /// A saved document with a page for each of [texts].
  Future<(Document, List<DocumentPage>)> make(
    String title, {
    List<String> texts = const ['One', 'Two', 'Three'],
    EntityId? notebookId,
    DateTime? now,
  }) async {
    final document = Document.create(
      title: title,
      notebookId: notebookId,
      now: now,
    );
    await documents().save(document);
    final pages = <DocumentPage>[];
    for (final text in texts) {
      final page = DocumentPage.create(
        documentId: document.id,
        others: pages,
        now: now,
      );
      await documents().savePage(page, text: text);
      pages.add(page);
    }
    return (document, pages);
  }

  Future<List<String>> textsOf(EntityId document, [Vault? of]) async => [
    for (final page in await documents(of).pagesOf(document))
      await documents(of).textOf(page.id),
  ];

  Future<PageLayout> addPicture(DocumentPage page) async {
    final picture = await layouts().addPicture(
      Uint8List.fromList([1, 2, 3]),
      mediaType: 'image/png',
      width: 300,
      height: 200,
    );
    final layout = PageLayout.plain
        .withPicture(picture, textBottom: 100)
        .withTextBox(textBottom: 100)
        .withDrawingBox(textBottom: 100);
    await layouts().saveLayout(page.id, layout);
    return layout;
  }

  group('PN-DOC-002 AT-002 documents', () {
    test('come back with their pages in order', () async {
      final (document, pages) = await make('Plan');
      final layout = await addPicture(pages[1]);
      vault.close();
      vault = await Vault.open(folder, FakeDeviceLock());
      final found = (await documents().find(document.id))!;
      expect((found.title, found.notebookId), ('Plan', null));
      expect(found.createdAt, document.createdAt);
      final again = await documents().pagesOf(document.id);
      expect([for (final p in again) p.id], [for (final p in pages) p.id]);
      expect(again[1].changedAt, pages[1].changedAt);
      expect(await textsOf(document.id), ['One', 'Two', 'Three']);
      // PN-DOC-010 mixed media, kept like the page of an entry.
      expect(await layouts().layoutOf(pages[1].id), layout);
      expect(await layouts().layoutOf(pages[0].id), PageLayout.plain);
      // PN-DOC-001 they aren't entries.
      final journal = SqlJournalRepository(vault.database);
      expect(await journal.page(limit: 10), isEmpty);
    });

    test('PN-DOC-005 pages can be put in another order', () async {
      final (document, pages) = await make('Plan');
      await documents().savePages(DocumentPage.reorder(pages, 2, 0));
      expect(await textsOf(document.id), ['Three', 'One', 'Two']);
    });

    test('PN-DOC-008 PN-DOC-004 AT-004 a page moves whole', () async {
      final (from, pages) = await make('From');
      final (to, others) = await make('To', texts: ['Here']);
      final layout = await addPicture(pages[1]);
      await documents().savePage(pages[1].moveTo(to.id, others));
      expect(await textsOf(from.id), ['One', 'Three']);
      expect(await textsOf(to.id), ['Here', 'Two']);
      expect((await documents().findPage(pages[1].id))!.documentId, to.id);
      expect(await layouts().layoutOf(pages[1].id), layout);
    });

    test('saving the same again changes nothing', () async {
      final (document, pages) = await make('Plan');
      final before = vault.database.select('SELECT * FROM changes').toString();
      await documents().save(document);
      await documents().savePage(pages[0], text: 'One');
      expect(vault.database.select('SELECT * FROM changes').toString(), before);
    });
  });

  group('PN-DOC-012 the list of documents', () {
    test('has the last changed first, with its pages counted', () async {
      final (old, oldPages) = await make('Old', now: DateTime.utc(2027));
      final (newer, _) = await make(
        'Newer',
        texts: ['x'],
        now: DateTime.utc(2027, 1, 2),
      );
      var list = await documents().list();
      expect([for (final s in list) s.document.id], [newer.id, old.id]);
      expect([for (final s in list) s.pageCount], [1, 3]);
      expect(list.last.firstPage!.id, oldPages.first.id);
      final changed = DateTime.utc(2027, 1, 3);
      await documents().savePage(oldPages[2].edit(title: 'End', now: changed));
      list = await documents().list();
      expect(list.first.document.id, old.id);
      expect(list.first.changedAt, changed);
    });

    test('AT-003 follows the notebook a document is in', () async {
      final notebook = Notebook.create(name: 'Work');
      await notebooks().save(notebook);
      final (document, _) = await make('Plan');
      Future<int> loose() async =>
          (await documents().list(onlyUnfiled: true)).length;
      Future<int> inside() async =>
          (await documents().list(notebookId: notebook.id)).length;
      expect((await loose(), await inside()), (1, 0));
      await documents().save(document.moveTo(notebook.id));
      expect((await loose(), await inside()), (0, 1));
      expect(await textsOf(document.id), ['One', 'Two', 'Three']);
      // PN-DAT-009 a document left behind is in no notebook.
      await trash().trashNotebook(notebook.id);
      expect(await loose(), 1);
      await trash().restore(notebook.id);
      expect((await loose(), await inside()), (0, 1));
      await trash().trashNotebook(notebook.id);
      await trash().deleteForever(notebook.id);
      expect(await loose(), 1);
      expect((await documents().find(document.id))!.notebookId, isNull);
    });
  });

  group('PN-HIS-010 the trash', () {
    test('PN-DOC-013 PN-DOC-014 AT-007 takes a document with its '
        'pages', () async {
      final (document, pages) = await make('Plan');
      await trash().trashDocument(document.id);
      expect(await documents().list(), isEmpty);
      expect(await documents().find(document.id), isNull);
      expect(await documents().pagesOf(document.id), isEmpty);
      expect(await documents().findPage(pages.first.id), isNull);
      final item = (await trash().list()).single;
      expect((item.id, item.document!.title), (document.id, 'Plan'));
      expect(item.pageCount, 3);
      await trash().restore(document.id);
      expect(await textsOf(document.id), ['One', 'Two', 'Three']);
    });

    test('PN-DOC-005 takes one page, which goes back in its place', () async {
      final (document, pages) = await make('Plan');
      await trash().trashPage(pages[1].id);
      expect(await textsOf(document.id), ['One', 'Three']);
      expect((await documents().list()).single.pageCount, 2);
      final item = (await trash().list()).single;
      expect((item.id, item.document!.id), (pages[1].id, document.id));
      await trash().restore(pages[1].id);
      expect(await textsOf(document.id), ['One', 'Two', 'Three']);
    });

    test('hides a page while its document is there too', () async {
      final (document, pages) = await make('Plan');
      await trash().trashPage(pages[1].id);
      await trash().trashDocument(document.id);
      final item = (await trash().list()).single;
      expect((item.id, item.pageCount), (document.id, 2));
      await trash().restore(document.id);
      // The page is still in the trash, on its own.
      expect((await trash().list()).single.id, pages[1].id);
      expect(await textsOf(document.id), ['One', 'Three']);
    });

    test('deletes a document for good with all its pages', () async {
      final (document, pages) = await make('Plan');
      await addPicture(pages[0]);
      await trash().trashPage(pages[1].id);
      await trash().trashDocument(document.id);
      await trash().deleteForever(document.id);
      expect(await trash().list(), isEmpty);
      for (final table in [
        'documents',
        'document_pages',
        'surfaces',
        'blocks',
        'attachments',
      ]) {
        expect(count(table), 0, reason: table);
      }
      expect(count('entities', "state = 'purged'"), 5);
    });

    test('deletes one page for good, and empties', () async {
      final (document, pages) = await make('Plan');
      await trash().trashPage(pages[1].id);
      await trash().deleteForever(pages[1].id);
      expect(await textsOf(document.id), ['One', 'Three']);
      await trash().trashPage(pages[0].id);
      await trash().trashDocument(document.id);
      await trash().empty();
      expect(count('document_pages'), 0);
      expect(count('entities', "state = 'trashed'"), 0);
    });

    test('PN-DAT-037 takes the chosen documents of a notebook', () async {
      final notebook = Notebook.create(name: 'Work');
      await notebooks().save(notebook);
      final (goes, _) = await make('Goes', notebookId: notebook.id);
      final (stays, _) = await make('Stays', notebookId: notebook.id);
      final (elsewhere, _) = await make('Elsewhere');
      await trash().trashNotebook(
        notebook.id,
        documents: {goes.id, elsewhere.id},
      );
      final item = (await trash().list()).single;
      expect((item.entryCount, item.documentCount), (0, 1));
      expect(
        {for (final s in await documents().list()) s.document.id},
        {stays.id, elsewhere.id},
      );
      await trash().restore(notebook.id);
      expect(await documents().list(notebookId: notebook.id), hasLength(2));
      await trash().trashNotebook(notebook.id, documents: {goes.id});
      await trash().deleteForever(notebook.id);
      expect(count('documents'), 2);
      expect(count('document_pages'), 6);
    });
  });

  group('PN-EXP-010 PN-SYN-010 a backup', () {
    late Directory other;
    late Vault phone;

    setUp(() async {
      other = Directory.systemTemp.createTempSync('documents_test');
      phone = await Vault.open(other, FakeDeviceLock(2));
      // So that restoring adds to what is there.
      await notebooks(phone).save(Notebook.create(name: 'Here already'));
    });
    tearDown(() {
      phone.close();
      other.deleteSync(recursive: true);
    });

    Future<MergeResult> copy(Vault from, Vault to) async {
      final file = File('${folder.path}/copy.mindscribe');
      if (file.existsSync()) file.deleteSync();
      await from.backups.make(file, 'a long password');
      return to.backups.restore(file, 'a long password');
    }

    void expectSound(Vault of) =>
        expect(of.database.select('PRAGMA foreign_key_check'), isEmpty);

    test('brings documents with their pages and pictures', () async {
      final (document, pages) = await make('Plan');
      final layout = await addPicture(pages[1]);
      final result = await copy(vault, phone);
      expect(result.addedDocuments, 1);
      expect(await textsOf(document.id, phone), ['One', 'Two', 'Three']);
      expect(await layouts(phone).layoutOf(pages[1].id), layout);
      final piece = layout.pictures.single;
      expect(await layouts(phone).pictureBytes(piece.pictureId!), [1, 2, 3]);
      expect((await copy(vault, phone)).addedDocuments, 0);
      expectSound(phone);
    });

    test('keeps pages written on both devices', () async {
      final (document, pages) = await make('Plan');
      await copy(vault, phone);
      await documents().savePage(pages[0], text: 'PC');
      await documents(phone).savePage(pages[1], text: 'Phone');
      final added = DocumentPage.create(documentId: document.id, others: pages);
      await documents(phone).savePage(added, text: 'Four');
      await documents().save(document.rename('New plan'));
      await copy(phone, vault);
      await copy(vault, phone);
      for (final each in [vault, phone]) {
        expect(await textsOf(document.id, each), [
          'PC',
          'Phone',
          'Three',
          'Four',
        ]);
        expect((await documents(each).find(document.id))!.title, 'New plan');
        expectSound(each);
      }
    });

    test('PN-DAT-036 passes on that one was deleted for good', () async {
      final (document, _) = await make('Plan');
      await copy(vault, phone);
      await trash().trashDocument(document.id);
      await trash().deleteForever(document.id);
      await copy(vault, phone);
      expect(await documents(phone).list(), isEmpty);
      expect(phone.database.select('SELECT id FROM document_pages'), isEmpty);
      expect(phone.database.select('SELECT id FROM blocks'), isEmpty);
      expectSound(phone);
    });

    test('an older copy does not bring a deleted one back', () async {
      final (document, _) = await make('Plan');
      await copy(vault, phone);
      await trash().trashDocument(document.id);
      await trash().deleteForever(document.id);
      await copy(phone, vault);
      expect(await documents().list(), isEmpty);
      expectSound(vault);
    });

    test('a page written after its document was deleted elsewhere is '
        'kept', () async {
      final (document, pages) = await make('Plan');
      await copy(vault, phone);
      await trash().trashDocument(document.id);
      await trash().deleteForever(document.id);
      await documents(phone).savePage(pages[1], text: 'Written later');
      // Both ways round.
      await copy(vault, phone);
      expect(await textsOf(document.id, phone), ['Written later']);
      expectSound(phone);
      await copy(phone, vault);
      expect(await textsOf(document.id), ['Written later']);
      expect((await documents().list()).single.document.title, 'Plan');
      expectSound(vault);
    });

    test('a page moved to another document stays there', () async {
      final (from, pages) = await make('From');
      final (to, others) = await make('To', texts: ['Here']);
      await copy(vault, phone);
      await documents().savePage(pages[0].moveTo(to.id, others));
      await trash().trashDocument(from.id);
      await trash().deleteForever(from.id);
      await copy(vault, phone);
      expect(await textsOf(to.id, phone), ['Here', 'One']);
      expect(await documents(phone).list(), hasLength(1));
      expectSound(phone);
    });

    test('a document whose notebook was deleted here comes in none', () async {
      final notebook = Notebook.create(name: 'Work');
      await notebooks().save(notebook);
      await copy(vault, phone);
      await trash(phone).trashNotebook(notebook.id);
      await trash(phone).deleteForever(notebook.id);
      final (document, _) = await make('Plan', notebookId: notebook.id);
      await copy(vault, phone);
      final found = (await documents(phone).find(document.id))!;
      expect(found.notebookId, isNull);
      expectSound(phone);
    });
  });

  test('notes from the version before are kept', () async {
    const id = '7d0f5c0e-3a52-4b0e-9d1c-0a4c5a1b2c3d';
    const templateId = '1b0f5c0e-3a52-4b0e-9d1c-0a4c5a1b2c3e';
    final key = await FakeDeviceLock().unlock(
      File('${folder.path}/${Vault.keyFile}').readAsBytesSync(),
    );
    vault.close();
    final notes = File('${folder.path}/${Vault.databaseFile}')..deleteSync();
    final old = sqlite3.open(notes.path)
      ..execute('PRAGMA key = "${rawKey(key)}"');
    updateSchema(old, upTo: 8);
    old
      ..execute("INSERT INTO entities (id, type) VALUES ('$id', 'entry')")
      ..execute(
        'INSERT INTO entries (id, title, date, created_at) '
        "VALUES ('$id', 'Old', '2027-01-01', 1)",
      )
      ..execute(
        "INSERT INTO entities (id, type) VALUES ('$templateId', 'template')",
      )
      ..execute(
        'INSERT INTO templates (id, name, created_at, mood_spot) '
        "VALUES ('$templateId', 'Mine', 1, 'none')",
      )
      ..close();

    vault = await Vault.open(folder, FakeDeviceLock());
    final journal = SqlJournalRepository(vault.database);
    expect((await journal.page(limit: 5)).single.title, 'Old');
    final templates = SqlTemplateRepository(vault.database);
    expect((await templates.list()).single.name, 'Mine');
    final (document, _) = await make('New');
    expect(await textsOf(document.id), ['One', 'Two', 'Three']);
  });
}
