import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/app.dart';
import 'package:notebook/src/data/in_memory_notebook_repository.dart';

void main() {
  testWidgets(
    'the app opens on the notebooks and warns that nothing is saved',
    (tester) async {
      await tester.pumpWidget(
        NotebookApp(notebooks: InMemoryNotebookRepository()),
      );

      expect(find.text('MindScribe'), findsOneWidget);
      expect(find.text('Your notebooks will appear here'), findsOneWidget);
      expect(find.textContaining('nothing is saved'), findsOneWidget);
    },
  );

  for (final (name, size, hasRail) in [
    ('phone', const Size(360, 640), false),
    ('phone on its side', const Size(800, 360), true),
    ('desktop', const Size(1280, 720), true),
  ]) {
    testWidgets('PN-PLT-008 navigation fits a $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        NotebookApp(notebooks: InMemoryNotebookRepository()),
      );

      expect(find.byType(NavigationRail), hasRail ? findsOne : findsNothing);
      expect(find.byType(NavigationBar), hasRail ? findsNothing : findsOne);

      await tester.tap(find.text('Journal'));
      await tester.pumpAndSettle();
      expect(find.text('Your journal will appear here'), findsOneWidget);
      expect(find.text('Your notebooks will appear here'), findsNothing);
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('text is easy to read in ${brightness.name} mode', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(
        NotebookApp(notebooks: InMemoryNotebookRepository()),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
