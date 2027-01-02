import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../journal/page_editing.dart';
import 'page_thumbnail.dart';

/// The pages of a document in order, and which one is open.
typedef OpenPages = ({List<DocumentPage> pages, EntityId? open});

/// What the owner can do with a page from the list.
enum PageAction { moveEarlier, moveLater, moveToDocument, trash }

/// The pages of a document as a list of small pictures (PN-DOC-007, owner's
/// choice of 2026-12-31). Pressing one opens it. Dragging one puts it in
/// another place; with a finger, hold it first, so that the list can scroll.
class PageList extends StatelessWidget {
  const PageList({
    required this.data,
    required this.pages,
    required this.onOpen,
    required this.onMove,
    required this.onAction,
    required this.onAdd,
    super.key,
  });

  final AppData data;
  final ValueListenable<OpenPages> pages;
  final ValueChanged<DocumentPage> onOpen;

  /// Moves a page to an index, counted as if it had already been taken out.
  final void Function(DocumentPage page, int index) onMove;
  final void Function(DocumentPage page, PageAction action) onAction;
  final VoidCallback onAdd;

  static const _pictureWidth = 84.0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: ValueListenableBuilder(
          valueListenable: pages,
          builder: (context, now, _) => ReorderableListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            buildDefaultDragHandles: false,
            itemCount: now.pages.length,
            onReorderItem: (from, to) => onMove(now.pages[from], to),
            itemBuilder: (context, index) => _item(context, now, index),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: OutlinedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Add page'),
        ),
      ),
    ],
  );

  Widget _item(BuildContext context, OpenPages now, int index) {
    final page = now.pages[index];
    final tile = _PageTile(
      data: data,
      page: page,
      number: index + 1,
      isOpen: page.id == now.open,
      canMoveEarlier: index > 0,
      canMoveLater: index < now.pages.length - 1,
      onOpen: () => onOpen(page),
      onAction: (action) => switch (action) {
        PageAction.moveEarlier => onMove(page, index - 1),
        PageAction.moveLater => onMove(page, index + 1),
        _ => onAction(page, action),
      },
    );
    return switch (Theme.of(context).platform) {
      TargetPlatform.android ||
      TargetPlatform.iOS => ReorderableDelayedDragStartListener(
        key: ValueKey(page.id),
        index: index,
        child: tile,
      ),
      _ => ReorderableDragStartListener(
        key: ValueKey(page.id),
        index: index,
        child: tile,
      ),
    };
  }
}

/// What to call a page: its title, or its number in the document.
String pageLabel(DocumentPage page, int number) =>
    page.title.isEmpty ? 'Page $number' : page.title;

class _PageTile extends StatelessWidget {
  const _PageTile({
    required this.data,
    required this.page,
    required this.number,
    required this.isOpen,
    required this.canMoveEarlier,
    required this.canMoveLater,
    required this.onOpen,
    required this.onAction,
  });

  final AppData data;
  final DocumentPage page;
  final int number;
  final bool isOpen;
  final bool canMoveEarlier;
  final bool canMoveLater;
  final VoidCallback onOpen;
  final ValueChanged<PageAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final label = pageLabel(page, number);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Semantics(
        selected: isOpen,
        child: Material(
          color: isOpen ? colors.secondaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 0, 8),
              child: Row(
                children: [
                  PageThumbnail(
                    data: data,
                    page: page,
                    width: PageList._pictureWidth,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: isOpen ? colors.onSecondaryContainer : null,
                          ),
                        ),
                        if (page.title.isNotEmpty)
                          Text(
                            'Page $number',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: isOpen
                                  ? colors.onSecondaryContainer
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'Options for $label',
                    icon: const Icon(Icons.more_vert),
                    iconSize: 20,
                    onSelected: (action) => action(),
                    itemBuilder: (_) => [
                      if (canMoveEarlier)
                        PageEditing.moreItem(
                          'Move earlier',
                          Icons.arrow_upward,
                          () => onAction(PageAction.moveEarlier),
                        ),
                      if (canMoveLater)
                        PageEditing.moreItem(
                          'Move later',
                          Icons.arrow_downward,
                          () => onAction(PageAction.moveLater),
                        ),
                      PageEditing.moreItem(
                        'Move to another document\u2026',
                        Icons.drive_file_move_outline,
                        () => onAction(PageAction.moveToDocument),
                      ),
                      PageEditing.moreItem(
                        'Move page to trash',
                        Icons.delete_outline,
                        () => onAction(PageAction.trash),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
