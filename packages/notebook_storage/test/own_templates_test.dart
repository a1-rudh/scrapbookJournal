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
    folder = Directory.systemTemp.createTempSync('own_templates_test');
    vault = await Vault.open(folder, FakeDeviceLock());
  });

  tearDown(() {
    vault.close();
    folder.deleteSync(recursive: true);
  });

  SqlTemplateRepository templates([Vault? of]) =>
      SqlTemplateRepository((of ?? vault).database);
  SqlTrashRepository trash() => SqlTrashRepository(vault.database);

  /// How many rows [table] has.
  int count(String table, [String where = '1']) =>
      vault.database
              .select('SELECT count(*) AS n FROM $table WHERE $where')
              .single['n']
          as int;

  Future<Picture> addPicture([Vault? to]) =>
      SqlPageRepository((to ?? vault).database).addPicture(
        Uint8List.fromList([1, 2, 3]),
        mediaType: 'image/png',
        width: 300,
        height: 200,
      );

  /// A template with a box, a picture and a drawing.
  Future<(OwnTemplate, Picture)> full([String name = 'Mine']) async {
    final picture = await addPicture();
    final page = builtInTemplates
        .firstWhere((t) => t.id == 'inventors_notebook')
        .newPage()
        .withPicture(picture, textBottom: 2000);
    return (
      OwnTemplate.fromPage(
        name: name,
        page: page,
        text: 'Start here',
        keepContent: true,
        moodSpot: MoodSpot.none,
      ),
      picture,
    );
  }

  void expectSame(OwnTemplate? actual, OwnTemplate expected) {
    expect(actual, isNotNull);
    expect(actual!.id, expected.id);
    expect(actual.name, expected.name);
    expect(actual.createdAt, expected.createdAt);
    expect(actual.moodSpot, expected.moodSpot);
    expect(actual.startText, expected.startText);
    expect(actual.page, expected.page);
  }

  group("PN-UI-009 the owner's templates", () {
    test('come back as they were, by name', () async {
      final (template, _) = await full('b');
      final plain = OwnTemplate.fromPage(
        name: 'A letter',
        page: PageLayout.plain,
        text: 'Dear ...',
        keepContent: true,
      );
      await templates().save(template);
      await templates().save(plain);
      vault.close();
      vault = await Vault.open(folder, FakeDeviceLock());
      final [first, second] = await templates().list();
      expectSame(first, plain);
      expectSame(second, template);
      expectSame(await templates().find(template.id), template);
      // They aren't entries.
      final journal = SqlJournalRepository(vault.database);
      expect(await journal.page(limit: 10), isEmpty);
    });

    test('can be renamed without touching the page', () async {
      final (template, _) = await full();
      await templates().save(template);
      final before = vault.database.select('SELECT * FROM blocks').toString();
      await templates().save(template.rename('Other'));
      expect((await templates().list()).single.name, 'Other');
      expect(vault.database.select('SELECT * FROM blocks').toString(), before);
      final changes = count('changes');
      await templates().save(template.rename('Other'));
      expect(count('changes'), changes);
    });

    test('can be replaced, also by a plain page', () async {
      final (template, _) = await full();
      await templates().save(template);
      final plain = OwnTemplate.fromPage(
        name: 'Mine',
        page: PageLayout.plain,
        text: 'New',
        keepContent: true,
        replacing: template,
      );
      await templates().save(plain);
      expectSame((await templates().list()).single, plain);
      // Nothing of the old page is left behind.
      expect(count('surfaces'), 1);
      expect(count('blocks'), 1);
      expect(count('entities', "type = 'block'"), 1);
    });
  });

  group('PN-HIS-010 the trash', () {
    test('hides a template and gives it back', () async {
      final (template, _) = await full();
      await templates().save(template);
      await trash().trashTemplate(template.id);
      expect(await templates().list(), isEmpty);
      expect(await templates().find(template.id), isNull);
      final item = (await trash().list()).single;
      expect(item.id, template.id);
      expect(item.template!.name, 'Mine');
      await trash().restore(template.id);
      expectSame((await templates().list()).single, template);
    });

    test('deletes it for good with its page and its picture', () async {
      final (template, picture) = await full();
      await templates().save(template);
      await trash().trashTemplate(template.id);
      await trash().deleteForever(template.id);
      expect(await trash().list(), isEmpty);
      for (final table in ['templates', 'surfaces', 'blocks', 'attachments']) {
        expect(count(table), 0, reason: table);
      }
      final pages = SqlPageRepository(vault.database);
      expect(await pages.pictureBytes(picture.id), isNull);
    });

    test('PN-DAT-023 keeps a picture that a template still shows', () async {
      final (template, picture) = await full();
      await templates().save(template);
      final journal = SqlJournalRepository(vault.database);
      final pages = SqlPageRepository(vault.database);
      final entry = JournalEntry.create(title: 'Same picture');
      await journal.save(entry);
      await pages.saveLayout(entry.id, template.newPage());
      await trash().trashEntry(entry.id);
      await trash().deleteForever(entry.id);
      expect(await pages.pictureBytes(picture.id), isNotNull);
      expectSame((await templates().list()).single, template);
    });
  });

  group('PN-EXP-010 PN-SYN-010 a backup', () {
    late Directory other;
    late Vault phone;
    late File file;

    setUp(() async {
      file = File('${folder.path}/copy.mindscribe');
      other = Directory.systemTemp.createTempSync('own_templates_test');
      phone = await Vault.open(other, FakeDeviceLock(2));
    });
    tearDown(() {
      phone.close();
      other.deleteSync(recursive: true);
    });

    Future<void> bring() async {
      if (file.existsSync()) file.deleteSync();
      await vault.backups.make(file, 'a long password');
      await phone.backups.restore(file, 'a long password');
    }

    test('brings templates with their pictures', () async {
      final (template, picture) = await full();
      await templates().save(template);
      // Both with and without notes already there.
      await SqlJournalRepository(
        phone.database,
      ).save(JournalEntry.create(text: 'Here already'));
      await bring();
      expectSame((await templates(phone).list()).single, template);
      final pages = SqlPageRepository(phone.database);
      expect(await pages.pictureBytes(picture.id), [1, 2, 3]);
    });

    test('takes the copy that changed last, as a whole', () async {
      final (template, _) = await full();
      await templates().save(template);
      await bring();
      final next = OwnTemplate.fromPage(
        name: 'Newer',
        page: PageLayout.plain,
        text: 'New',
        keepContent: true,
        replacing: template,
      );
      await templates().save(next);
      await bring();
      expectSame((await templates(phone).list()).single, next);
    });

    test('changes nothing with an older copy', () async {
      final (template, _) = await full();
      await templates().save(template);
      await bring();
      final newer = template.rename('Newer');
      await templates(phone).save(newer);
      await bring();
      expectSame((await templates(phone).list()).single, newer);
    });

    test('PN-DAT-036 passes on that one was deleted for good', () async {
      final (template, _) = await full();
      await templates().save(template);
      await bring();
      await trash().trashTemplate(template.id);
      await trash().deleteForever(template.id);
      await bring();
      expect(await templates(phone).list(), isEmpty);
      expect(
        phone.database.select('SELECT id FROM blocks'),
        isEmpty,
        reason: 'its page goes too',
      );
    });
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
    updateSchema(old, upTo: 7);
    old
      ..execute("INSERT INTO entities (id, type) VALUES ('$id', 'entry')")
      ..execute(
        'INSERT INTO entries (id, title, date, created_at, mood_spot) '
        "VALUES ('$id', 'Old', '2027-01-01', 1, 'none')",
      )
      ..close();

    vault = await Vault.open(folder, FakeDeviceLock());
    final entry = (await SqlJournalRepository(
      vault.database,
    ).page(limit: 5)).single;
    expect((entry.title, entry.moodSpot), ('Old', MoodSpot.none));
    final (template, _) = await full();
    await templates().save(template);
    expectSame((await templates().list()).single, template);
  });
}
