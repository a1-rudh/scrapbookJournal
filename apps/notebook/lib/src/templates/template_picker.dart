import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../dashboard/notebook_name_dialog.dart';
import '../data/app_data.dart';
import '../journal/entry_editor_page.dart';

/// Lets the owner choose a template, then opens a new entry from it
/// (PN-UI-009). It goes in the notebook with [notebookId], if one is given.
Future<void> startFromTemplate(
  BuildContext context,
  AppData data, {
  EntityId? notebookId,
}) async {
  final own = await data.templates.list();
  if (!context.mounted) return;
  final template = await showDialog<EntryTemplate>(
    context: context,
    builder: (_) => _TemplatePicker(data: data, own: own),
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

  /// Whether buttons like this one are only an icon on this screen.
  static bool isShort(BuildContext context) =>
      MediaQuery.sizeOf(context).width < _wideFrom;

  @override
  Widget build(BuildContext context) {
    void open() => startFromTemplate(context, data, notebookId: notebookId);
    const icon = Icon(Icons.dashboard_customize_outlined);
    if (isShort(context)) {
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

class _TemplatePicker extends StatefulWidget {
  const _TemplatePicker({required this.data, required this.own});

  final AppData data;

  /// The templates the owner made.
  final List<OwnTemplate> own;

  @override
  State<_TemplatePicker> createState() => _TemplatePickerState();
}

class _TemplatePickerState extends State<_TemplatePicker> {
  late List<OwnTemplate> _own = widget.own;

  /// The one just moved to the trash. A message at the bottom of the screen
  /// would be behind this window, so Undo is in the list.
  OwnTemplate? _deleted;

  Future<void> _reload() async {
    final own = await widget.data.templates.list();
    if (mounted) setState(() => _own = own);
  }

  Future<void> _rename(OwnTemplate template) async {
    final name = await askForNotebookName(
      context,
      title: 'Rename template',
      action: 'Rename',
      initialName: template.name,
    );
    if (name == null) return;
    await widget.data.saveTemplate(template.rename(name));
    await _reload();
  }

  Future<void> _delete(OwnTemplate template) async {
    await widget.data.trashTemplate(template.id);
    _deleted = template;
    await _reload();
  }

  Future<void> _undoDelete(OwnTemplate template) async {
    await widget.data.restoreFromTrash(template.id);
    _deleted = null;
    await _reload();
  }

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
            _heading('My templates'),
            if (_deleted case final deleted?)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text('"${deleted.name}" moved to the trash'),
                trailing: TextButton(
                  onPressed: () => _undoDelete(deleted),
                  child: const Text('Undo'),
                ),
              ),
            for (final template in _own) _ownTile(template),
            if (_own.isEmpty && _deleted == null)
              const ListTile(
                subtitle: Text(
                  'To make one, open a page and choose '
                  '"Save as template\u2026" in the menu at the top right.',
                ),
              ),
            for (final (group, name) in _groups) ...[
              _heading(name),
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

  Widget _heading(String name) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Semantics(
      header: true,
      child: Text(
        name,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    ),
  );

  Widget _ownTile(OwnTemplate template) => ListTile(
    key: ValueKey(template.id),
    leading: const Icon(Icons.dashboard_customize_outlined),
    title: Text(template.name, maxLines: 2, overflow: TextOverflow.ellipsis),
    onTap: () => Navigator.pop(context, template),
    trailing: PopupMenuButton<VoidCallback>(
      tooltip: 'Options for ${template.name}',
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: () => unawaited(_rename(template)),
          child: const Text('Rename'),
        ),
        PopupMenuItem(
          value: () => unawaited(_delete(template)),
          child: const Text('Move to trash'),
        ),
      ],
    ),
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
