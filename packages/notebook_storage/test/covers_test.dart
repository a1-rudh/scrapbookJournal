import 'dart:io';
import 'dart:typed_data';

import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';
import 'package:notebook_storage/src/connection.dart';
import 'package:notebook_storage/src/schema.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'fake_device_lock.dart';

/// One device with the app on it.
final class _Device {
  _Device(this.folder, this.vault)
    : notebooks = SqlNotebookRepository(vault.database),
      journal = SqlJournalRepository(vault.database),
      trash = SqlTrashRepository(vault.database),
      pages = SqlPageRepository(vault.database);

  final Directory folder;
  final Vault vault;
  final SqlNotebookRepository notebooks;
  final SqlJournalRepository journal;
  final SqlTrashRepository trash;
  final SqlPageRepository pages;

  static Future<_Device> start(int number) async {
    final folder = Directory.systemTemp.createTempSync('covers_test');
    final vault = await Vault.open(folder, FakeDeviceLock(number));
    addTearDown(() {
      vault.close();
      folder.deleteSync(recursive: true);
    });
    return _Device(folder, vault);
  }

  Future<Cover> cover(int seed) async {
    final picture = await pages.addPicture(
      Uint8List.fromList([for (var i = 0; i < 100; i++) (i * seed) % 256]),
      mediaType: 'image/png',
      width: 10,
      height: 20,
    );
    return Cover(pictureId: picture.id, x: 0.25, y: -0.5);
  }

  Future<bool> has(Cover cover) async =>
      await pages.pictureBytes(cover.pictureId) != null;

  int versionOf(EntityId id) =>
      vault.database
              .select("SELECT version FROM entities WHERE id = '$id'")
              .single['version']
          as int;
}

void main() {
  late _Device pc;

  setUp(() async => pc = await _Device.start(1));

  group('PN-UI-018 covers are kept', () {
    test('for a notebook, and can be moved and removed', () async {
      final notebook = Notebook.create(name: 'Calculus');
      await pc.notebooks.save(notebook);
      final cover = await pc.cover(3);
      await pc.notebooks.save(notebook.withCover(cover));
      expect((await pc.notebooks.find(notebook.id))!.cover, cover);

      // Only a real change counts as one.
      final version = pc.versionOf(notebook.id);
      await pc.notebooks.save(notebook.withCover(cover));
      expect(pc.versionOf(notebook.id), version);

      final moved = Cover(pictureId: cover.pictureId, x: 1);
      await pc.notebooks.save(notebook.withCover(moved));
      expect((await pc.notebooks.list()).single.cover, moved);
      expect(pc.versionOf(notebook.id), greaterThan(version));

      await pc.notebooks.save(notebook);
      expect((await pc.notebooks.find(notebook.id))!.cover, isNull);
    });

    test('for an entry, and can be moved and removed', () async {
      final cover = await pc.cover(3);
      final entry = JournalEntry.create(text: 'Hampi').withCover(cover);
      await pc.journal.save(entry);
      expect((await pc.journal.find(entry.id))!.cover, cover);
      expect((await pc.journal.page(limit: 5)).single.cover, cover);

      final version = pc.versionOf(entry.id);
      await pc.journal.save(entry);
      expect(pc.versionOf(entry.id), version);

      final moved = Cover(pictureId: cover.pictureId, y: 1);
      await pc.journal.save(entry.withCover(moved));
      expect((await pc.journal.find(entry.id))!.cover, moved);
      await pc.journal.save(entry.withCover(null));
      expect((await pc.journal.find(entry.id))!.cover, isNull);
    });
  });

  group('PN-DAT-023 PN-DAT-024 deleting for good', () {
    test('keeps a picture that is still a cover', () async {
      final onNotebook = await pc.cover(1);
      final onEntry = await pc.cover(2);
      final unused = await pc.cover(3);
      await pc.notebooks.save(
        Notebook.create(name: 'Kept').withCover(onNotebook),
      );
      await pc.journal.save(
        JournalEntry.create(text: 'Kept').withCover(onEntry),
      );
      final gone = JournalEntry.create(text: 'Gone').withCover(unused);
      await pc.journal.save(gone);

      await pc.trash.trashEntry(gone.id);
      expect(await pc.has(unused), isTrue);
      await pc.trash.deleteForever(gone.id);
      expect(await pc.has(unused), isFalse);
      expect(await pc.has(onNotebook), isTrue);
      expect(await pc.has(onEntry), isTrue);
    });

    test("removes a notebook's cover with it", () async {
      final cover = await pc.cover(1);
      final notebook = Notebook.create(name: 'Gone').withCover(cover);
      await pc.notebooks.save(notebook);
      await pc.trash.trashNotebook(notebook.id);
      expect(await pc.has(cover), isTrue);
      await pc.trash.restore(notebook.id);
      expect((await pc.notebooks.find(notebook.id))!.cover, cover);

      await pc.trash.trashNotebook(notebook.id);
      await pc.trash.deleteForever(notebook.id);
      expect(await pc.has(cover), isFalse);
    });
  });

  group('PN-EXP-010 a backup', () {
    const password = 'a long password';

    test('brings covers to a device that has other notes', () async {
      final phone = await _Device.start(2);
      await phone.journal.save(JournalEntry.create(text: 'Here already'));

      final notebook = Notebook.create(name: 'Calculus');
      final entry = JournalEntry.create(text: 'Hampi');
      await pc.notebooks.save(notebook);
      await pc.journal.save(entry);
      final file = File('${pc.folder.path}/one.mindscribe');
      await pc.vault.backups.make(file, password);
      await phone.vault.backups.restore(file, password);

      // Now both have the notes, and the newer copy has covers.
      final first = await pc.cover(1), second = await pc.cover(2);
      await pc.notebooks.save(notebook.withCover(first));
      await pc.journal.save(entry.withCover(second));
      final newer = File('${pc.folder.path}/two.mindscribe');
      await pc.vault.backups.make(newer, password);
      await phone.vault.backups.restore(newer, password);

      expect((await phone.notebooks.find(notebook.id))!.cover, first);
      expect((await phone.journal.find(entry.id))!.cover, second);
      expect(await phone.has(first), isTrue);
      expect(await phone.has(second), isTrue);
    });
  });

  test('notes from the version before are kept and can have covers', () async {
    const book = '7d0f5c0e-3a52-4b0e-9d1c-0a4c5a1b2c3d';
    const page = '7d0f5c0e-3a52-4b0e-9d1c-0a4c5a1b2c3e';
    final folder = Directory.systemTemp.createTempSync('covers_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final lock = FakeDeviceLock();
    (await Vault.open(folder, lock)).close();
    final notes = File('${folder.path}/${Vault.databaseFile}')..deleteSync();
    final key = await lock.unlock(
      File('${folder.path}/${Vault.keyFile}').readAsBytesSync(),
    );
    final old = sqlite3.open(notes.path)
      ..execute('PRAGMA key = "${rawKey(key)}"');
    updateSchema(old, upTo: 5);
    old
      ..execute(
        "INSERT INTO entities (id, type) VALUES ('$book', 'notebook'), "
        "('$page', 'entry')",
      )
      ..execute(
        'INSERT INTO notebooks (id, name, created_at, is_pinned, position) '
        "VALUES ('$book', 'Old book', 1, 1, 7)",
      )
      ..execute(
        'INSERT INTO entries (id, title, date, created_at, notebook_id, mood) '
        "VALUES ('$page', 'Old page', '2026-12-01', 1, '$book', 'good')",
      )
      ..close();

    final vault = await Vault.open(folder, lock);
    addTearDown(vault.close);
    final device = _Device(folder, vault);
    final notebook = (await device.notebooks.list()).single;
    final entry = (await device.journal.page(limit: 5)).single;
    expect(
      (notebook.name, notebook.isPinned, notebook.position),
      ('Old book', true, 7),
    );
    expect((entry.title, entry.mood), ('Old page', Mood.good));
    expect(notebook.cover, isNull);
    expect(entry.cover, isNull);

    final cover = await device.cover(1);
    await device.notebooks.save(notebook.withCover(cover));
    expect((await device.notebooks.list()).single.cover, cover);
  });
}
