import '../journal/journal_entry.dart';
import '../page/page_layout.dart';

/// What a new entry can start from (PN-UI-009): one that comes with the app or
/// one the owner made.
abstract interface class EntryTemplate {
  /// Also the title a new entry starts with.
  String get name;

  /// Whether, and where, the entry asks for a mood.
  MoodSpot get moodSpot;

  /// What the entry's own writing starts with.
  String get startText;

  /// A new page, with ids of its own (PN-DAT-027).
  PageLayout newPage();
}
