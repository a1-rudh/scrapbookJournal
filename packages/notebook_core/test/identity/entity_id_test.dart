import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

final _canonicalV4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  group('PN-DAT-001 permanent UUIDv4 identity', () {
    test('generate returns a canonical version 4 UUID', () {
      expect(EntityId.generate().value, matches(_canonicalV4));
    });

    test('generated ids do not repeat', () {
      final ids = {for (var i = 0; i < 10000; i++) EntityId.generate()};
      expect(ids, hasLength(10000));
    });

    test('an id keeps its value through text round trips', () {
      final id = EntityId.generate();
      expect(EntityId.parse(id.value), equals(id));
      expect(EntityId.parse(id.toString()), equals(id));
      expect(EntityId.tryParse(id.value), equals(id));
    });

    test('parse accepts upper case and stores lower case', () {
      final id = EntityId.parse('1B4E28BA-2FA1-4D3B-A3F5-EF19B5A7633B');
      expect(id.value, '1b4e28ba-2fa1-4d3b-a3f5-ef19b5a7633b');
      expect(id, EntityId.parse('1b4e28ba-2fa1-4d3b-a3f5-ef19b5a7633b'));
    });

    test('parse rejects text that is not a version 4 UUID', () {
      const rejected = [
        '',
        'not-a-uuid',
        '1b4e28ba2fa14d3ba3f5ef19b5a7633b', // No hyphens.
        '{1b4e28ba-2fa1-4d3b-a3f5-ef19b5a7633b}', // Braces.
        ' 1b4e28ba-2fa1-4d3b-a3f5-ef19b5a7633b', // Leading space.
        '1b4e28ba-2fa1-1d3b-a3f5-ef19b5a7633b', // Version 1.
        '1b4e28ba-2fa1-4d3b-c3f5-ef19b5a7633b', // Wrong variant.
        '00000000-0000-0000-0000-000000000000', // Nil UUID.
        '1b4e28ba-2fa1-4d3b-a3f5-ef19b5a7633g', // Not hex.
      ];
      for (final text in rejected) {
        expect(() => EntityId.parse(text), throwsFormatException, reason: text);
        expect(EntityId.tryParse(text), isNull, reason: text);
      }
    });

    test('equal ids have equal hash codes and sort by value', () {
      final a = EntityId.parse('00000000-0000-4000-8000-000000000001');
      final b = EntityId.parse('00000000-0000-4000-8000-000000000002');
      expect(a, EntityId.parse('00000000-0000-4000-8000-000000000001'));
      expect(a.hashCode, EntityId.parse(a.value).hashCode);
      expect(a.compareTo(b), lessThan(0));
      expect([b, a]..sort(), [a, b]);
    });
  });

  group('PN-SEC-020 no user content in errors', () {
    test('a rejected value is not copied into the exception', () {
      try {
        EntityId.parse('Dear diary, today I');
        fail('Expected a FormatException.');
      } on FormatException catch (e) {
        expect(e.source, isNull);
        expect(e.toString(), isNot(contains('diary')));
      }
    });
  });
}
