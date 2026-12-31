import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../journal/entry_editor_page.dart';

/// Lets the owner choose a template, then opens a new entry from it
/// (PN-UI-009). It goes in the notebook with [notebookId], if one is given.
Future<void> startFromTemplate(
  BuildContext context,
  AppData data, {
  EntityId? notebookId,
}) async {
  final template = await showDialog<PageTemplate>(
    context: context,
    builder: (_) => const _TemplatePicker(),
  );
  if (template == null || !context.mounted) return;
  await openEntryEditor(
    context,
    data,
    notebookId: notebookId,
    template: template,
  );
}

/// The button that opens the templates, next to "New entry". On a phone it is
/// only an icon, so that the buttons fit on one line.
class TemplateButton extends StatelessWidget {
  const TemplateButton({required this.data, this.notebookId, super.key});

  final AppData data;
  final EntityId? notebookId;

  static const _wideFrom = 600.0;

  @override
  Widget build(BuildContext context) {
    void open() => startFromTemplate(context, data, notebookId: notebookId);
    const icon = Icon(Icons.dashboard_customize_outlined);
    if (MediaQuery.sizeOf(context).width < _wideFrom) {
      return IconButton.outlined(
        onPressed: open,
        tooltip: 'Templates',
        icon: icon,
      );
    }
    return OutlinedButton.icon(
      onPressed: open,
      icon: icon,
      label: const Text('Templates'),
    );
  }
}

class _TemplatePicker extends StatelessWidget {
  const _TemplatePicker();

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Start from a template'),
    contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (group, name) in _groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Semantics(
                  header: true,
                  child: Text(
                    name,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
              for (final template in builtInTemplates)
                if (template.group == group)
                  ListTile(
                    leading: Icon(_iconOf(template)),
                    title: Text(template.name),
                    subtitle: Text(template.about),
                    onTap: () => Navigator.pop(context, template),
                  ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );

  static const _groups = [
    (TemplateGroup.wellbeing, 'Wellbeing'),
    (TemplateGroup.progress, 'Goals and progress'),
    (TemplateGroup.learning, 'Learning'),
    (TemplateGroup.ideas, 'Ideas and experiments'),
    (TemplateGroup.writing, 'Stories and scripts'),
    (TemplateGroup.leisure, 'Trips and music'),
  ];

  static IconData _iconOf(PageTemplate template) => switch (template.id) {
    'gratitude' => Icons.volunteer_activism_outlined,
    'weekly_look_back' => Icons.event_repeat_outlined,
    'how_am_i' => Icons.self_improvement_outlined,
    'dear_diary' => Icons.auto_stories_outlined,
    'daily_progress' => Icons.task_alt_outlined,
    'weekly_progress' => Icons.trending_up_outlined,
    'goal' => Icons.flag_outlined,
    'study_notes' => Icons.school_outlined,
    'book_notes' => Icons.menu_book_outlined,
    'inventors_notebook' => Icons.lightbulb_outlined,
    'experiment' => Icons.science_outlined,
    'story' => Icons.history_edu_outlined,
    'script' => Icons.theater_comedy_outlined,
    'trip_journal' => Icons.luggage_outlined,
    'guitar_tabs' => Icons.music_note_outlined,
    _ => Icons.dashboard_customize_outlined,
  };
}
