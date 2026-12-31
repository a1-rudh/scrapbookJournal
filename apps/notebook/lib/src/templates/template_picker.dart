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
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final template in builtInTemplates)
            ListTile(
              leading: Icon(_iconOf(template)),
              title: Text(template.name),
              subtitle: Text(template.about),
              onTap: () => Navigator.pop(context, template),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );

  static IconData _iconOf(PageTemplate template) => switch (template.id) {
    'gratitude' => Icons.volunteer_activism_outlined,
    'weekly_look_back' => Icons.event_repeat_outlined,
    'how_am_i' => Icons.self_improvement_outlined,
    'dear_diary' => Icons.auto_stories_outlined,
    _ => Icons.dashboard_customize_outlined,
  };
}
