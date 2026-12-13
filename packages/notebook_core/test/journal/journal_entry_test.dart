import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  test('PN-JRN-002 several entries can share a date', () {
    final date = JournalDate(2026, 12, 13);
    final a = JournalEntry.create(text: 'Morning', date: date);
    final b = JournalEntry.create(text: 'Evening', date: date);
    expect(a.date, b.date);
    expect(a.id, isNot(b.id));
  });

  group('PN-JRN-005 journal date is separate from creation time', () {
    final now = DateTime(2026, 12, 13, 9);

    test('an entry is dated today unless a date is given', () {
      final entry = JournalEntry.create(now: now);
      expect(entry.date, JournalDate(2026, 12, 13));
    });

    test('changing the date keeps the creation time', () {
      final entry = JournalEntry.create(text: 'Trip', now: now);
      final edited = entry.edit(date: JournalDate(2026, 12, 1));
      expect(edited.date, JournalDate(2026, 12, 1));
      expect(edited.createdAt, entry.createdAt);
      expect(edited.id, entry.id);
      expect(edited.text, 'Trip');
    });
  });

  test('PN-DAT-006 an entry can be in no notebook', () {
    expect(JournalEntry.create(text: 'Idea').notebookId, isNull);
  });

  test('editing an entry keeps its notebook', () {
    final notebookId = EntityId.generate();
    final entry = JournalEntry.create(notebookId: notebookId);
    expect(entry.edit(title: 'New').notebookId, notebookId);
  });

  group('PN-JRN-013 moving an entry', () {
    final entry = JournalEntry.create(
      title: 'Day one',
      text: 'We arrived.',
      date: JournalDate(2026, 12, 1),
      notebookId: EntityId.generate(),
    );

    void expectOnlyNotebookChanged(JournalEntry moved) {
      expect(moved.id, entry.id);
      expect(moved.title, entry.title);
      expect(moved.text, entry.text);
      expect(moved.date, entry.date);
      expect(moved.createdAt, entry.createdAt);
    }

    test('to another notebook changes only its notebook', () {
      final target = EntityId.generate();
      final moved = entry.moveTo(target);
      expect(moved.notebookId, target);
      expectOnlyNotebookChanged(moved);
    });

    test('out of every notebook changes only its notebook', () {
      final moved = entry.moveTo(null);
      expect(moved.notebookId, isNull);
      expectOnlyNotebookChanged(moved);
    });
  });

  test('PN-JRN-009 the journal shows the latest date first', () {
    JournalEntry made(String title, int day, int hour) => JournalEntry.create(
      title: title,
      date: JournalDate(2026, 12, day),
      now: DateTime.utc(2026, 12, 20, hour),
    );
    final entries = [
      made('older day', 1, 12),
      made('early', 2, 8),
      made('late', 2, 18),
    ]..sort(JournalEntry.compareNewestFirst);
    expect(entries.map((e) => e.title), ['late', 'early', 'older day']);
  });
}
