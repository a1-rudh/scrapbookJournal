import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/journal/drawing_canvas.dart';
import 'package:notebook/src/journal/entry_editor_page.dart';
import 'package:notebook/src/journal/page_photo.dart';
import 'package:notebook/src/journal/text_box_field.dart';
import 'package:notebook/src/templates/template_picker.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  for (final scale in [1.0, 1.6]) {
    testWidgets('PN-UI-009 no box covers another in any template, with text '
        '$scale times as large', (tester) async {
      tester.view.physicalSize = const Size(1300, 1000);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final data = emptyData();
      await tester.pumpWidget(appWith(data));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Journal').last);
      await tester.pumpAndSettle();

      for (final template in builtInTemplates) {
        await tester.tap(find.byType(TemplateButton));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(template.name));
        await tester.pumpAndSettle();
        await tester.tap(find.text(template.name));
        await tester.pumpAndSettle();
        expect(find.byType(EntryEditorPage), findsOneWidget);
        final all = [
          for (final type in [TextBoxField, PagePhoto, DrawingCanvas])
            for (final element in find.byType(type).evaluate())
              tester.getRect(find.byElementPredicate((e) => e == element)),
        ];
        final parts = template.rows.fold(1, (sum, row) => sum + row.length);
        expect(all, hasLength(parts), reason: template.name);
        for (final (index, a) in all.indexed) {
          for (final b in all.skip(index + 1)) {
            expect(a.overlaps(b), isFalse, reason: '${template.name}: $a, $b');
          }
        }
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        // Making room is not the owner's change, so nothing is said about it.
        expect(find.byType(SnackBar), findsNothing, reason: template.name);
      }
      expect(await data.journal.page(limit: 1), isEmpty);
    });
  }
}
