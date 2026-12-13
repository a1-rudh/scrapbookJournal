import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

/// One entry in a list: its title, the start of its text, and where it is
/// filed.
class EntryCard extends StatelessWidget {
  const EntryCard({
    required this.entry,
    required this.notebookName,
    required this.onTap,
    super.key,
  });

  final JournalEntry entry;

  /// Null if the entry is in no notebook, or if that is already obvious.
  final String? notebookName;
  final VoidCallback onTap;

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
    final colors = theme.colorScheme;
    final time = _time(context);
    final notebookName = this.notebookName;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );

    return Material(
      color: colors.surfaceContainerLowest,
      elevation: 1,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              if (entry.title.isNotEmpty)
                Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge,
                ),
              if (entry.text.isNotEmpty)
                Text(
                  _preview,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge,
                ),
              if (time != null || notebookName != null)
                Row(
                  children: [
                    if (time != null) Text(time, style: small),
                    if (time != null && notebookName != null)
                      const SizedBox(width: 16),
                    if (notebookName != null) ...[
                      Icon(
                        Icons.auto_stories_outlined,
                        size: 16,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          notebookName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: small,
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
