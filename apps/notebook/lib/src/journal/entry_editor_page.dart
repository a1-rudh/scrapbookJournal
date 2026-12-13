import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../shell/confirm_leaving.dart';
import '../shell/save_shortcut.dart';
import '../theme/paper_sheet.dart';
import 'date_text.dart';
import 'entry_draft.dart';
import 'entry_tools.dart';
import 'mood_look.dart';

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
///
/// Wide windows have the tools on both sides of the paper. Elsewhere, a
/// button above the title opens them (PN-PLT-008).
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
  static const _sideToolsFromWidth = 1100.0;
  static const _fontSize = 16.0;
  static const _lineHeight = 28.0;

  late final _draft = EntryDraft(
    widget.data,
    entry: widget.entry,
    notebookId: widget.notebookId,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_draft.load());
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_draft.canSave) return;
    final messenger = ScaffoldMessenger.of(context);
    await _draft.save();
    if (!mounted) return;
    if (_draft.wasMoved) _sayWhereItWent(messenger);
    Navigator.pop(context);
  }

  /// A filed entry leaves the journal's list, so say where it is now.
  void _sayWhereItWent(ScaffoldMessengerState messenger) {
    final notebook = _draft.notebook;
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

  Future<void> _showTools() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => Padding(
      // Keeps the tag box above the on-screen keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AboutEntryTools(draft: _draft),
              WritingTools(draft: _draft),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final hasSideTools =
        MediaQuery.sizeOf(context).width >= _sideToolsFromWidth;
    return ListenableBuilder(
      listenable: _draft,
      builder: (context, _) => PopScope(
        canPop: !_draft.isChanged,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_draft.isSaving) unawaited(_leave());
        },
        child: SaveShortcut(
          onSave: _save,
          child: Scaffold(
            appBar: AppBar(
              title: Text(_draft.isNew ? 'New entry' : 'Edit entry'),
              actions: [
                Tooltip(
                  message: SaveShortcut.isWorthShowing(context)
                      ? 'Save (Ctrl+Enter)'
                      : 'Save',
                  child: FilledButton.icon(
                    onPressed: _draft.canSave ? _save : null,
                    icon: const Icon(Icons.check),
                    label: const Text('Save'),
                  ),
                ),
                const SizedBox(width: 16),
              ],
            ),
            body: SafeArea(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasSideTools)
                    _side(width: 280, child: AboutEntryTools(draft: _draft)),
                  // The key keeps the cursor where it is when the window is
                  // resized and the side tools come or go.
                  Expanded(
                    key: const ValueKey('page'),
                    child: _page(context, hasSideTools: hasSideTools),
                  ),
                  if (hasSideTools)
                    _side(width: 180, child: WritingTools(draft: _draft)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _side({required double width, required Widget child}) => SizedBox(
    width: width,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 12, 24),
      child: child,
    ),
  );

  Widget _page(BuildContext context, {required bool hasSideTools}) =>
      SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!hasSideTools) _toolsButton(context),
                _titleField(context),
                const SizedBox(height: 16),
                _textField(context),
              ],
            ),
          ),
        ),
      );

  /// Sums up what the entry is about, and opens the tools to change it.
  Widget _toolsButton(BuildContext context) {
    final summary = [
      dateText(context, _draft.date),
      _draft.notebook?.name ?? 'No notebook',
      if (_draft.mood case final mood?) '${mood.emoji} ${mood.label}',
      if (_draft.upTo.text.trim() case final upTo when upTo.isNotEmpty) upTo,
      for (final tag in _draft.tags) '#${tag.name}',
    ].join('  \u00b7  ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OutlinedButton.icon(
        onPressed: _showTools,
        icon: const Icon(Icons.tune),
        label: Text(summary, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
    );
  }

  Widget _titleField(BuildContext context) => TextField(
    controller: _draft.title,
    style: Theme.of(context).textTheme.headlineMedium,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: TextInputAction.next,
    decoration: InputDecoration(
      hintText: _draft.postIt ?? 'Title (optional)',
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
        controller: _draft.text,
        autofocus: _draft.isNew,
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
