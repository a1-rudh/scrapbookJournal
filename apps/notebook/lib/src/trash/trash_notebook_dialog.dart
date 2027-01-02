import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../journal/date_text.dart';
import 'trash_messages.dart';

/// The ids of what goes to the trash with a notebook.
typedef TickedForTrash = ({Set<EntityId> entries, Set<EntityId> documents});

/// Asks before [notebook] goes to the trash, and which of its [entries] and
/// [documents] go with it (PN-DAT-009, PN-DAT-037). What isn't ticked stays,
/// in no notebook.
///
/// Returns what was ticked, or null if the owner cancelled.
Future<TickedForTrash?> askWhatToTrash(
  BuildContext context, {
  required Notebook notebook,
  required List<JournalEntry> entries,
  List<Document> documents = const [],
}) => showDialog<TickedForTrash>(
  context: context,
  builder: (_) => _TrashNotebookDialog(
    notebook: notebook,
    entries: entries,
    documents: documents,
  ),
);

class _TrashNotebookDialog extends StatefulWidget {
  const _TrashNotebookDialog({
    required this.notebook,
    required this.entries,
    required this.documents,
  });

  final Notebook notebook;
  final List<JournalEntry> entries;
  final List<Document> documents;

  @override
  State<_TrashNotebookDialog> createState() => _TrashNotebookDialogState();
}

class _TrashNotebookDialogState extends State<_TrashNotebookDialog> {
  final _ticked = <EntityId>{};

  late final _entryIds = {for (final entry in widget.entries) entry.id};
  late final _documentIds = {
    for (final document in widget.documents) document.id,
  };
  int get _count => _entryIds.length + _documentIds.length;

  /// What is ticked, such as "2 entries and 1 document".
  String get _tickedText {
    final entries = _ticked.intersection(_entryIds).length;
    final documents = _ticked.length - entries;
    return [
      if (entries > 0) '$entries ${entries == 1 ? 'entry' : 'entries'}',
      if (documents > 0)
        '$documents ${documents == 1 ? 'document' : 'documents'}',
    ].join(' and ');
  }

  bool? get _all => _ticked.isEmpty
      ? false
      : _ticked.length == _count
      ? true
      : null;

  void _toggleAll() => setState(() {
    if (_all ?? false) {
      _ticked.clear();
    } else {
      _ticked
        ..addAll(_entryIds)
        ..addAll(_documentIds);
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
        child: _count == 0
            ? const Text(
                'The notebook goes to the trash. You can restore it from '
                'there.',
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.documents.isEmpty
                        ? 'Tick the entries to delete with it. The others '
                              'stay in your journal, in no notebook.'
                        : 'Tick what to delete with it. The rest stays, in no '
                              'notebook.',
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    tristate: true,
                    value: _all,
                    onChanged: (_) => _toggleAll(),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: Text('Select all ($_count)'),
                  ),
                  const Divider(height: 1),
                  for (final document in widget.documents)
                    CheckboxListTile(
                      value: _ticked.contains(document.id),
                      onChanged: (_) => _toggle(document.id),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        document.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: const Text('Document, with its pages'),
                    ),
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
          onPressed: () => Navigator.pop(context, (
            entries: _ticked.intersection(_entryIds),
            documents: _ticked.intersection(_documentIds),
          )),
          child: Text(
            _ticked.isEmpty
                ? 'Move to trash'
                : 'Move to trash with $_tickedText',
          ),
        ),
      ],
    );
  }
}
