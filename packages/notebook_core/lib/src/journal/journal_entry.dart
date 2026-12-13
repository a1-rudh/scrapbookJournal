import '../identity/entity_id.dart';
import 'journal_date.dart';

/// One journal entry. Any number of entries can share a [date] (PN-JRN-002).
///
/// Like a notebook, an entry never changes in place: [edit] and [moveTo]
/// return a new copy with the same [id].
final class JournalEntry {
  /// Rebuilds an entry that already exists, for example from storage.
  /// For a new one, use [JournalEntry.create].
  const JournalEntry({
    required this.id,
    required this.title,
    required this.text,
    required this.date,
    required this.createdAt,
    this.notebookId,
  });

  /// Makes a new entry with a new [id].
  ///
  /// Without a [date], the entry is dated today. Without a [notebookId], it
  /// is in no notebook (PN-DAT-006). [now] is for tests.
  factory JournalEntry.create({
    String title = '',
    String text = '',
    JournalDate? date,
    EntityId? notebookId,
    DateTime? now,
  }) {
    final moment = now ?? DateTime.now();
    return JournalEntry(
      id: EntityId.generate(),
      title: title,
      text: text,
      date: date ?? JournalDate.fromDateTime(moment),
      createdAt: moment.toUtc(),
      notebookId: notebookId,
    );
  }

  final EntityId id;
  final String title;
  final String text;

  /// The day the entry is about, chosen by the user (PN-JRN-005).
  final JournalDate date;

  /// The moment the entry was made. It never changes.
  final DateTime createdAt;

  /// The notebook the entry is in, or null if it is in none (PN-DAT-007).
  final EntityId? notebookId;

  /// Changes the parts that are given and keeps the rest.
  JournalEntry edit({String? title, String? text, JournalDate? date}) =>
      JournalEntry(
        id: id,
        title: title ?? this.title,
        text: text ?? this.text,
        date: date ?? this.date,
        createdAt: createdAt,
        notebookId: notebookId,
      );

  /// Moves the entry to another notebook, or out of every notebook if
  /// [newNotebookId] is null. Everything else stays the same (PN-JRN-013).
  JournalEntry moveTo(EntityId? newNotebookId) {
    return JournalEntry(
      id: id,
      title: title,
      text: text,
      date: date,
      createdAt: createdAt,
      notebookId: newNotebookId,
    );
  }

  /// Journal order: latest [date] first, then the newest entry first.
  static int compareNewestFirst(JournalEntry a, JournalEntry b) {
    final byDate = b.date.compareTo(a.date);
    if (byDate != 0) return byDate;
    final byCreation = b.createdAt.compareTo(a.createdAt);
    return byCreation != 0 ? byCreation : a.id.compareTo(b.id);
  }
}
