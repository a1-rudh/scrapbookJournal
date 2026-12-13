import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  group('PN-JRN-005 journal date', () {
    test('refuses days that do not exist', () {
      expect(() => JournalDate(2026, 2, 30), throwsArgumentError);
      expect(() => JournalDate(2026, 13, 1), throwsArgumentError);
      expect(() => JournalDate(2026, 2, 29), throwsArgumentError);
      expect(JournalDate(2028, 2, 29).day, 29); // 2028 is a leap year.
    });

    test('ignores the time of day', () {
      final morning = JournalDate.fromDateTime(DateTime(2026, 12, 13, 0, 1));
      final night = JournalDate.fromDateTime(DateTime(2026, 12, 13, 23, 59));
      expect(morning, night);
      expect(morning.hashCode, night.hashCode);
    });

    test('sorts by year, then month, then day', () {
      final dates = [
        JournalDate(2027, 1, 1),
        JournalDate(2026, 12, 2),
        JournalDate(2026, 2, 28),
        JournalDate(2026, 12, 1),
      ]..sort();
      expect(dates.map((d) => '$d'), [
        '2026-02-28',
        '2026-12-01',
        '2026-12-02',
        '2027-01-01',
      ]);
    });
  });
}
