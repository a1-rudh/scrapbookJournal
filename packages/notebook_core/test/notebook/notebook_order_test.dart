import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  final start = DateTime.utc(2026, 12, 25);

  /// Notebooks A, B, C, D, made a day apart, so D is the newest.
  List<Notebook> make() => [
    for (final (day, name) in ['A', 'B', 'C', 'D'].indexed)
      Notebook.create(
        name: name,
        now: start.add(Duration(days: day)),
      ),
  ];

  List<String> names(Iterable<Notebook> shelf) => [
    for (final notebook in shelf) notebook.name,
  ];

  /// [shelf] after saving [changed], in dashboard order.
  List<Notebook> apply(List<Notebook> shelf, List<Notebook> changed) {
    final byId = {for (final n in shelf) n.id: n};
    for (final n in changed) {
      byId[n.id] = n;
    }
    return byId.values.toList()..sort(Notebook.compareForDashboard);
  }

  group('PN-UI-004 the owner orders notebook cards', () {
    test('the newest comes first until a card is moved', () {
      final shelf = make()..sort(Notebook.compareForDashboard);
      expect(names(shelf), ['D', 'C', 'B', 'A']);
    });

    test('pinned notebooks still come first', () {
      final [a, b, c, d] = make();
      final shelf = [a.pin(), b, c, d]..sort(Notebook.compareForDashboard);
      expect(names(shelf), ['A', 'D', 'C', 'B']);
    });

    test('moving a card changes only that card', () {
      final shelf = make()..sort(Notebook.compareForDashboard);
      final changed = Notebook.reorder(shelf, 3, 0);
      expect(names(changed), ['A']);
      expect(names(apply(shelf, changed)), ['A', 'D', 'C', 'B']);
    });

    test('moves to the end, the middle and back', () {
      var shelf = make()..sort(Notebook.compareForDashboard);
      shelf = apply(shelf, Notebook.reorder(shelf, 0, 3));
      expect(names(shelf), ['C', 'B', 'A', 'D']);
      shelf = apply(shelf, Notebook.reorder(shelf, 3, 1));
      expect(names(shelf), ['C', 'D', 'B', 'A']);
      shelf = apply(shelf, Notebook.reorder(shelf, 1, 1));
      expect(names(shelf), ['C', 'D', 'B', 'A']);
    });

    test('keeps working when places get close together', () {
      var shelf = make()..sort(Notebook.compareForDashboard);
      // Squeezing a card between the same two cards halves the gap each
      // time, until the places have to be numbered again.
      var renumbered = false;
      for (var i = 0; i < 200; i++) {
        final changed = Notebook.reorder(shelf, 3, 1);
        renumbered |= changed.length > 1;
        shelf = apply(shelf, changed);
        expect(shelf, hasLength(4));
      }
      expect(renumbered, isTrue);
      final places = [for (final n in shelf) n.place];
      expect(places.toSet(), hasLength(4));
    });

    test('keeps its id, name and other settings', () {
      final [a, ...] = make();
      final archived = a.pin().archive();
      final moved = archived.placeAt(5);
      expect(moved.id, a.id);
      expect(moved.name, 'A');
      expect(moved.isPinned, isTrue);
      expect(moved.isArchived, isTrue);
      expect(moved.place, 5);
      expect(moved.rename('Z').place, 5);
    });
  });

  group('PN-UI-006 a collection', () {
    test('needs a name, and keeps its id when renamed', () {
      expect(() => Collection.create(name: '  '), throwsArgumentError);
      final calculus = Collection.create(name: ' Calculus ');
      expect(calculus.name, 'Calculus');
      final renamed = calculus.rename('Maths');
      expect(renamed.id, calculus.id);
      expect(renamed.name, 'Maths');
      expect(() => calculus.rename(''), throwsArgumentError);
    });
  });
}
