import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../theme/app_theme.dart';
import 'mood_look.dart';
import 'post_it.dart';

/// One entry in a list: its title, the start of its text, and what it is
/// about.
///
/// A quick capture looks like a yellow sticky note with a turned-up corner
/// (PN-UI-016).
class EntryCard extends StatelessWidget {
  const EntryCard({
    required this.entry,
    required this.notebookName,
    required this.tags,
    required this.onTap,
    this.onTrash,
    super.key,
  });

  final JournalEntry entry;

  /// Null if the entry is in no notebook, or if that is already obvious.
  final String? notebookName;
  final List<Tag> tags;
  final VoidCallback onTap;

  /// Moves the entry to the trash. Without it, the card has no menu.
  final VoidCallback? onTrash;

  /// The start of the text, without blank lines.
  String get _preview {
    final text = entry.text;
    final start = text.length > 500 ? text.substring(0, 500) : text;
    return start.trim().replaceAll(RegExp(r'\s*\n\s*'), '\n');
  }

  /// When the entry was written. Left out if it is about another day, because
  /// the time would look like it belonged to that day.
  String? _time(BuildContext context) {
    final created = entry.createdAt.toLocal();
    if (JournalDate.fromDateTime(created) != entry.date) return null;
    return TimeOfDay.fromDateTime(created).format(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPostIt = postItName(entry) != null;
    return Material(
      color: isPostIt
          ? postItColor(theme.brightness)
          : theme.colorScheme.surfaceContainerLowest,
      elevation: 1,
      shape: isPostIt
          ? const BeveledRectangleBorder(
              borderRadius: BorderRadius.only(bottomRight: Radius.circular(20)),
            )
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _content(context)),
            if (onTrash case final onTrash?)
              Padding(
                padding: const EdgeInsets.only(top: 4, right: 4),
                child: PopupMenuButton<String>(
                  tooltip: 'Options',
                  onSelected: (_) => onTrash(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'trash',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, size: 20),
                          SizedBox(width: 12),
                          Text('Move to trash'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final time = _time(context);
    final notebookName = this.notebookName;
    final mood = entry.mood;
    final postIt = postItName(entry);
    final isPostIt = postIt != null;
    final title = entry.title.isEmpty ? postIt : entry.title;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          if (title != null && title.isNotEmpty)
            Row(
              spacing: 8,
              children: [
                if (isPostIt)
                  Icon(
                    Icons.bolt,
                    color: colors.primary,
                    semanticLabel: 'Quick capture',
                  ),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
          if (entry.text.isNotEmpty)
            Text(
              _preview,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyLarge,
            ),
          if (time != null ||
              notebookName != null ||
              mood != null ||
              entry.upTo.isNotEmpty ||
              tags.isNotEmpty)
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                if (time != null) Text(time, style: small),
                if (notebookName != null)
                  _detail(Icons.auto_stories_outlined, notebookName, small),
                if (mood != null)
                  Text('${mood.emoji} ${mood.label}', style: small),
                if (entry.upTo.isNotEmpty)
                  Text(
                    entry.upTo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: small,
                  ),
                for (final tag in tags)
                  Text(
                    '#${tag.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: small,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _detail(IconData icon, String text, TextStyle? style) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      Icon(icon, size: 16, color: style?.color),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    ],
  );
}
