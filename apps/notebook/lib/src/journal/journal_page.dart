import 'package:material_ui/material_ui.dart';

import '../shell/empty_page.dart';

/// The journal, which will show the entries grouped by day.
class JournalPage extends StatelessWidget {
  const JournalPage({super.key});

  @override
  Widget build(BuildContext context) => const EmptyPage(
    icon: Icons.history_edu_outlined,
    title: 'Your journal will appear here',
    message: 'Write as many entries a day as you like.',
  );
}
