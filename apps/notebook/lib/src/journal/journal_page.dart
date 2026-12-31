import 'package:material_ui/material_ui.dart';

import '../data/app_data.dart';
import '../shell/empty_page.dart';
import '../shell/page_header.dart';
import '../templates/template_picker.dart';
import 'entry_editor_page.dart';
import 'entry_list.dart';

/// The entries that are in no notebook, or every entry if the user asks.
class JournalPage extends StatefulWidget {
  const JournalPage({required this.data, super.key});

  final AppData data;

  @override
  State<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends State<JournalPage> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) => EntryList(
    data: widget.data,
    onlyUnfiled: !_showAll,
    header: PageHeader(
      title: 'My journal',
      actions: [
        FilterChip(
          label: const Text('All entries'),
          tooltip: 'Also show entries that are in a notebook',
          selected: _showAll,
          onSelected: (showAll) => setState(() => _showAll = showAll),
        ),
        TemplateButton(data: widget.data),
        FilledButton.icon(
          onPressed: () => openEntryEditor(context, widget.data),
          icon: const Icon(Icons.add),
          label: const Text('New entry'),
        ),
      ],
    ),
    empty: EmptyPage(
      icon: Icons.history_edu_outlined,
      title: 'Your journal will appear here',
      message: _showAll
          ? 'Press New entry to start writing. '
                'You can write as many entries a day as you like.'
          : 'Entries you put in a notebook are kept there. '
                'Turn on All entries to see those too.',
    ),
  );
}
