import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../shell/confirm_leaving.dart';
import '../theme/paper_sheet.dart';
import 'date_text.dart';

/// Opens [entry] for editing, or a new entry if [entry] is null.
///
/// A new entry starts in the notebook with [notebookId], if one is given.
Future<void> openEntryEditor(
  BuildContext context,
  AppData data, {
  JournalEntry? entry,
  EntityId? notebookId,
}) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) =>
        EntryEditorPage(data: data, entry: entry, notebookId: notebookId),
  ),
);

/// The page for writing an entry. Nothing changes until the user saves.
class EntryEditorPage extends StatefulWidget {
  const EntryEditorPage({
    required this.data,
    this.entry,
    this.notebookId,
    super.key,
  });

  final AppData data;
  final JournalEntry? entry;
  final EntityId? notebookId;

  @override
  State<EntryEditorPage> createState() => _EntryEditorPageState();
}

class _EntryEditorPageState extends State<EntryEditorPage> {
  static const _fontSize = 16.0;
  static const _lineHeight = 28.0;

  late final _title = TextEditingController(text: widget.entry?.title);
  late final _text = TextEditingController(text: widget.entry?.text);

  late final JournalDate _startDate =
      widget.entry?.date ?? JournalDate.fromDateTime(DateTime.now());
  late final EntityId? _startNotebookId =
      widget.entry?.notebookId ?? widget.notebookId;

  late JournalDate _date = _startDate;
  late EntityId? _notebookId = _startNotebookId;

  List<Notebook> _notebooks = const [];
  bool _isSaving = false;

  bool get _isBlank => _title.text.trim().isEmpty && _text.text.trim().isEmpty;

  bool get _isChanged =>
      _title.text != (widget.entry?.title ?? '') ||
      _text.text != (widget.entry?.text ?? '') ||
      _date != _startDate ||
      _notebookId != _startNotebookId;

  @override
  void initState() {
    super.initState();
    unawaited(_loadNotebooks());
  }

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _loadNotebooks() async {
    final active = await widget.data.notebooks.list();
    // An entry can be in an archived notebook. Offer that one too, so that
    // the entry can stay where it is.
    final startId = _startNotebookId;
    final current = startId == null
        ? null
        : await widget.data.notebooks.find(startId);
    if (!mounted) return;
    setState(() {
      _notebooks = [
        ...active,
        if (current != null && current.isArchived) current,
      ];
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = JournalDate.fromDateTime(picked));
  }

  Future<void> _save() async {
    if (_isSaving || _isBlank) return;
    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);
    final title = _title.text.trim();
    final entry = widget.entry;
    await widget.data.saveEntry(
      entry == null
          ? JournalEntry.create(
              title: title,
              text: _text.text,
              date: _date,
              notebookId: _notebookId,
            )
          : entry
                .edit(title: title, text: _text.text, date: _date)
                .moveTo(_notebookId),
    );
    if (_notebookId != _startNotebookId) _sayWhereItWent(messenger);
    if (mounted) Navigator.pop(context);
  }

  /// A filed entry leaves the journal's list, so say where it is now.
  void _sayWhereItWent(ScaffoldMessengerState messenger) {
    final notebook = _notebooks
        .where((notebook) => notebook.id == _notebookId)
        .firstOrNull;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            notebook == null
                ? 'Moved to your journal'
                : 'Put in "${notebook.name}"',
          ),
        ),
      );
  }

  Future<void> _leave() async {
    if (await confirmLeaving(context) && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_title, _text]),
    builder: (context, _) => PopScope(
      canPop: !_isChanged,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSaving) unawaited(_leave());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.entry == null ? 'New entry' : 'Edit entry'),
          actions: [
            FilledButton.icon(
              onPressed: _isBlank || !_isChanged || _isSaving ? null : _save,
              icon: const Icon(Icons.check),
              label: const Text('Save'),
            ),
            const SizedBox(width: 16),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _filing(context),
                    const SizedBox(height: 12),
                    _titleField(context),
                    const SizedBox(height: 16),
                    _textField(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// The date and the notebook.
  Widget _filing(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      OutlinedButton.icon(
        onPressed: _pickDate,
        icon: const Icon(Icons.calendar_today_outlined),
        label: Text(dateText(context, _date)),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: DropdownButton<EntityId?>(
          isExpanded: true,
          // Until the list has loaded, only "No notebook" can be shown.
          value: _notebooks.any((notebook) => notebook.id == _notebookId)
              ? _notebookId
              : null,
          onChanged: (id) => setState(() => _notebookId = id),
          items: [
            const DropdownMenuItem(value: null, child: Text('No notebook')),
            for (final notebook in _notebooks)
              DropdownMenuItem(
                value: notebook.id,
                child: Text(
                  notebook.isArchived
                      ? '${notebook.name} (archived)'
                      : notebook.name,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _titleField(BuildContext context) => TextField(
    controller: _title,
    style: Theme.of(context).textTheme.headlineMedium,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: TextInputAction.next,
    decoration: const InputDecoration(
      hintText: 'Title (optional)',
      border: InputBorder.none,
    ),
  );

  Widget _textField(BuildContext context) {
    final style = (Theme.of(context).textTheme.bodyLarge ?? const TextStyle())
        .copyWith(fontSize: _fontSize, height: _lineHeight / _fontSize);
    return PaperSheet(
      // Keeps the writing on the lines when the device uses larger text.
      lineSpacing:
          MediaQuery.textScalerOf(context).scale(_fontSize) * style.height!,
      child: TextField(
        controller: _text,
        autofocus: widget.entry == null,
        minLines: 14,
        maxLines: null,
        style: style,
        strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration.collapsed(hintText: 'Write here...'),
      ),
    );
  }
}
