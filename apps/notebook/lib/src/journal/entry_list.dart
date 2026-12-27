import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../collections/collection_picker.dart';
import '../covers/cover_dialog.dart';
import '../data/app_data.dart';
import '../trash/trash_messages.dart';
import 'date_text.dart';
import 'entry_card.dart';
import 'entry_editor_page.dart';
import 'entry_list_controller.dart';
import 'quick_top_sliver_list.dart';

/// Journal entries under a heading for each day, newest first (PN-JRN-008).
///
/// The days come from the entries' dates; there is no stored "day"
/// (PN-JRN-009).
class EntryList extends StatefulWidget {
  const EntryList({
    required this.data,
    required this.header,
    required this.empty,
    this.notebookId,
    this.onlyUnfiled = false,
    super.key,
  });

  final AppData data;

  /// Shown above the entries, and scrolls with them.
  final Widget header;

  /// Shown when there are no entries.
  final Widget empty;

  /// Only entries in this notebook, or every entry if null.
  final EntityId? notebookId;

  /// Only entries that are in no notebook.
  final bool onlyUnfiled;

  @override
  State<EntryList> createState() => _EntryListState();
}

class _EntryListState extends State<EntryList> {
  static const _maxWidth = 760.0;

  late final _controller = EntryListController(
    widget.data,
    notebookId: widget.notebookId,
    onlyUnfiled: widget.onlyUnfiled,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_controller.reload());
  }

  @override
  void didUpdateWidget(EntryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onlyUnfiled != oldWidget.onlyUnfiled) {
      _controller.onlyUnfiled = widget.onlyUnfiled;
      unawaited(_controller.reload());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Notes whether the list can be seen: not on a hidden tab, and not behind
  /// another page or a dialog. The controller waits to refresh until it can.
  bool get _isHidden =>
      !TickerMode.valuesOf(context).enabled ||
      !(ModalRoute.isCurrentOf(context) ?? true);

  void _checkHidden() {
    if (_isHidden == _controller.isHidden) return;
    // Refreshing reads the database, so do it after this frame, not now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.isHidden = _isHidden;
    });
  }

  @override
  Widget build(BuildContext context) {
    _checkHidden();
    return _list(context);
  }

  Widget _list(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Long lines are hard to read, so keep the column narrow and centred.
      final side = max(24.0, (constraints.maxWidth - _maxWidth) / 2);
      return ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 16, side, 0),
              sliver: SliverToBoxAdapter(child: widget.header),
            ),
            if (_controller.entries.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, 0, side, 96),
                sliver: QuickTopSliverList.builder(
                  itemCount: _controller.entries.length,
                  itemBuilder: _item,
                ),
              )
            else if (_controller.isLoaded)
              SliverFillRemaining(hasScrollBody: false, child: widget.empty),
          ],
        ),
      );
    },
  );

  Future<void> _trash(JournalEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    await widget.data.trashEntry(entry.id);
    showMovedToTrash(
      messenger,
      widget.data,
      id: entry.id,
      what: entryLabel(entry),
    );
  }

  Widget _item(BuildContext context, int index) {
    final entries = _controller.entries;
    // Fetch the next page shortly before the end comes into view.
    if (index >= entries.length - 10) unawaited(_controller.loadMore());

    final entry = entries[index];
    final startsDay = index == 0 || entries[index - 1].date != entry.date;
    final theme = Theme.of(context);
    return Column(
      key: ValueKey(entry.id),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (startsDay)
          Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 10),
            child: Semantics(
              header: true,
              child: Text(
                dateText(context, entry.date),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SizedBox(
            width: double.infinity,
            child: EntryCard(
              entry: entry,
              pages: widget.data.pages,
              notebookName: widget.notebookId == null
                  ? _controller.notebookOf(entry)?.name
                  : null,
              tags: _controller.tagsOf(entry),
              onTap: () => openEntryEditor(context, widget.data, entry: entry),
              onTrash: () => _trash(entry),
              onCover: canChangeCover(widget.data, entry.cover)
                  ? () => changeEntryCover(context, widget.data, entry)
                  : null,
              onCollections: () => chooseCollectionsFor(
                context,
                widget.data,
                item: entry.id,
                what: entryLabel(entry),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
