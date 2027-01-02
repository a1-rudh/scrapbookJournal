import 'dart:io';

import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';
import 'package:test/test.dart';

import 'fake_device_lock.dart';

void main() {
  late Directory folder;
  late Vault vault;
  late SqlJournalRepository journal;
  late SqlPageRepository pages;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('text_format_test');
    vault = await Vault.open(folder, FakeDeviceLock());
    journal = SqlJournalRepository(vault.database);
    pages = SqlPageRepository(vault.database);
  });

  tearDown(() {
    vault.close();
    folder.deleteSync(recursive: true);
  });

  const text = 'Parts\nMotors\nOrder the belt';
  final format = TextFormat(
    lines: {
      0: const LineFormat(kind: LineKind.heading2),
      1: const LineFormat(kind: LineKind.bullet, indent: 1),
      2: const LineFormat(kind: LineKind.check, isDone: true),
    },
    marks: [
      (start: 6, end: 12, mark: TextMark.bold),
      (start: 8, end: 20, mark: TextMark.underline),
    ],
  );

  int version(String type) =>
      vault.database.select(
            'SELECT sum(version) AS n FROM entities WHERE type = ?',
            [type],
          ).single['n']
          as int;

  group('PN-EDT-001 PN-EDT-002 formatting is kept', () {
    test('on a plain page, which stays plain', () async {
      final entry = JournalEntry.create(text: text);
      await journal.save(entry);
      await pages.saveLayout(entry.id, PageLayout.plain.formatWriting(format));

      final page = await pages.layoutOf(entry.id);
      expect(page.writingFormat, format);
      expect(page.isScrapbook, isFalse);
      // The words themselves have no symbols in them.
      expect((await journal.find(entry.id))?.text, text);
    });

    test('in the writing and the boxes of a scrapbook page', () async {
      final entry = JournalEntry.create(text: text);
      await journal.save(entry);
      var page = PageLayout.plain
          .formatWriting(format)
          .withTextBox(textBottom: 100);
      page = page.updateBox(page.boxes.single.withText(text, format));
      await pages.saveLayout(entry.id, page);
      expect(await pages.layoutOf(entry.id), page);

      // Changing the look of the writing leaves its formatting alone.
      page = page.styleWriting(const BoxStyle(label: 'Robot'));
      await pages.saveLayout(entry.id, page);
      expect(await pages.layoutOf(entry.id), page);
    });

    test('and can be taken off again', () async {
      final entry = JournalEntry.create(text: text);
      await journal.save(entry);
      await pages.saveLayout(entry.id, PageLayout.plain.formatWriting(format));
      await pages.saveLayout(entry.id, PageLayout.plain);
      expect(await pages.layoutOf(entry.id), PageLayout.plain);
    });

    test('and does not spread when shorter text grows again', () async {
      MarkedRange bold(int end) => (start: 0, end: end, mark: TextMark.bold);
      final entry = JournalEntry.create(text: 'Ten letter');
      await journal.save(entry);
      await pages.saveLayout(
        entry.id,
        PageLayout.plain.formatWriting(TextFormat(marks: [bold(10)])),
      );
      // Half of it is deleted, and then more is written that isn't bold.
      final short = TextFormat(marks: [bold(5)]);
      await journal.save(entry.edit(title: '', text: 'Ten l'));
      await pages.saveLayout(entry.id, PageLayout.plain.formatWriting(short));
      await journal.save(entry.edit(title: '', text: 'Ten l and more'));
      expect((await pages.layoutOf(entry.id)).writingFormat, short);
    });

    test('and saving the same again is not a change', () async {
      final entry = JournalEntry.create(text: text);
      await journal.save(entry);
      final page = PageLayout.plain.formatWriting(format);
      await pages.saveLayout(entry.id, page);
      final before = version('block');
      await pages.saveLayout(entry.id, page);
      expect(version('block'), before);
    });

    test('in the owner\'s templates', () async {
      final templates = SqlTemplateRepository(vault.database);
      final template = OwnTemplate.fromPage(
        name: 'Parts',
        page: PageLayout.plain.formatWriting(format),
        text: text,
        keepContent: true,
      );
      await templates.save(template);
      final found = await templates.find(template.id);
      expect(found?.newPage().writingFormat, format);
    });
  });

  test('PN-EXP-010 formatting comes back from a backup', () async {
    final entry = JournalEntry.create(text: text);
    await journal.save(entry);
    await pages.saveLayout(entry.id, PageLayout.plain.formatWriting(format));
    final file = File('${folder.path}/a.backup');
    await vault.backups.make(file, 'a long password');

    final other = Directory.systemTemp.createTempSync('text_format_other');
    final second = await Vault.open(other, FakeDeviceLock(2));
    addTearDown(() {
      second.close();
      other.deleteSync(recursive: true);
    });
    await second.backups.restore(file, 'a long password');
    final page = await SqlPageRepository(second.database).layoutOf(entry.id);
    expect(page.writingFormat, format);
  });

  test('a kind or mark from a newer version is shown as plain', () async {
    final entry = JournalEntry.create(text: text);
    await journal.save(entry);
    vault.database.execute(
      "UPDATE blocks SET payload = json_set(payload, '\$.format', json(?))",
      [
        '{"lines":[{"line":0,"kind":"banner"},{"line":1,"kind":"quote"}],'
            '"marks":[{"from":0,"to":3,"mark":"glow"}]}',
      ],
    );
    expect(
      (await pages.layoutOf(entry.id)).writingFormat,
      TextFormat(lines: {1: const LineFormat(kind: LineKind.quote)}),
    );
  });
}
