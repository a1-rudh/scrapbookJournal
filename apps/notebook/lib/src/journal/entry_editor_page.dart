import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/rendering.dart' show RenderEditable;
import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../pictures/picture_import.dart';
import '../shell/confirm_leaving.dart';
import '../shell/save_shortcut.dart';
import '../templates/save_template_dialog.dart';
import '../trash/trash_messages.dart';
import 'date_text.dart';
import 'drawing_toolbar.dart';
import 'drawing_tools.dart';
import 'entry_draft.dart';
import 'entry_tools.dart';
import 'mood_look.dart';
import 'mood_picker.dart';
import 'reading_column.dart';
import 'scrapbook_page.dart';
import 'text_box_field.dart';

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

class _EntryEditorPageState extends State<EntryEditorPage> {
  static const _sideToolsFromWidth = 1100.0;
  static const _saveStateFromWidth = 600.0;

  late final _draft = EntryDraft(
    widget.data,
    entry: widget.entry,
    notebookId: widget.notebookId,
    template: widget.template,
  );

  /// The pen, colours and Undo for drawing boxes.
  late final _tools = DrawingTools(_draft);

  late final AppLifecycleListener _lifecycle;
  bool _isLeaving = false;

  /// The writing's paper, which moves into a box on a scrapbook page. The key
  /// keeps the cursor where it is when it moves, and measures it.
  final _writingKey = GlobalKey();
  final _scrapbookKey = GlobalKey<ScrapbookPageState>();
  final _columnKey = GlobalKey<ReadingColumnState>();

  /// Whether a narrow screen shows the whole scrapbook page instead of one
  /// column, once the owner has switched. It isn't remembered (owner's choice
  /// of 2026-12-27).
  bool? _wholePageChosen;

  /// A screen whose shorter side is at least this is a tablet, not a phone.
  static const _tabletFromSide = 600.0;

  /// How big a scrapbook page is shown; null fits it to the window.
  double? _scale;

  /// The page stops scrolling while it is pinched.
  bool _isPinching = false;

  /// The picture whose handles show.
  EntityId? _selected;

  @override
  void initState() {
    super.initState();
    unawaited(_draft.load());
    _lifecycle = AppLifecycleListener(
      // Android can close an app in the background without telling it.
      onInactive: () => unawaited(_draft.save()),
      onExitRequested: () async {
        await _draft.save();
        return AppExitResponse.exit;
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _tools.dispose();
    _draft.dispose();
    super.dispose();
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
    final messenger = ScaffoldMessenger.of(context);
    void tell(String message) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
          page: _scrapbookKey.currentState?.measuredLayout() ?? _draft.layout,
          text: _draft.text.text,
          moodSpot: _draft.moodSpot,
          keepContent: choice.keepContent,
          replacing: choice.replacing,
        ),
      );
      tell('"${choice.name}" is now under Templates');
    } on Exception {
      tell("The template couldn't be saved. Try again.");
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

  /// Lets the user choose a picture and puts it on the page, below
  /// everything else, or in the spot with [spotId] that waits for one.
  Future<void> _addPicture({EntityId? spotId}) async {
    final files = widget.data.pictureFiles;
    if (files == null) return;
    final messenger = ScaffoldMessenger.of(context);
    void tell(String message) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    try {
      final chosen = await files.choose();
      if (chosen == null || !mounted) return;
      final picture = await keepPicture(widget.data.pages, chosen);
      if (!mounted || _draft.isDisposed) return;
      if (spotId != null) {
        _draft.fillSpot(spotId, picture);
        return;
      }
      final piece = _draft.addPicture(picture, textBottom: _textBottom());
      setState(() => _selected = piece.id);
    } on Exception catch (error) {
      tell(pictureProblem(error));
    }
  }

  /// Adds an empty text box below everything else, ready for writing.
  void _addTextBox() {
    final box = _draft.addTextBox(textBottom: _textBottom());
    setState(() => _selected = box.id);
  }

  /// Adds an empty drawing box below everything else, chosen, so that its
  /// toolbar shows.
  void _addDrawing() {
    final drawing = _draft.addDrawingBox(textBottom: _textBottom());
    setState(() => _selected = drawing.id);
  }

  /// How far down the writing reaches, in page units, once the page is a
  /// scrapbook page.
  ///
  /// A plain page shows at least [_plainLines] lines, but on a scrapbook page
  /// the writing shrinks to its text (at least [_scrapbookLines] lines). So on
  /// a plain page the empty lines that will go are left out.
  double _textBottom() {
    if (_scrapbookKey.currentState case final page?) return page.textBottom();
    if (_columnKey.currentState case final column?) return column.textBottom();
    final box = _writingKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return PageLayout.firstWritingTop;
    var height = box.size.height;
    if (_editableIn(box) case final editable?) {
      final line = editable.preferredLineHeight;
      final end = editable.getLocalRectForCaret(
        TextPosition(offset: editable.plainText.length),
      );
      final used = max(1, (end.bottom / line).ceil());
      height -= (max(_plainLines, used) - max(_scrapbookLines, used)) * line;
    }
    return PageLayout.firstWritingTop + height;
  }

  static RenderEditable? _editableIn(RenderObject object) {
    if (object is RenderEditable) return object;
    RenderEditable? found;
    object.visitChildren((child) => found ??= _editableIn(child));
    return found;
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
    final isNarrow = width < _saveStateFromWidth;
    // Too narrow for the whole page at actual size.
    final isPageNarrow = width < Placement.pageWidth + 48;
    // A phone opens the column, a tablet the whole page (owner's choices of
    // 2026-12-27).
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= _tabletFromSide;
    final showsWholePage = _wholePageChosen ?? isTablet;
    return ListenableBuilder(
      listenable: _draft,
      builder: (context, _) {
        final saveState = _saveState(context);
        final canZoom =
            _draft.layout.isScrapbook && isPageNarrow && showsWholePage;
        final zoomLabel = _scale == null ? 'Actual size' : 'Fit to screen';
        final zoomIcon = _scale == null
            ? Icons.zoom_in
            : Icons.fit_screen_outlined;
        void zoom() => setState(() => _scale = _scale == null ? 1 : null);
        // A phone has no room for the zoom button too, so it is in the menu.
        final zoomInMenu = canZoom && isNarrow;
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
                title: isNarrow && saveState != null
                    ? saveState
                    : Text(_draft.isNew ? 'New entry' : 'Edit entry'),
                actions: [
                  if (_draft.layout.isScrapbook && isPageNarrow)
                    IconButton(
                      tooltip: showsWholePage ? 'Reading view' : 'Whole page',
                      icon: Icon(
                        showsWholePage
                            ? Icons.view_agenda_outlined
                            : Icons.dashboard_outlined,
                      ),
                      onPressed: () => setState(() {
                        _wholePageChosen = !showsWholePage;
                        _scale = null;
                      }),
                    ),
                  if (canZoom && !zoomInMenu)
                    IconButton(
                      tooltip: zoomLabel,
                      icon: Icon(zoomIcon),
                      onPressed: zoom,
                    ),
                  // One menu, so that a phone's top bar has room.
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'Add',
                    icon: const Icon(Icons.add_box_outlined),
                    enabled: _draft.hasLoadedLayout,
                    onSelected: (add) => add(),
                    itemBuilder: (_) => [
                      _addItem('Text box', Icons.post_add, _addTextBox),
                      if (widget.data.pictureFiles != null)
                        _addItem(
                          'Picture',
                          Icons.add_photo_alternate_outlined,
                          () => unawaited(_addPicture()),
                        ),
                      _addItem('Drawing', Icons.draw_outlined, _addDrawing),
                    ],
                  ),
                  if (!isNarrow && saveState != null) ...[
                    saveState,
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
                    PopupMenuButton<String>(
                      tooltip: 'More',
                      enabled: _draft.hasLoadedLayout,
                      onSelected: (value) => switch (value) {
                        'zoom' => zoom(),
                        'template' => unawaited(_saveAsTemplate()),
                        _ => unawaited(_trash()),
                      },
                      itemBuilder: (_) => [
                        if (zoomInMenu) _moreItem('zoom', zoomLabel, zoomIcon),
                        _moreItem(
                          'template',
                          'Save as template\u2026',
                          Icons.dashboard_customize_outlined,
                        ),
                        if (hasSomething)
                          _moreItem(
                            'trash',
                            'Move to trash',
                            Icons.delete_outline,
                          ),
                      ],
                    )
                  else
                    const SizedBox(width: 16),
                ],
              ),
              bottomNavigationBar: _isDrawingChosen
                  ? DrawingToolbar(
                      tools: _tools,
                      onDone: () => setState(() => _selected = null),
                    )
                  : null,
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
                      child: _page(
                        context,
                        hasSideTools: hasSideTools,
                        asColumn: isPageNarrow && !showsWholePage,
                      ),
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

  bool get _isDrawingChosen =>
      _draft.layout.drawings.any((drawing) => drawing.id == _selected);

  static PopupMenuItem<String> _moreItem(
    String value,
    String name,
    IconData icon,
  ) => PopupMenuItem(
    value: value,
    child: Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        // Large text goes on a second line, as a menu has a widest size.
        Flexible(child: Text(name)),
      ],
    ),
  );

  static PopupMenuItem<VoidCallback> _addItem(
    String name,
    IconData icon,
    VoidCallback add,
  ) => PopupMenuItem(
    value: add,
    child: Row(
      children: [Icon(icon, size: 20), const SizedBox(width: 12), Text(name)],
    ),
  );

  /// Says whether the writing is saved, or null before there is any.
  Text? _saveState(BuildContext context) {
    final theme = Theme.of(context);
    final isWaiting = _draft.needsSaving;
    if (!_draft.hasFailed && !isWaiting && !_draft.isStored) return null;
    return Text(
      _draft.hasFailed ? 'Not saved' : (isWaiting ? 'Saving...' : 'Saved'),
      style: theme.textTheme.bodyMedium?.copyWith(
        color: _draft.hasFailed
            ? theme.colorScheme.error
            : theme.colorScheme.onSurfaceVariant,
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

  Widget _page(
    BuildContext context, {
    required bool hasSideTools,
    required bool asColumn,
  }) {
    final isScrapbook = _draft.layout.isScrapbook;
    Widget writing(BoxStyle style) =>
        _textField(context, minLines: _scrapbookLines, style: style);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      physics: _isPinching ? const NeverScrollableScrollPhysics() : null,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isScrapbook ? Placement.pageWidth : 760,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!hasSideTools) _toolsButton(context),
              _titleField(context),
              const SizedBox(height: 16),
              if (_draft.moodSpot == MoodSpot.page) ...[
                Text(
                  'How do I feel?',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                MoodPicker(draft: _draft),
                const SizedBox(height: 16),
              ],
              if (isScrapbook && asColumn)
                ReadingColumn(
                  key: _columnKey,
                  draft: _draft,
                  writing: writing,
                  selected: _selected,
                  onSelect: (id) => setState(() => _selected = id),
                  tools: _tools,
                  onFillSpot: (id) => unawaited(_addPicture(spotId: id)),
                )
              else if (isScrapbook)
                ScrapbookPage(
                  key: _scrapbookKey,
                  draft: _draft,
                  writing: writing,
                  scale: _scale,
                  onZoom: (scale) => setState(() => _scale = scale),
                  onPinch: (isPinching) =>
                      setState(() => _isPinching = isPinching),
                  selected: _selected,
                  onSelect: (id) => setState(() => _selected = id),
                  tools: _tools,
                  onFillSpot: (id) => unawaited(_addPicture(spotId: id)),
                )
              else
                _textField(context),
            ],
          ),
        ),
      ),
    );
  }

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

  /// The fewest lines the writing shows, on a plain page and on a scrapbook
  /// page.
  static const _plainLines = 14, _scrapbookLines = 4;

  Widget _textField(
    BuildContext context, {
    int minLines = _plainLines,
    BoxStyle style = const BoxStyle(),
  }) => TextBoxField(
    key: _writingKey,
    controller: _draft.text,
    style: style,
    // On a template, the keyboard would hide what there is to fill in.
    autofocus: _draft.isNew && widget.template == null,
    minLines: minLines,
  );
}
