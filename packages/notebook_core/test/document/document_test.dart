import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime.utc(2027, 1, 2, 9);
  final later = DateTime.utc(2027, 1, 2, 10);

  group('PN-DOC-001 PN-DOC-012 a document', () {
    test('has a title, and a notebook or none', () {
      final document = Document.create(title: '  Plan ', now: now);
      expect(document.title, 'Plan');
      expect(document.createdAt, now);
      expect(document.notebookId, isNull);
      expect(() => Document.create(title: ' '), throwsArgumentError);
      expect(() => document.rename(''), throwsArgumentError);
    });

    test('PN-DAT-002 AT-003 keeps its id when it is moved or renamed', () {
      final notebook = EntityId.generate();
      final document = Document.create(title: 'Plan');
      final moved = document.moveTo(notebook).rename('New plan');
      expect(moved.id, document.id);
      expect(moved.createdAt, document.createdAt);
      expect((moved.title, moved.notebookId), ('New plan', notebook));
      expect(moved.moveTo(null).notebookId, isNull);
    });
  });

  group('PN-DOC-002 PN-DOC-005 pages', () {
    final document = EntityId.generate();

    List<DocumentPage> three() {
      final pages = <DocumentPage>[];
      for (var i = 0; i < 3; i++) {
        pages.add(
          DocumentPage.create(documentId: document, others: pages, now: now),
        );
      }
      return pages;
    }

    List<EntityId> order(List<DocumentPage> pages, List<DocumentPage> saved) {
      final byId = {
        for (final page in [...pages, ...saved]) page.id: page,
      };
      return (byId.values.toList()..sort(DocumentPage.compareInDocument))
          .map((page) => page.id)
          .toList();
    }

    test('a new page goes last', () {
      final [a, b, c] = three();
      expect(order([c, a, b], const []), [a.id, b.id, c.id]);
    });

    test('can be put in between, or last', () {
      final pages = three();
      final [a, b, c] = pages;
      final page = DocumentPage.create(documentId: document, now: now);
      final middle = DocumentPage.insert(pages, page, 1);
      expect(middle.single.id, page.id);
      expect(order(pages, middle), [a.id, page.id, b.id, c.id]);
      final last = DocumentPage.insert(pages, page, 3);
      expect(order(pages, last), [a.id, b.id, c.id, page.id]);
      expect(DocumentPage.insert(const [], page, 0).single.id, page.id);
    });

    test('PN-DOC-003 reordering moves one and keeps every id', () {
      final pages = three();
      final [a, b, c] = pages;
      final saved = DocumentPage.reorder(pages, 2, 0);
      expect(saved.single.id, c.id);
      expect(saved.single.changedAt, now, reason: 'its content is the same');
      expect(order(pages, saved), [c.id, a.id, b.id]);
      expect(DocumentPage.reorder(pages, 1, 1), isEmpty);
    });

    test('makes room when the places get too close', () {
      var pages = three();
      final ids = {for (final page in pages) page.id};
      for (var i = 0; i < 80; i++) {
        final saved = DocumentPage.reorder(pages, 2, 1);
        final expected = [pages[0].id, pages[2].id, pages[1].id];
        expect(order(pages, saved), expected);
        final byId = {
          for (final page in [...pages, ...saved]) page.id: page,
        };
        pages = [for (final id in expected) byId[id]!];
      }
      expect({for (final page in pages) page.id}, ids);
    });

    test('PN-DOC-006 PN-DOC-008 AT-004 keep their id when edited or moved', () {
      final others = three();
      final other = EntityId.generate();
      final page = DocumentPage.create(documentId: other, now: now);
      final edited = page.edit(title: ' Ideas ', now: later);
      expect((edited.title, edited.changedAt), ('Ideas', later));
      final moved = edited.moveTo(document, others);
      expect(moved.id, page.id);
      expect(moved.documentId, document);
      expect((moved.title, moved.changedAt), ('Ideas', later));
      expect(order([...others, moved], const []).last, page.id);
    });
  });
}
