import 'package:flutter_test/flutter_test.dart';
import 'package:notebook/src/app.dart';

void main() {
  testWidgets('the app opens and shows its name', (tester) async {
    await tester.pumpWidget(const NotebookApp());

    expect(find.text('Personal Notebook'), findsOneWidget);
    expect(find.text('Your notebooks will appear here'), findsOneWidget);
  });
}
