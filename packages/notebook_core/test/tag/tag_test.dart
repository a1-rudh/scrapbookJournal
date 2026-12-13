import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  test('PN-DAT-001 every tag has its own identity', () {
    expect(Tag.create('life').id, isNot(Tag.create('life').id));
  });

  test('a tag name is tidied', () {
    expect(Tag.create('  #interior   design ').name, 'interior design');
    expect(Tag.create('C#').name, 'C#');
  });

  test('a tag needs a name', () {
    expect(() => Tag.create(' # '), throwsArgumentError);
  });

  test('capitals and # make no difference when looking for a tag', () {
    final tag = Tag.create('Life');
    expect(tag.isNamed('#life'), isTrue);
    expect(tag.isNamed('lifestyle'), isFalse);
  });

  test('PN-DAT-012 tags sort alphabetically', () {
    final tags = ['work', 'Art', 'life'].map(Tag.create).toList()
      ..sort(Tag.compareByName);
    expect(tags.map((tag) => tag.name), ['Art', 'life', 'work']);
  });
}
