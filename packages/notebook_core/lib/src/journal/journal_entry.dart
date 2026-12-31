import '../identity/entity_id.dart';
import '../page/cover.dart';
import 'journal_date.dart';
import 'mood.dart';

/// Whether and where an entry asks for a mood. Mood belongs to the journal and
/// to templates about wellbeing, not to goals or study notes (owner's choice).
///
/// The names are stored, so they must never change.
enum MoodSpot {
  /// Not at all.
  none,

  /// In the tools beside the page.
  tools,

  /// On the page as well, above the writing.
  page,
}

/// One journal entry. Any number of entries can share a [date] (PN-JRN-002).
///
/// Like a notebook, an entry never changes in place. Methods such as
/// [edit] and [moveTo] return a new copy with the same [id].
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
    this.mood,
    this.upTo = '',
    this.tagIds = const {},
    this.postItNumber,
    this.cover,
    this.moodSpot = MoodSpot.tools,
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
    int? postItNumber,
    MoodSpot moodSpot = MoodSpot.tools,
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
      postItNumber: postItNumber,
      moodSpot: moodSpot,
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

  /// How it felt, or null if the user didn't say (PN-JRN-012).
  final Mood? mood;

  /// What the user was doing, in their own words and emojis, or empty
  /// (PN-JRN-015).
  final String upTo;

  /// Set if the entry came from quick capture: 1 for the first one, 2 for the
  /// next. It never changes, so the entry stays recognisable (PN-UI-016).
  final int? postItNumber;

  /// The tags on this entry, in the order they were added (PN-DAT-011).
  final Set<EntityId> tagIds;

  /// The picture on the entry's card, or null if it has none (PN-UI-018).
  final Cover? cover;

  /// Set by the template the entry started from. It never changes.
  final MoodSpot moodSpot;

  /// Changes the parts that are given and keeps the rest.
  JournalEntry edit({
    String? title,
    String? text,
    JournalDate? date,
    String? upTo,
  }) => _copy(
    title: title,
    text: text,
    date: date,
    upTo: upTo,
    notebookId: notebookId,
    mood: mood,
    cover: cover,
  );

  /// Moves the entry to another notebook, or out of every notebook if
  /// [newNotebookId] is null. Everything else stays the same (PN-JRN-013).
  JournalEntry moveTo(EntityId? newNotebookId) =>
      _copy(notebookId: newNotebookId, mood: mood, cover: cover);

  /// Sets the mood, or removes it if [newMood] is null.
  JournalEntry withMood(Mood? newMood) =>
      _copy(notebookId: notebookId, mood: newMood, cover: cover);

  /// Sets the cover picture, or removes it if [newCover] is null.
  JournalEntry withCover(Cover? newCover) =>
      _copy(notebookId: notebookId, mood: mood, cover: newCover);

  /// Replaces all the tags.
  JournalEntry withTags(Iterable<EntityId> newTagIds) => _copy(
    notebookId: notebookId,
    mood: mood,
    cover: cover,
    tagIds: Set.unmodifiable(newTagIds),
  );

  // The notebook, mood and cover can be null on purpose, so they must always
  // be given.
  JournalEntry _copy({
    required EntityId? notebookId,
    required Mood? mood,
    required Cover? cover,
    String? title,
    String? text,
    JournalDate? date,
    String? upTo,
    Set<EntityId>? tagIds,
  }) => JournalEntry(
    id: id,
    title: title ?? this.title,
    text: text ?? this.text,
    date: date ?? this.date,
    createdAt: createdAt,
    notebookId: notebookId,
    mood: mood,
    upTo: upTo ?? this.upTo,
    tagIds: tagIds ?? this.tagIds,
    postItNumber: postItNumber,
    cover: cover,
    moodSpot: moodSpot,
  );

  /// Journal order: latest [date] first, then the newest entry first.
  static int compareNewestFirst(JournalEntry a, JournalEntry b) {
    final byDate = b.date.compareTo(a.date);
    if (byDate != 0) return byDate;
    final byCreation = b.createdAt.compareTo(a.createdAt);
    return byCreation != 0 ? byCreation : a.id.compareTo(b.id);
  }
}
