import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../covers/cover_dialog.dart';
import '../data/app_data.dart';
import '../shell/confirm_leaving.dart';
import '../shell/save_shortcut.dart';
import '../templates/save_template_dialog.dart';
import '../trash/trash_messages.dart';
import 'date_text.dart';
import 'entry_draft.dart';
import 'entry_tools.dart';
import 'mood_look.dart';
import 'mood_picker.dart';
import 'page_editing.dart';

/// Opens [entry] for editing, or a new entry if [entry] is null.
///
/// A new entry starts in the notebook with [notebookId] and looks like
/// [template], if they are given.
Future<void> openEntryEditor(
  BuildContext context,
  AppData data, {
  JournalEntry? entry,
  EntityId? notebookId,
  EntryTemplate? template,
}) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) => EntryEditorPage(
      data: data,
      entry: entry,
      notebookId: notebookId,
      template: template,
    ),
  ),
);

/// The page for writing an entry. It saves by itself, so there is nothing to
/// lose by leaving.
///
/// Wide windows have the tools on both sides of the paper. Elsewhere, a
/// button above the title opens them (PN-PLT-008).
class EntryEditorPage extends StatefulWidget {
  const EntryEditorPage({
    required this.data,
    this.entry,
    this.notebookId,
    this.template,
    super.key,
  });

  final AppData data;
  final JournalEntry? entry;
  final EntityId? notebookId;
  final EntryTemplate? template;

  @override
  State<EntryEditorPage> createState() => _EntryEditorPageState();
}

class _EntryEditorPageState extends State<EntryEditorPage> with PageEditing {
  static const _sideToolsFromWidth = 1100.0;

  late final _draft = EntryDraft(
    widget.data,
    entry: widget.entry,
    notebookId: widget.notebookId,
    template: widget.template,
  );

  bool _isLeaving = false;

  @override
  void initState() {
    super.initState();
    openDraft(_draft);
    unawaited(_draft.load());
  }

  /// Saves what is left and goes back.
  Future<void> _leave() async {
    if (_isLeaving) return;
    _isLeaving = true;
    final messenger = ScaffoldMessenger.of(context);
    final isSaved = await _draft.save();
    if (mounted && (isSaved || await confirmLeaving(context)) && mounted) {
      final message = _parting;
      if (isSaved && message != null) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
      Navigator.pop(context);
    }
    _isLeaving = false;
  }

  /// Saves the latest writing, moves the entry to the trash and goes back.
  Future<void> _trash() async {
    if (_isLeaving) return;
    _isLeaving = true;
    final messenger = ScaffoldMessenger.of(context);
    await _draft.save();
    final entry = _draft.stored;
    if (entry != null) {
      await widget.data.trashEntry(entry.id);
      showMovedToTrash(
        messenger,
        widget.data,
        id: entry.id,
        what: entryLabel(entry),
      );
    }
    if (mounted) Navigator.pop(context);
    _isLeaving = false;
  }

  /// Saves the page as one of the owner's templates (PN-UI-009). The entry
  /// itself doesn't change.
  Future<void> _saveAsTemplate() async {
    final data = widget.data;
    final existing = await data.templates.list();
    if (!mounted) return;
    final choice = await askHowToSaveTemplate(
      context,
      name: _draft.title.text.trim(),
      isScrapbook: _draft.layout.isScrapbook,
      existing: existing,
    );
    if (choice == null || _draft.isDisposed) return;
    try {
      await data.saveTemplate(
        OwnTemplate.fromPage(
          name: choice.name,
          page: measuredLayout,
          text: _draft.text.text,
          moodSpot: _draft.moodSpot,
          keepContent: choice.keepContent,
          replacing: choice.replacing,
        ),
      );
      if (mounted) tell('"${choice.name}" is now under Templates');
    } on Exception {
      if (mounted) tell("The template couldn't be saved. Try again.");
    }
  }

  /// What the user should know on leaving, or null if there is nothing.
  String? get _parting {
    if (_draft.isBlank) {
      if (_draft.isStored) {
        return "An entry can't be empty, so its last version was kept";
      }
      return _draft.isChanged
          ? 'Not saved, because it has no title or writing'
          : null;
    }
    if (!_draft.wasMoved) return null;
    // A filed entry leaves the journal's list, so say where it is now.
    final notebook = _draft.notebook;
    return notebook == null
        ? 'Moved to your journal'
        : 'Put in "${notebook.name}"';
  }

  /// Puts a picture on the entry's card, after it is positioned (PN-UI-018).
  Future<void> _useAsCover(EntityId pictureId) async {
    final chosen = await askForEntryCover(
      context,
      widget.data,
      current: _draft.cover,
      picture: pictureId,
    );
    if (chosen != null && !_draft.isDisposed) _draft.cover = chosen.cover;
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
    final width = MediaQuery.sizeOf(context).width;
    final hasSideTools = width >= _sideToolsFromWidth;
    return ListenableBuilder(
      listenable: _draft,
      builder: (context, _) {
        final state = saveState();
        final hasSomething = _draft.isStored || _draft.needsSaving;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_leave());
          },
          child: SaveShortcut(
            onSave: () => unawaited(_leave()),
            child: Scaffold(
              appBar: AppBar(
                // Phones have no room for both.
                title: isNarrow && state != null
                    ? state
                    : Text(_draft.isNew ? 'New entry' : 'Edit entry'),
                actions: [
                  ...pageButtons(),
                  if (!isNarrow && state != null) ...[
                    state,
                    const SizedBox(width: 12),
                  ],
                  Tooltip(
                    message: SaveShortcut.isWorthShowing(context)
                        ? 'Done (Ctrl+Enter)'
                        : 'Done',
                    child: FilledButton.icon(
                      onPressed: _leave,
                      icon: const Icon(Icons.check),
                      label: const Text('Done'),
                    ),
                  ),
                  // Also for a page with only empty boxes, which can become a
                  // template but isn't kept as an entry.
                  if (hasSomething || _draft.layout.isScrapbook)
                    PopupMenuButton<VoidCallback>(
                      tooltip: 'More',
                      enabled: _draft.hasLoadedLayout,
                      onSelected: (action) => action(),
                      itemBuilder: (_) => [
                        ...pageMenuItems(),
                        PageEditing.moreItem(
                          'Save as template\u2026',
                          Icons.dashboard_customize_outlined,
                          () => unawaited(_saveAsTemplate()),
                        ),
                        if (hasSomething)
                          PageEditing.moreItem(
                            'Move to trash',
                            Icons.delete_outline,
                            () => unawaited(_trash()),
                          ),
                      ],
                    )
                  else
                    const SizedBox(width: 16),
                ],
              ),
              bottomNavigationBar: drawingToolbar(),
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
        );
      },
    );
  }

  Widget _side({required double width, required Widget child}) => SizedBox(
    width: width,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 12, 24),
      child: child,
    ),
  );

  Widget _page(BuildContext context, {required bool hasSideTools}) => pageView(
    // On a template, the keyboard would hide what there is to fill in.
    autofocus: _draft.isNew && widget.template == null,
    onUseAsCover: (id) => unawaited(_useAsCover(id)),
    top: [
      if (!hasSideTools) _toolsButton(context),
      titleField(_draft.postIt ?? 'Title (optional)'),
      const SizedBox(height: 16),
      if (_draft.moodSpot == MoodSpot.page) ...[
        Text('How do I feel?', style: Theme.of(context).textTheme.titleMedium),
        MoodPicker(draft: _draft),
        const SizedBox(height: 16),
      ],
    ],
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
}
