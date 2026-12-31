import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../covers/cover_picture.dart';
import '../journal/date_text.dart';
import '../journal/entry_card.dart';
import '../journal/post_it.dart';
import '../theme/app_theme.dart';
import '../trash/trash_messages.dart';

/// The name of a shelf on the dashboard, with its buttons, over a thin
/// plank.
class ShelfHeading extends StatelessWidget {
  const ShelfHeading({required this.title, this.actions = const [], super.key});

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              Wrap(children: actions),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}

/// A row of tiles that scrolls sideways. It holds only a few tiles, so all
/// of them are built at once.
class ShelfRow extends StatelessWidget {
  const ShelfRow({required this.height, required this.children, super.key});

  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // Taller with large text, so that the writing still fits.
    final scaled = MediaQuery.textScalerOf(context).scale(height);
    return SizedBox(
      height: scaled,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 4),
        clipBehavior: Clip.none,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: children,
        ),
      ),
    );
  }
}

/// A small card for an entry on the journal shelf. A quick capture looks
/// like a sticky note (PN-UI-016).
class EntryTile extends StatelessWidget {
  const EntryTile({
    required this.entry,
    required this.pages,
    required this.onTap,
    this.onCollections,
    this.onTrash,
    this.onCover,
    super.key,
  });

  static const width = 220.0;
  static const _coverHeight = 84.0;

  /// How tall the shelf is, and how tall if any tile has a cover.
  static const height = 150.0, heightWithCovers = 210.0;

  final JournalEntry entry;

  /// Where the cover picture is kept.
  final PageRepository pages;
  final VoidCallback onTap;
  final VoidCallback? onCollections;
  final VoidCallback? onTrash;
  final VoidCallback? onCover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isPostIt = postItName(entry) != null;
    final title = entryLabel(entry);
    final text = entry.text.trim().replaceAll(RegExp(r'\s*\n\s*'), '\n');
    return SizedBox(
      width: MediaQuery.textScalerOf(context).scale(width),
      child: Material(
        color: isPostIt
            ? postItColor(theme.brightness)
            : colors.surfaceContainerLowest,
        elevation: 1,
        shape: isPostIt
            ? const BeveledRectangleBorder(
                borderRadius: BorderRadius.only(
                  bottomRight: Radius.circular(16),
                ),
              )
            : RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (entry.cover case final cover?)
                SizedBox(
                  height: MediaQuery.textScalerOf(context).scale(_coverHeight),
                  child: CoverPicture(pages: pages, cover: cover),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Row(
                        spacing: 6,
                        children: [
                          if (isPostIt)
                            Icon(
                              Icons.bolt,
                              size: 18,
                              color: colors.primary,
                              semanticLabel: 'Quick capture',
                            ),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          if (onCollections != null ||
                              onTrash != null ||
                              onCover != null)
                            SizedBox.square(
                              dimension: 24,
                              child: EntryMenu(
                                onCover: onCover,
                                onCollections: onCollections,
                                onTrash: onTrash,
                                compact: true,
                                tooltip: 'Options for $title',
                              ),
                            ),
                        ],
                      ),
                      Expanded(
                        child: text.isEmpty || text == title
                            ? const SizedBox.shrink()
                            : Text(
                                text,
                                overflow: TextOverflow.fade,
                                style: theme.textTheme.bodyMedium,
                              ),
                      ),
                      Text(
                        dateText(context, entry.date),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A collection on the collections shelf.
class CollectionTile extends StatelessWidget {
  const CollectionTile({
    required this.collection,
    required this.onTap,
    super.key,
  });

  static const width = 180.0;

  final Collection collection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SizedBox(
      width: MediaQuery.textScalerOf(context).scale(width),
      child: Material(
        color: colors.secondaryContainer,
        elevation: 1,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.collections_bookmark_outlined,
                  color: colors.onSecondaryContainer,
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Text(
                    collection.name,
                    overflow: TextOverflow.fade,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.onSecondaryContainer,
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
}
