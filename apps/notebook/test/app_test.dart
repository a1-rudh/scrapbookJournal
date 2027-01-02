import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/app.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook_storage/notebook_storage.dart';

import 'test_data.dart';

void main() {
  testWidgets(
    'PN-UI-001 the app opens on the notebooks and warns if nothing is saved',
    (tester) async {
      await tester.pumpWidget(appWith(emptyData()));
      await tester.pumpAndSettle();

      expect(find.text('MindScribe'), findsOneWidget);
      expect(find.text('Your notebooks will appear here'), findsOneWidget);
      expect(find.textContaining('Nothing is saved'), findsOneWidget);
    },
  );

  testWidgets('there is no warning when notes are kept', (tester) async {
    final memory = emptyData();
    final data = AppData(
      notebooks: memory.notebooks,
      journal: memory.journal,
      documents: memory.documents,
      tags: memory.tags,
      collections: memory.collections,
      trash: memory.trash,
      pages: memory.pages,
      templates: memory.templates,
      keepsNotes: true,
    );
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing is saved'), findsNothing);
  });

  testWidgets('notes that cannot be opened are explained, then retried', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var tries = 0;
    await tester.pumpWidget(
      NotebookApp(
        open: () async {
          if (tries++ == 0) throw const VaultException(VaultProblem.keyMissing);
          return emptyData();
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('key that unlocks'), findsOneWidget);
    expect(find.textContaining('not changed or deleted'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    // The shelves above it fill a screen this small.
    await tester.scrollUntilVisible(
      find.text('Your notebooks will appear here'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Your notebooks will appear here'), findsOneWidget);
  });

  for (final (name, size, hasRail) in [
    ('phone', const Size(360, 640), false),
    ('phone on its side', const Size(800, 360), true),
    ('desktop', const Size(1280, 720), true),
  ]) {
    testWidgets('PN-PLT-008 navigation fits a $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(appWith(emptyData()));
      await tester.pumpAndSettle();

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
      await tester.pumpWidget(appWith(emptyData()));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
