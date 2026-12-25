import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  group('PN-TBD-011 the trash reminder', () {
    final start = DateTime.utc(2026, 12, 1);
    DateTime after(int days) => start.add(Duration(days: days));

    test('waits three weeks after something went to the trash', () {
      bool due(DateTime now) =>
          isTrashReminderDue(oldest: start, notBefore: null, now: now);
      expect(due(after(20)), isFalse);
      expect(due(after(21)), isTrue);
    });

    test('never comes for an empty trash', () {
      expect(
        isTrashReminderDue(oldest: null, notBefore: null, now: after(100)),
        isFalse,
      );
    });

    test('"Not now" waits until the given moment', () {
      bool due(DateTime now) =>
          isTrashReminderDue(oldest: start, notBefore: after(42), now: now);
      expect(due(after(30)), isFalse);
      expect(due(after(42)), isTrue);
    });
  });
}
