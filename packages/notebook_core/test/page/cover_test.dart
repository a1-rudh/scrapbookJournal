import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  final cover = Cover(pictureId: EntityId.generate(), x: 0.5, y: -1);

  group('PN-UI-018 covers', () {
    test('the part that shows stays inside the picture', () {
      final id = EntityId.generate();
      final outside = Cover(pictureId: id, x: 3, y: double.nan);
      expect(outside, Cover(pictureId: id, x: 1));
    });

    test('a notebook keeps its cover through every other change', () {
      final notebook = Notebook.create(name: 'Calculus').withCover(cover);
      for (final changed in [
        notebook.rename('Maths'),
        notebook.pin(),
        notebook.unpin(),
        notebook.archive(),
        notebook.restore(),
        notebook.placeAt(3),
      ]) {
        expect(changed.cover, cover);
        expect(changed.id, notebook.id);
      }
      expect(notebook.placeAt(3).withCover(null).position, 3);
      expect(notebook.withCover(null).cover, isNull);
    });

    test('an entry keeps its cover through every other change', () {
      final entry = JournalEntry.create(
        text: 'Hampi',
      ).withMood(Mood.great).withCover(cover);
      for (final changed in [
        entry.edit(title: 'Trip'),
        entry.moveTo(EntityId.generate()),
        entry.withMood(null),
        entry.withTags([EntityId.generate()]),
      ]) {
        expect(changed.cover, cover);
      }
      final without = entry.withCover(null);
      expect(without.cover, isNull);
      expect(without.mood, Mood.great);
      expect(without.text, 'Hampi');
    });
  });
}
