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
    ).withMood(Mood.good).withTags([EntityId.generate()]);

    void expectOnlyNotebookChanged(JournalEntry moved) {
      expect(moved.id, entry.id);
      expect(moved.title, entry.title);
      expect(moved.text, entry.text);
      expect(moved.date, entry.date);
      expect(moved.createdAt, entry.createdAt);
      expect(moved.mood, entry.mood);
      expect(moved.tagIds, entry.tagIds);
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

  test('PN-JRN-012 a mood is optional and can be removed', () {
    final entry = JournalEntry.create(text: 'Sun');
    expect(entry.mood, isNull);
    final happy = entry.withMood(Mood.great);
    expect(happy.mood, Mood.great);
    expect(happy.edit(title: 'New').mood, Mood.great);
    expect(happy.withMood(null).mood, isNull);
  });

  test('PN-JRN-015 what the user was up to is free text', () {
    final entry = JournalEntry.create(text: 'Sun');
    expect(entry.upTo, isEmpty);
    final busy = entry.edit(upTo: '💻 Coding and ☕ coffee');
    expect(busy.upTo, '💻 Coding and ☕ coffee');
    expect(busy.withMood(Mood.good).moveTo(null).upTo, busy.upTo);
    expect(busy.edit(upTo: '').upTo, isEmpty);
  });

  test('PN-UI-016 a quick capture keeps its number through every change', () {
    expect(JournalEntry.create(text: 'Sun').postItNumber, isNull);
    final changed = JournalEntry.create(text: 'Sun', postItNumber: 3)
        .edit(title: 'Weather')
        .moveTo(EntityId.generate())
        .withMood(Mood.good)
        .withTags([EntityId.generate()]);
    expect(changed.postItNumber, 3);
  });

  test('PN-DAT-011 an entry can have several tags, each once', () {
    final (a, b) = (EntityId.generate(), EntityId.generate());
    final entry = JournalEntry.create(text: 'Sun').withTags([a, b, a]);
    expect(entry.tagIds, [a, b]);
    expect(entry.edit(text: 'Rain').tagIds, [a, b]);
    expect(entry.withTags([b]).tagIds, [b]);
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
