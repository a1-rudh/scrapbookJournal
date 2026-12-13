import 'package:material_ui/material_ui.dart';

import '../data/app_data.dart';
import '../shell/empty_page.dart';
import '../shell/page_header.dart';
import 'entry_editor_page.dart';
import 'entry_list.dart';

/// Every journal entry, whichever notebook it is in.
class JournalPage extends StatelessWidget {
  const JournalPage({required this.data, super.key});

  final AppData data;

  @override
  Widget build(BuildContext context) => EntryList(
    data: data,
    header: PageHeader(
      title: 'My journal',
      actions: [
        FilledButton.icon(
          onPressed: () => openEntryEditor(context, data),
          icon: const Icon(Icons.add),
          label: const Text('New entry'),
        ),
      ],
    ),
    empty: const EmptyPage(
      icon: Icons.history_edu_outlined,
      title: 'Your journal will appear here',
      message:
          'Press New entry to start writing. '
          'You can write as many entries a day as you like.',
    ),
  );
}
