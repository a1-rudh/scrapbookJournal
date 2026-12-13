/// A calendar day, such as 13 December 2026, with no time or time zone.
///
/// An entry's journal date is the day it is about. It is kept apart from the
/// moment the entry was created (PN-JRN-005), so something written today can
/// be about last week.
final class JournalDate implements Comparable<JournalDate> {
  /// Throws an [ArgumentError] if the day does not exist, such as 30 February.
  factory JournalDate(int year, int month, int day) {
    // DateTime turns 30 February into 1 or 2 March instead of refusing it, so
    // check that the day comes back unchanged.
    final check = DateTime.utc(year, month, day);
    if (check.year != year || check.month != month || check.day != day) {
      throw ArgumentError('Not a real calendar date.');
    }
    return JournalDate._(year, month, day);
  }

  const JournalDate._(this.year, this.month, this.day);

  /// The day shown by [moment], in whichever time zone [moment] is in.
  ///
  /// For today's date, pass `DateTime.now()`.
  factory JournalDate.fromDateTime(DateTime moment) =>
      JournalDate._(moment.year, moment.month, moment.day);

  final int year;
  final int month;
  final int day;

  @override
  int compareTo(JournalDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      other is JournalDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  /// Text form, such as `2026-12-13`.
  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';
}
