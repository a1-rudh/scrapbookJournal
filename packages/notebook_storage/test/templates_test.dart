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
    folder = Directory.systemTemp.createTempSync('templates_test');
    vault = await Vault.open(folder, FakeDeviceLock());
  });
  tearDown(() {
    vault.close();
    folder.deleteSync(recursive: true);
  });

  test('PN-UI-009 a page from a template comes back as it was', () async {
    for (final template in builtInTemplates) {
      final entry = JournalEntry.create(
        title: template.name,
        moodSpot: template.moodSpot,
      );
      final page = template.newPage();
      await SqlJournalRepository(vault.database).save(entry);
      await SqlPageRepository(vault.database).saveLayout(entry.id, page);
      vault.close();
      vault = await Vault.open(folder, FakeDeviceLock());

      final journal = SqlJournalRepository(vault.database);
      expect((await journal.find(entry.id))!.moodSpot, template.moodSpot);
      expect(await SqlPageRepository(vault.database).layoutOf(entry.id), page);
    }
  });

  test('a spot keeps the picture put in it, and an empty one deletes '
      'nothing', () async {
    final journal = SqlJournalRepository(vault.database);
    final pages = SqlPageRepository(vault.database);
    final trash = SqlTrashRepository(vault.database);
    final entry = JournalEntry.create(title: 'Dear diary');
    final empty = JournalEntry.create(title: 'Empty spot');
    await journal.save(entry);
    await journal.save(empty);
    final template = builtInTemplates.firstWhere((t) => t.id == 'dear_diary');
    final page = template.newPage();
    await pages.saveLayout(empty.id, template.newPage());
    final picture = await pages.addPicture(
      Uint8List.fromList([1, 2, 3]),
      mediaType: 'image/png',
      width: 300,
      height: 200,
    );
    final filled = page.updatePiece(page.pictures.single.fill(picture));
    await pages.saveLayout(entry.id, filled);
    expect(await pages.layoutOf(entry.id), filled);

    // Deleting another entry for good leaves a picture that is in use.
    await trash.trashEntry(empty.id);
    await trash.deleteForever(empty.id);
    expect(await pages.pictureBytes(picture.id), isNotNull);
  });

  test('notes from the version before are kept', () async {
    const id = '7d0f5c0e-3a52-4b0e-9d1c-0a4c5a1b2c3d';
    final key = await FakeDeviceLock().unlock(
      File('${folder.path}/${Vault.keyFile}').readAsBytesSync(),
    );
    vault.close();
    final notes = File('${folder.path}/${Vault.databaseFile}')..deleteSync();
    final old = sqlite3.open(notes.path)
      ..execute('PRAGMA key = "${rawKey(key)}"');
    updateSchema(old, upTo: 6);
    old
      ..execute("INSERT INTO entities (id, type) VALUES ('$id', 'entry')")
      ..execute(
        'INSERT INTO entries (id, title, date, created_at, mood) '
        "VALUES ('$id', 'Old', '2026-12-01', 1, 'low')",
      )
      ..close();

    vault = await Vault.open(folder, FakeDeviceLock());
    final entry = (await SqlJournalRepository(
      vault.database,
    ).page(limit: 5)).single;
    expect((entry.title, entry.mood), ('Old', Mood.low));
    expect(entry.moodSpot, MoodSpot.tools);
  });

  test('PN-EXP-010 a backup brings pages from templates', () async {
    final template = builtInTemplates.first;
    final entry = JournalEntry.create(
      title: template.name,
      moodSpot: template.moodSpot,
    );
    final page = template.newPage();
    await SqlJournalRepository(vault.database).save(entry);
    await SqlPageRepository(vault.database).saveLayout(entry.id, page);
    final file = File('${folder.path}/copy.mindscribe');
    await vault.backups.make(file, 'a long password');

    final other = Directory.systemTemp.createTempSync('templates_test');
    final phone = await Vault.open(other, FakeDeviceLock(2));
    addTearDown(() {
      phone.close();
      other.deleteSync(recursive: true);
    });
    final journal = SqlJournalRepository(phone.database);
    await journal.save(JournalEntry.create(text: 'Here already'));
    await phone.backups.restore(file, 'a long password');
    expect((await journal.find(entry.id))!.moodSpot, template.moodSpot);
    expect(await SqlPageRepository(phone.database).layoutOf(entry.id), page);
  });
}
