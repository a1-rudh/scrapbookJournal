import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/journal/quick_top_sliver_list.dart';

void main() {
  group('ADR-0002 going back to the newest entry', () {
    late int builds;
    final controller = ScrollController();

    Future<void> showList(WidgetTester tester) async {
      builds = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: CustomScrollView(
            controller: controller,
            slivers: [
              const SliverToBoxAdapter(child: Text('Header')),
              QuickTopSliverList.builder(
                itemCount: 2000,
                itemBuilder: (_, index) {
                  builds++;
                  // Items of different heights, like entry cards.
                  return SizedBox(
                    height: 60.0 + index % 7 * 10,
                    child: Text('Item $index'),
                  );
                },
              ),
            ],
          ),
        ),
      );
    }

    testWidgets('lays out only what shows, not everything in between', (
      tester,
    ) async {
      await showList(tester);
      // Go to the end the slow way, as swiping does.
      while (controller.position.extentAfter > 0) {
        controller.jumpTo(controller.offset + 500);
        await tester.pump();
      }
      expect(find.text('Item 1999'), findsOneWidget);

      builds = 0;
      controller.jumpTo(0);
      await tester.pump();

      expect(find.text('Header'), findsOneWidget);
      expect(find.text('Item 0'), findsOneWidget);
      expect(builds, lessThan(40));
    });

    testWidgets('still scrolls up one screen at a time', (tester) async {
      await showList(tester);
      controller.jumpTo(3000);
      await tester.pump();
      controller.jumpTo(2600);
      await tester.pump();
      controller.jumpTo(0);
      await tester.pump();
      for (var offset = 0.0; offset < 3000; offset += 200) {
        controller.jumpTo(offset);
        await tester.pump();
      }
      for (var offset = 3000.0; offset >= 0; offset -= 200) {
        controller.jumpTo(offset);
        await tester.pump();
      }
      expect(find.text('Item 0'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Item 0')).dy, greaterThan(0));
    });
  });
}
