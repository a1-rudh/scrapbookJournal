import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import 'entry_draft.dart';
import 'mood_look.dart';

/// One emoji for each mood. Pressing the chosen one again removes it
/// (PN-JRN-012).
class MoodPicker extends StatelessWidget {
  const MoodPicker({required this.draft, super.key});

  final EntryDraft draft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          children: [
            for (final mood in Mood.values)
              IconButton(
                isSelected: draft.mood == mood,
                tooltip: mood.label,
                // The tooltip already says which mood it is.
                icon: ExcludeSemantics(
                  child: Text(mood.emoji, style: const TextStyle(fontSize: 22)),
                ),
                style: draft.mood == mood
                    ? IconButton.styleFrom(
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                      )
                    : null,
                onPressed: () => draft.mood = draft.mood == mood ? null : mood,
              ),
          ],
        ),
        Text(
          draft.mood?.label ?? 'Optional',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
