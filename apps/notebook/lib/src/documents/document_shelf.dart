import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../journal/page_editing.dart';
import 'document_actions.dart';
import 'page_thumbnail.dart';

/// A row of document cards that scrolls sideways, on the home page and at the
/// top of a notebook (owner's choices of 2027-01-01). Only the cards in view
/// are built, as each reads its first page.
class DocumentShelf extends StatelessWidget {
  const DocumentShelf({required this.data, required this.documents, super.key});

  final AppData data;
  final List<DocumentSummary> documents;

  static const _height = 158.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    // Taller with large text, so that the writing still fits.
    height: MediaQuery.textScalerOf(context).scale(_height),
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.none,
      itemCount: documents.length,
      separatorBuilder: (_, _) => const SizedBox(width: 16),
      itemBuilder: (context, index) {
        final summary = documents[index];
        final document = summary.document;
        return DocumentTile(
          key: ValueKey(document.id),
          data: data,
          summary: summary,
          onOpen: () => unawaited(openDocument(context, data, document)),
          onRename: () => unawaited(renameDocument(context, data, document)),
          onMove: () => unawaited(moveDocument(context, data, document)),
          onTrash: () => unawaited(trashDocument(context, data, document)),
        );
      },
    ),
  );
}

/// The card of a document: a small picture of its first page, its title, how
/// many pages it has and when it last changed.
class DocumentTile extends StatelessWidget {
  const DocumentTile({
    required this.data,
    required this.summary,
    required this.onOpen,
    required this.onRename,
    required this.onMove,
    required this.onTrash,
    super.key,
  });

  final AppData data;
  final DocumentSummary summary;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onMove;
  final VoidCallback onTrash;

  static const _width = 260.0, _pictureWidth = 94.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = summary.document.title;
    final count = summary.pageCount;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return SizedBox(
      width: MediaQuery.textScalerOf(context).scale(_width),
      child: Material(
        color: colors.surfaceContainerLowest,
        elevation: 1,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (summary.firstPage case final page?)
                  PageThumbnail(data: data, page: page, width: _pictureWidth)
                else
                  SizedBox(
                    width: _pictureWidth,
                    child: Icon(
                      Icons.article_outlined,
                      size: 48,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          overflow: TextOverflow.fade,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        count == 1 ? '1 page' : '$count pages',
                        style: small,
                      ),
                      Text(
                        _changed(context, summary.changedAt),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: small,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 32,
                  height: 32,
                  child: PopupMenuButton<VoidCallback>(
                    tooltip: 'Options for $title',
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    icon: const Icon(Icons.more_vert),
                    onSelected: (action) => action(),
                    itemBuilder: (_) => documentMenu(
                      onRename: onRename,
                      onMove: onMove,
                      onTrash: onTrash,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _changed(BuildContext context, DateTime moment) {
    final local = moment.toLocal();
    final now = DateTime.now();
    bool isOn(DateTime day) => DateUtils.isSameDay(local, day);
    if (isOn(now)) return 'Changed today';
    if (isOn(DateTime(now.year, now.month, now.day - 1))) {
      return 'Changed yesterday';
    }
    final date = MaterialLocalizations.of(context).formatShortDate(local);
    return 'Changed $date';
  }
}

/// What can be done with a document, for the menu on its card and on its page.
List<PopupMenuItem<VoidCallback>> documentMenu({
  required VoidCallback onRename,
  required VoidCallback onMove,
  required VoidCallback onTrash,
}) => [
  PageEditing.moreItem('Rename document\u2026', Icons.edit_outlined, onRename),
  PageEditing.moreItem(
    'Move to a notebook\u2026',
    Icons.drive_file_move_outline,
    onMove,
  ),
  PageEditing.moreItem('Move document to trash', Icons.delete_outline, onTrash),
];
