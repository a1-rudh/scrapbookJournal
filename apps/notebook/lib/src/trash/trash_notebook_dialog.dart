import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../journal/date_text.dart';
import 'trash_messages.dart';

/// Asks before [notebook] goes to the trash, and which of its [entries] go
/// with it (PN-DAT-009). Entries that aren't ticked stay, in no notebook.
///
/// Returns the ids of the ticked entries, or null if the owner cancelled.
Future<Set<EntityId>?> askWhatToTrash(
  BuildContext context, {
  required Notebook notebook,
  required List<JournalEntry> entries,
}) => showDialog<Set<EntityId>>(
  context: context,
  builder: (_) => _TrashNotebookDialog(notebook: notebook, entries: entries),
);

class _TrashNotebookDialog extends StatefulWidget {
  const _TrashNotebookDialog({required this.notebook, required this.entries});

  final Notebook notebook;
  final List<JournalEntry> entries;

  @override
  State<_TrashNotebookDialog> createState() => _TrashNotebookDialogState();
}

class _TrashNotebookDialogState extends State<_TrashNotebookDialog> {
  final _ticked = <EntityId>{};

  bool? get _all => _ticked.isEmpty
      ? false
      : _ticked.length == widget.entries.length
      ? true
      : null;

  void _toggleAll() => setState(() {
    if (_all ?? false) {
      _ticked.clear();
    } else {
      _ticked.addAll(widget.entries.map((entry) => entry.id));
    }
  });

  void _toggle(EntityId id) => setState(() {
    if (!_ticked.remove(id)) _ticked.add(id);
  });

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    // The whole question scrolls, so it fits a phone with large text. The
    // buttons stay in view.
    return AlertDialog(
      scrollable: true,
      title: Text('Delete "${widget.notebook.name}"?'),
      content: SizedBox(
        width: 440,
        child: entries.isEmpty
            ? const Text(
                'The notebook goes to the trash. You can restore it from '
                'there.',
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tick the entries to delete with it. The others stay in '
                    'your journal, in no notebook.',
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    tristate: true,
                    value: _all,
                    onChanged: (_) => _toggleAll(),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: Text('Select all (${entries.length})'),
                  ),
                  const Divider(height: 1),
                  for (final entry in entries)
                    CheckboxListTile(
                      value: _ticked.contains(entry.id),
                      onChanged: (_) => _toggle(entry.id),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        entryLabel(entry),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(dateText(context, entry.date)),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, Set.of(_ticked)),
          child: Text(
            _ticked.isEmpty
                ? 'Move to trash'
                : 'Move to trash with ${_ticked.length} '
                      '${_ticked.length == 1 ? 'entry' : 'entries'}',
          ),
        ),
      ],
    );
  }
}
