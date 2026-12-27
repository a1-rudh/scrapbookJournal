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
  late SqlJournalRepository journal;
  late SqlPageRepository pages;
  late SqlTrashRepository trash;

  Future<void> open() async {
    vault = await Vault.open(folder, FakeDeviceLock());
    journal = SqlJournalRepository(vault.database);
    pages = SqlPageRepository(vault.database);
    trash = SqlTrashRepository(vault.database);
  }

  Future<void> reopen() async {
    vault.close();
    await open();
  }

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('pages_test');
    await open();
  });
  tearDown(() {
    vault.close();
    folder.deleteSync(recursive: true);
  });

  /// Made-up bytes. The storage doesn't look inside a picture.
  Uint8List bytes(int seed, [int length = 3000]) =>
      Uint8List.fromList([for (var i = 0; i < length; i++) (i * seed) % 256]);

  Future<Picture> addPicture(int seed) => pages.addPicture(
    bytes(seed),
    mediaType: 'image/jpeg',
    width: 1200,
    height: 800,
  );

  int count(String sql) =>
      vault.database.select(sql).single.values.single! as int;

  /// The moment of the latest change to anything that is part of [entry].
  int lastChange(JournalEntry entry) => count('''
    SELECT max(c.changed_at) FROM changes c WHERE c.entity_id IN (
      SELECT id FROM surfaces WHERE owner_id = '${entry.id}'
      UNION SELECT b.id FROM blocks b JOIN surfaces s ON s.id = b.surface_id
      WHERE s.owner_id = '${entry.id}')''');

  group('PN-DAT-030 a scrapbook page keeps its layout', () {
    test('PN-DAT-020 and its pictures, exactly as they were added', () async {
      final entry = JournalEntry.create(title: 'Trip', text: 'Sea');
      await journal.save(entry);
      final picture = await addPicture(7);
      final layout = PageLayout.plain
          .withPicture(picture, textBottom: 120)
          .placeWriting(
            const Placement(x: 10, y: 20, width: 500, height: 0, z: 3),
          );
      await pages.saveLayout(entry.id, layout);
      await reopen();

      expect(await pages.layoutOf(entry.id), layout);
      expect(await pages.pictureBytes(picture.id), bytes(7));
      // The writing is untouched.
      final found = (await journal.find(entry.id))!;
      expect((found.title, found.text), ('Trip', 'Sea'));
    });

    test('an entry without pictures is plain writing', () async {
      final entry = JournalEntry.create(text: 'Just words');
      await journal.save(entry);
      expect(await pages.layoutOf(entry.id), PageLayout.plain);
      expect(await pages.layoutOf(EntityId.generate()), PageLayout.plain);
      expect(await pages.pictureBytes(EntityId.generate()), isNull);
    });

    test('an entry must be saved first', () async {
      await expectLater(
        pages.saveLayout(
          EntityId.generate(),
          PageLayout.plain.withPicture(await addPicture(1), textBottom: 0),
        ),
        throwsStateError,
      );
    });

    test('moving a picture changes only it', () async {
      final entry = JournalEntry.create(text: 'Words');
      await journal.save(entry);
      final layout = PageLayout.plain
          .withPicture(await addPicture(1), textBottom: 0)
          .withPicture(await addPicture(2), textBottom: 0);
      await pages.saveLayout(entry.id, layout);
      Map<Object?, Object?> versions() => {
        for (final row in vault.database.select(
          "SELECT id, version FROM entities WHERE type IN ('block', 'surface')",
        ))
          row['id']: row['version'],
      };
      final before = versions();

      // Saving the same layout again changes nothing.
      await pages.saveLayout(entry.id, layout);
      expect(versions(), before);

      final moved = layout.pictures.first;
      await pages.saveLayout(
        entry.id,
        layout.updatePiece(moved.place(moved.placement.moveBy(30, 40))),
      );
      final after = versions();
      expect(
        [
          for (final id in after.keys)
            if (after[id] != before[id]) id,
        ],
        ['${moved.id}'],
      );
    });
  });

  group('PN-EDT-019 the reading order', () {
    test('keeps boxes and pictures in the order they were added', () async {
      final entry = JournalEntry.create(text: 'Words');
      await journal.save(entry);
      final layout = PageLayout.plain
          .withTextBox(textBottom: 0)
          .withPicture(await addPicture(1), textBottom: 0)
          .withTextBox(textBottom: 0);
      await pages.saveLayout(entry.id, layout);
      await reopen();
      final found = await pages.layoutOf(entry.id);
      expect(found.readingOrder, [
        null,
        layout.boxes.first.id,
        layout.pictures.single.id,
        layout.boxes.last.id,
      ]);
    });

    test('a box put back with Undo after a save keeps its place', () async {
      final entry = JournalEntry.create(text: 'Words');
      await journal.save(entry);
      final layout = PageLayout.plain
          .withTextBox(textBottom: 0)
          .withTextBox(textBottom: 0)
          .withTextBox(textBottom: 0);
      await pages.saveLayout(entry.id, layout);
      final middle = layout.boxes[1];
      final removed = layout.removeBox(middle.id);
      await pages.saveLayout(entry.id, removed);
      await pages.saveLayout(entry.id, removed.restoreBox(middle));
      await reopen();
      expect((await pages.layoutOf(entry.id)).readingOrder, [
        null,
        for (final box in layout.boxes) box.id,
      ]);
    });

    test('keys sort between their neighbours', () {
      final keys = ['a'];
      // Add at the end many times, then fill in between.
      for (var i = 0; i < 40; i++) {
        keys.add(SqlPageRepository.between(keys.last, null));
      }
      for (var i = 0; i < 40; i++) {
        keys.insert(2, SqlPageRepository.between(keys[1], keys[2]));
      }
      expect([...keys]..sort(), keys);
      expect(keys.toSet(), hasLength(keys.length));
      expect(keys.where((key) => key.length > 1 && key.endsWith('a')), isEmpty);
    });
  });

  group('PN-EDT-010 PN-EDT-011 PN-EDT-025 drawing boxes', () {
    DrawingBox drawn(PageLayout layout) {
      final box = layout.drawings.single;
      return box
          .withStrokes([
            InkEncoding.rounded(
              const Stroke(
                tool: InkTool.pen,
                colour: 0xFF1565C0,
                width: 3,
                points: [InkPoint(10.5, 20.25, 0.4), InkPoint(200.1, 90, 0.9)],
              ),
            ),
            const Stroke(
              tool: InkTool.highlighter,
              colour: 0x66FFEB3B,
              width: 18,
              points: [InkPoint(0, 50), InkPoint(100, 50)],
            ),
          ])
          .withLabels([
            DrawingLabel(id: EntityId.generate(), x: 30, y: 40, text: 'Heart'),
          ]);
    }

    test('keep their strokes and labels exactly', () async {
      final entry = JournalEntry.create(text: 'Words');
      await journal.save(entry);
      var layout = PageLayout.plain
          .withTextBox(textBottom: 0)
          .withDrawingBox(textBottom: 0);
      layout = layout.updateDrawing(drawn(layout));
      await pages.saveLayout(entry.id, layout);
      await reopen();
      expect(await pages.layoutOf(entry.id), layout);
    });

    test('saving the same drawing again changes nothing', () async {
      final entry = JournalEntry.create(text: 'Words');
      await journal.save(entry);
      var layout = PageLayout.plain.withDrawingBox(textBottom: 0);
      layout = layout.updateDrawing(drawn(layout));
      await pages.saveLayout(entry.id, layout);
      final before = lastChange(entry);
      await Future<void>.delayed(const Duration(milliseconds: 2));
      await pages.saveLayout(entry.id, await pages.layoutOf(entry.id));
      expect(lastChange(entry), before);
    });

    test('a drawing box taken off the page is gone', () async {
      final entry = JournalEntry.create(text: 'Words');
      await journal.save(entry);
      final layout = PageLayout.plain.withDrawingBox(textBottom: 0);
      await pages.saveLayout(entry.id, layout);
      await pages.saveLayout(
        entry.id,
        layout.removeDrawing(layout.drawings.single.id),
      );
      expect(count("SELECT count(*) FROM blocks WHERE type = 'ink'"), 0);
    });
  });

  group('PN-EDT-007 text boxes', () {
    test(
      'keep their text, look and name, and the writing keeps its look',
      () async {
        final entry = JournalEntry.create(title: 'Notes', text: 'Main');
        await journal.save(entry);
        var layout = PageLayout.plain.withTextBox(textBottom: 100);
        layout = layout
            .updateBox(
              layout.boxes.single
                  .withText('print(1)')
                  .withStyle(
                    const BoxStyle(look: BoxLook.code, label: 'Python'),
                  ),
            )
            .withTextBox(textBottom: 0, at: (x: 10, y: 600))
            .styleWriting(const BoxStyle(look: BoxLook.sticky, label: 'Today'));
        await pages.saveLayout(entry.id, layout);

        // Saving the writing again keeps its look and name.
        await journal.save(entry.edit(text: 'Main, changed'));
        await reopen();

        expect(await pages.layoutOf(entry.id), layout);
        final found = (await journal.find(entry.id))!;
        expect(found.text, 'Main, changed');
        // A box is not another entry.
        expect(await journal.page(limit: 10), hasLength(1));
      },
    );

    test('PN-EDT-023 PN-EDT-024 keep their colour and language', () async {
      final entry = JournalEntry.create(text: 'Main');
      await journal.save(entry);
      var layout = PageLayout.plain.withTextBox(textBottom: 0);
      layout = layout
          .updateBox(
            layout.boxes.single.withStyle(
              const BoxStyle(
                look: BoxLook.code,
                colour: BoxColour.teal,
                language: CodeLanguage.powershell,
              ),
            ),
          )
          .styleWriting(const BoxStyle(colour: BoxColour.pink));
      await pages.saveLayout(entry.id, layout);
      final saved = lastChange(entry);
      await Future<void>.delayed(const Duration(milliseconds: 2));

      // Saving it unchanged is not a change.
      await pages.saveLayout(entry.id, layout);
      expect(lastChange(entry), saved);
      await reopen();
      expect(await pages.layoutOf(entry.id), layout);

      // Back to no colour and no language.
      final plain = layout
          .updateBox(
            layout.boxes.single.withStyle(const BoxStyle(look: BoxLook.code)),
          )
          .styleWriting(const BoxStyle());
      await pages.saveLayout(entry.id, plain);
      expect(await pages.layoutOf(entry.id), plain);
    });

    test('a box taken off the page is gone, and the page is changed', () async {
      final entry = JournalEntry.create(text: 'Main');
      await journal.save(entry);
      final layout = PageLayout.plain.withTextBox(textBottom: 0);
      await pages.saveLayout(entry.id, layout);
      final before = lastChange(entry);
      await Future<void>.delayed(const Duration(milliseconds: 2));

      await pages.saveLayout(
        entry.id,
        layout.removeBox(layout.boxes.single.id),
      );
      expect((await pages.layoutOf(entry.id)).boxes, isEmpty);
      expect(count("SELECT count(*) FROM blocks WHERE type = 'text_box'"), 0);
      expect(lastChange(entry), greaterThan(before));
    });

    test('typing in a box counts as a change to it', () async {
      final entry = JournalEntry.create(text: 'Main');
      await journal.save(entry);
      final layout = PageLayout.plain.withTextBox(textBottom: 0);
      await pages.saveLayout(entry.id, layout);
      final before = lastChange(entry);
      await Future<void>.delayed(const Duration(milliseconds: 2));

      await pages.saveLayout(
        entry.id,
        layout.updateBox(layout.boxes.single.withText('More')),
      );
      expect(lastChange(entry), greaterThan(before));
      expect((await pages.layoutOf(entry.id)).boxes.single.text, 'More');
    });
  });

  group('PN-EDT-009 a turned picture', () {
    test('keeps its turn', () async {
      final entry = JournalEntry.create(text: 'Main');
      await journal.save(entry);
      var layout = PageLayout.plain.withPicture(
        await addPicture(3),
        textBottom: 0,
      );
      final piece = layout.pictures.single;
      layout = layout.updatePiece(piece.place(piece.placement.rotateTo(30)));
      await pages.saveLayout(entry.id, layout);
      await reopen();
      expect(
        (await pages.layoutOf(entry.id)).pictures.single.placement.rotation,
        30,
      );
    });
  });

  group('PN-DAT-023 taking a picture off a page', () {
    test('keeps the picture and counts as a change', () async {
      final entry = JournalEntry.create(text: 'Words');
      await journal.save(entry);
      final picture = await addPicture(3);
      final layout = PageLayout.plain.withPicture(picture, textBottom: 0);
      await pages.saveLayout(entry.id, layout);
      final before = lastChange(entry);
      await Future<void>.delayed(const Duration(milliseconds: 2));

      await pages.saveLayout(
        entry.id,
        layout.removePiece(layout.pictures.single.id),
      );
      expect((await pages.layoutOf(entry.id)).pictures, isEmpty);
      expect(await pages.pictureBytes(picture.id), isNotNull);
      expect(lastChange(entry), greaterThan(before));
    });
  });

  group('PN-DAT-024 deleting for good', () {
    test('removes pictures no page uses, and keeps shared ones', () async {
      final kept = JournalEntry.create(text: 'Kept');
      final gone = JournalEntry.create(text: 'Gone');
      await journal.save(kept);
      await journal.save(gone);
      final shared = await addPicture(1);
      final own = await addPicture(2);
      await pages.saveLayout(
        kept.id,
        PageLayout.plain.withPicture(shared, textBottom: 0),
      );
      await pages.saveLayout(
        gone.id,
        PageLayout.plain
            .withPicture(shared, textBottom: 0)
            .withPicture(own, textBottom: 0),
      );

      await trash.trashEntry(gone.id);
      // In the trash, its pictures are still there.
      expect(await pages.pictureBytes(own.id), isNotNull);

      await trash.deleteForever(gone.id);
      expect(await pages.pictureBytes(own.id), isNull);
      expect(await pages.pictureBytes(shared.id), isNotNull);
      expect(
        count(
          "SELECT count(*) FROM entities WHERE id = '${own.id}' "
          "AND state = 'purged'",
        ),
        1,
      );
      expect(vault.database.select('PRAGMA foreign_key_check'), isEmpty);
    });
  });

  test(
    'PN-SEC-003 PN-DAT-019 a picture is encrypted and has its own id',
    () async {
      final marker = 'A picture nobody else may see. '.codeUnits;
      final picture = await pages.addPicture(
        Uint8List.fromList([for (var i = 0; i < 40; i++) ...marker]),
        mediaType: 'image/png',
        width: 10,
        height: 10,
      );
      expect(
        vault.database.select('SELECT type FROM entities WHERE id = ?', [
          picture.id.toString(),
        ]).single['type'],
        'attachment',
      );
      vault.close();

      for (final file in folder.listSync().whereType<File>()) {
        final text = String.fromCharCodes(file.readAsBytesSync());
        expect(text, isNot(contains('nobody else may see')), reason: file.path);
      }
      await open();
    },
  );

  test('a picture that is too big is refused', () async {
    await expectLater(
      pages.addPicture(
        Uint8List(PageRepository.maxPictureBytes + 1),
        mediaType: 'image/png',
        width: 1,
        height: 1,
      ),
      throwsArgumentError,
    );
    expect(count('SELECT count(*) FROM attachments'), 0);
  });

  test('notes from the version before can have pictures', () async {
    const id = '7d0f5c0e-3a52-4b0e-9d1c-0a4c5a1b2c3d';
    final lock = FakeDeviceLock();
    final key = await lock.unlock(
      File('${folder.path}/${Vault.keyFile}').readAsBytesSync(),
    );
    vault.close();
    final notes = File('${folder.path}/${Vault.databaseFile}')..deleteSync();
    for (final extra in ['-wal', '-shm']) {
      final file = File('${notes.path}$extra');
      if (file.existsSync()) file.deleteSync();
    }
    final old = sqlite3.open(notes.path)
      ..execute('PRAGMA key = "${rawKey(key)}"');
    updateSchema(old, upTo: 4);
    old
      ..execute("INSERT INTO entities (id, type) VALUES ('$id', 'entry')")
      ..execute(
        'INSERT INTO entries (id, title, date, created_at) '
        "VALUES ('$id', 'Old', '2026-12-01', 1)",
      )
      ..close();

    await open();
    final entry = (await journal.find(EntityId.parse(id)))!;
    expect(entry.title, 'Old');
    await journal.save(entry.edit(text: 'Now with a picture'));
    final layout = PageLayout.plain.withPicture(
      await addPicture(5),
      textBottom: 0,
    );
    await pages.saveLayout(entry.id, layout);
    expect(await pages.layoutOf(entry.id), layout);
  });
}
