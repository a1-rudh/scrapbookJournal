import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../pictures/picture_import.dart';
import '../writing/formatting_bar.dart';
import 'drawing_toolbar.dart';
import 'drawing_tools.dart';
import 'page_draft.dart';
import 'reading_column.dart';
import 'scrapbook_page.dart';
import 'text_box_field.dart';

/// What a screen for writing on a page does, whether it is the page of an
/// entry or of a document: shows the draft as plain writing, a column or a
/// whole scrapbook page, adds things to it, and saves it when the app goes to
/// the background.
///
/// Call [openDraft] before the first build.
mixin PageEditing<W extends StatefulWidget> on State<W> {
  /// A window narrower than this has little room in its top bar.
  static const _narrowUnder = 600.0;

  /// A screen whose shorter side is at least this is a tablet, not a phone.
  static const _tabletFromSide = 600.0;

  /// The fewest lines the writing shows, on a plain page and on a scrapbook
  /// page.
  static const _plainLines = 14, _scrapbookLines = 4;

  late PageDraft _draft;

  /// The pen, colours and Undo for drawing boxes.
  late DrawingTools _tools;

  // New for each draft. The first key keeps the cursor where it is when the
  // writing moves into a box on a scrapbook page, and measures it.
  late GlobalKey _writingKey;
  late GlobalKey<ScrapbookPageState> _scrapbookKey;
  late GlobalKey<ReadingColumnState> _columnKey;

  late final AppLifecycleListener _lifecycle;

  /// Whether a narrow screen shows the whole scrapbook page instead of one
  /// column, once the owner has switched. It isn't remembered (owner's choice
  /// of 2026-12-27).
  bool? _wholePageChosen;

  /// How big a scrapbook page is shown; null fits it to the window.
  double? _scale;

  /// The page stops scrolling while it is pinched.
  bool _isPinching = false;

  /// The picture or box whose handles show.
  EntityId? _selected;

  bool _hasDraft = false;

  /// Shows [draft] from now on, and lets go of the one before. The mixin
  /// disposes it.
  void openDraft(PageDraft draft) {
    closeDraft();
    _hasDraft = true;
    _draft = draft;
    draft.writingIn.addListener(_letGoOfDrawing);
    _tools = DrawingTools(draft);
    _writingKey = GlobalKey();
    _scrapbookKey = GlobalKey();
    _columnKey = GlobalKey();
    _selected = null;
    _scale = null;
    _isPinching = false;
  }

  /// Lets go of the draft, if there is one. Until the next [openDraft], don't
  /// build the page.
  void closeDraft() {
    if (!_hasDraft) return;
    _hasDraft = false;
    // Their text fields go away with this frame.
    final (draft, tools) = (_draft, _tools);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      tools.dispose();
      draft.dispose();
    });
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      // Android can close an app in the background without telling it.
      onInactive: () {
        if (_hasDraft) unawaited(_draft.save());
      },
      onExitRequested: () async {
        if (_hasDraft) await _draft.save();
        return AppExitResponse.exit;
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (_hasDraft) {
      _tools.dispose();
      _draft.dispose();
    }
    super.dispose();
  }

  /// The page with every box as tall as it is drawn now.
  PageLayout get measuredLayout =>
      _scrapbookKey.currentState?.measuredLayout() ?? _draft.layout;

  void tell(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  /// Lets the user choose a picture and puts it on the page, below
  /// everything else, or in the spot with [spotId] that waits for one.
  Future<void> _addPicture({EntityId? spotId}) async {
    final draft = _draft;
    final files = draft.data.pictureFiles;
    if (files == null) return;
    try {
      final chosen = await files.choose();
      if (chosen == null || !mounted) return;
      final picture = await keepPicture(draft.data.pages, chosen);
      if (!mounted || draft.isDisposed) return;
      if (spotId != null) {
        draft.fillSpot(spotId, picture);
        return;
      }
      final piece = draft.addPicture(picture, textBottom: _textBottom());
      setState(() => _selected = piece.id);
    } on Exception catch (error) {
      if (mounted) tell(pictureProblem(error));
    }
  }

  /// Adds an empty text box below everything else, ready for writing.
  void _addTextBox() {
    final box = _draft.addTextBox(textBottom: _textBottom());
    setState(() => _selected = box.id);
    // The new box only takes the focus when nothing else has it.
    _stopWriting();
  }

  /// Adds an empty drawing box below everything else, chosen, so that its
  /// toolbar shows.
  void _addDrawing() {
    final drawing = _draft.addDrawingBox(textBottom: _textBottom());
    _select(drawing.id);
  }

  /// Chooses the picture or box with [id], or none. Choosing a drawing stops
  /// the writing, so that there is one toolbar and one Undo at a time.
  void _select(EntityId? id) {
    setState(() => _selected = id);
    if (_hasChosenDrawing) _stopWriting();
  }

  /// Takes the focus from the field being written in.
  ///
  /// A menu that just closed gives the focus back to where it was, so this
  /// looks for the field that would get it.
  void _stopWriting() {
    FocusNode? field = FocusScope.of(context);
    while (field is FocusScopeNode) {
      field = field.focusedChild;
    }
    field?.unfocus();
  }

  bool get _hasChosenDrawing =>
      _draft.layout.drawings.any((drawing) => drawing.id == _selected);

  void _letGoOfDrawing() {
    if (!mounted || !_hasDraft || _draft.writingIn.value == null) return;
    if (_hasChosenDrawing) setState(() => _selected = null);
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
    final content = _draft.text.contentKey.currentContext?.findRenderObject();
    if (content is RenderBox && content.hasSize) {
      final line =
          MediaQuery.textScalerOf(context).scale(TextBoxField.fontSize) *
          (TextBoxField.lineHeight / TextBoxField.fontSize);
      final used = max(1, (content.size.height / line).ceil());
      height -= (max(_plainLines, used) - max(_scrapbookLines, used)) * line;
    }
    return PageLayout.firstWritingTop + height;
  }

  /// Whether the top bar has little room.
  bool get isNarrow => MediaQuery.sizeOf(context).width < _narrowUnder;

  /// Too narrow for the whole page at actual size.
  bool get _isPageNarrow =>
      MediaQuery.sizeOf(context).width < Placement.pageWidth + 48;

  /// A phone opens the column, a tablet the whole page (owner's choices of
  /// 2026-12-27).
  bool get _showsWholePage =>
      _wholePageChosen ??
      MediaQuery.sizeOf(context).shortestSide >= _tabletFromSide;

  bool get _canZoom =>
      _draft.layout.isScrapbook && _isPageNarrow && _showsWholePage;

  void _zoom() => setState(() => _scale = _scale == null ? 1 : null);

  String get _zoomLabel => _scale == null ? 'Actual size' : 'Fit to screen';
  IconData get _zoomIcon =>
      _scale == null ? Icons.zoom_in : Icons.fit_screen_outlined;

  /// The buttons for the page in the top bar: which view, zoom, and Add.
  List<Widget> pageButtons() => [
    if (_draft.layout.isScrapbook && _isPageNarrow)
      IconButton(
        tooltip: _showsWholePage ? 'Reading view' : 'Whole page',
        icon: Icon(
          _showsWholePage
              ? Icons.view_agenda_outlined
              : Icons.dashboard_outlined,
        ),
        onPressed: () => setState(() {
          _wholePageChosen = !_showsWholePage;
          _scale = null;
        }),
      ),
    if (_canZoom && !isNarrow)
      IconButton(tooltip: _zoomLabel, icon: Icon(_zoomIcon), onPressed: _zoom),
    // One menu, so that a phone's top bar has room.
    PopupMenuButton<VoidCallback>(
      tooltip: 'Add',
      icon: const Icon(Icons.add_box_outlined),
      enabled: _draft.hasLoadedLayout,
      onSelected: (add) => add(),
      itemBuilder: (_) => [
        moreItem('Text box', Icons.post_add, _addTextBox),
        if (_draft.data.pictureFiles != null)
          moreItem(
            'Picture',
            Icons.add_photo_alternate_outlined,
            () => unawaited(_addPicture()),
          ),
        moreItem('Drawing', Icons.draw_outlined, _addDrawing),
      ],
    ),
  ];

  /// What the page adds to the More menu: on a phone the top bar has no room
  /// for the zoom button.
  List<PopupMenuItem<VoidCallback>> pageMenuItems() => [
    if (_canZoom && isNarrow) moreItem(_zoomLabel, _zoomIcon, _zoom),
  ];

  static PopupMenuItem<VoidCallback> moreItem(
    String name,
    IconData icon,
    VoidCallback action,
  ) => PopupMenuItem(
    value: action,
    child: Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        // Large text goes on a second line, as a menu has a widest size.
        Flexible(child: Text(name)),
      ],
    ),
  );

  /// Says whether the writing is saved, or null before there is any.
  Text? saveState({TextStyle? style}) {
    final theme = Theme.of(context);
    final isWaiting = _draft.needsSaving;
    if (!_draft.hasFailed && !isWaiting && !_draft.isStored) return null;
    return Text(
      _draft.hasFailed ? 'Not saved' : (isWaiting ? 'Saving...' : 'Saved'),
      style: (style ?? theme.textTheme.bodyMedium)?.copyWith(
        color: _draft.hasFailed
            ? theme.colorScheme.error
            : theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  /// The pen and colours, while a drawing is chosen, otherwise null.
  Widget? drawingToolbar() => _hasChosenDrawing
      ? DrawingToolbar(
          tools: _tools,
          onDone: () => setState(() => _selected = null),
        )
      : null;

  /// The page itself, with [top] above it, scrolling together. With
  /// [autofocus], a plain page is ready for writing.
  Widget pageView({
    required List<Widget> top,
    required bool autofocus,
    ValueChanged<EntityId>? onUseAsCover,
  }) {
    final isScrapbook = _draft.layout.isScrapbook;
    Widget writing(BoxStyle style, {int minLines = _scrapbookLines}) =>
        TextBoxField(
          key: _writingKey,
          controller: _draft.text,
          style: style,
          autofocus: autofocus,
          minLines: minLines,
          isReadOnly: !_draft.hasLoadedLayout,
        );
    final page = SingleChildScrollView(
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
              ...top,
              if (isScrapbook && _isPageNarrow && !_showsWholePage)
                ReadingColumn(
                  key: _columnKey,
                  draft: _draft,
                  writing: writing,
                  selected: _selected,
                  onSelect: _select,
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
                  onSelect: _select,
                  tools: _tools,
                  onFillSpot: (id) => unawaited(_addPicture(spotId: id)),
                  onUseAsCover: onUseAsCover,
                )
              else
                writing(const BoxStyle(), minLines: _plainLines),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: page),
        // Here rather than at the bottom of the window, where a phone's
        // keyboard would cover it.
        FormattingBar(writingIn: _draft.writingIn),
      ],
    );
  }

  /// The page's title, above it.
  Widget titleField(String hint) => TextField(
    controller: _draft.title,
    style: Theme.of(context).textTheme.headlineMedium,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: TextInputAction.next,
    decoration: InputDecoration(hintText: hint, border: InputBorder.none),
  );
}
