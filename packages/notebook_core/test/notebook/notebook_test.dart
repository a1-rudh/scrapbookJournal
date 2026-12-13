import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  group('PN-DAT-001 notebook identity', () {
    test('each new notebook gets its own id', () {
      final a = Notebook.create(name: 'Travel');
      final b = Notebook.create(name: 'Travel');
      expect(a.id, isNot(b.id));
    });

    test('rename, pin and archive keep the id and creation time', () {
      final before = Notebook.create(name: 'Travel');
      final after = before.rename('Trips').pin().archive();
      expect(after.id, before.id);
      expect(after.createdAt, before.createdAt);
      expect(after.name, 'Trips');
      expect(after.isPinned, isTrue);
      expect(after.isArchived, isTrue);
      expect(before.name, 'Travel', reason: 'the original is unchanged');
    });
  });

  test('unpin and restore undo pin and archive', () {
    final notebook = Notebook.create(name: 'Travel').pin().archive();
    expect(notebook.restore().isArchived, isFalse);
    expect(notebook.restore().isPinned, isTrue);
    expect(notebook.unpin().isPinned, isFalse);
  });

  test('a name is trimmed and cannot be blank', () {
    expect(Notebook.create(name: '  Travel ').name, 'Travel');
    expect(() => Notebook.create(name: '  '), throwsArgumentError);
    expect(
      () => Notebook.create(name: 'Travel').rename(''),
      throwsArgumentError,
    );
  });

  test('the dashboard shows pinned notebooks first, then the newest', () {
    Notebook made(String name, int day) =>
        Notebook.create(name: name, now: DateTime.utc(2026, 1, day));
    final notebooks = [made('old', 1), made('new', 3), made('pinned', 2).pin()]
      ..sort(Notebook.compareForDashboard);
    expect(notebooks.map((n) => n.name), ['pinned', 'new', 'old']);
  });
}
