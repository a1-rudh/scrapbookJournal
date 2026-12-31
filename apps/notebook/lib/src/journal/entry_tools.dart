import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../collections/collection_picker.dart';
import '../covers/cover_dialog.dart';
import '../covers/cover_picture.dart';
import 'date_text.dart';
import 'entry_draft.dart';
import 'mood_look.dart';

/// What the entry is about: its date, notebook, mood, tags and what the user
/// was up to.
class AboutEntryTools extends StatelessWidget {
  const AboutEntryTools({required this.draft, super.key});

  final EntryDraft draft;

  Future<void> _pickDate(BuildContext context) async {
    final date = draft.date;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(date.year, date.month, date.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (picked == null || !context.mounted) return;
    draft.date = JournalDate.fromDateTime(picked);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Heading('Date'),
        OutlinedButton.icon(
          onPressed: () => _pickDate(context),
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(dateText(context, draft.date)),
        ),
        const _Heading('Notebook'),
        _notebookList(),
        const _Heading('Mood'),
        _moods(context),
        const _Heading('Up to'),
        _upTo(context),
        const _Heading('Tags'),
        _Tags(draft: draft),
        const _Heading('Collections'),
        _collections(context),
        if (canChangeCover(draft.data, draft.cover)) ...[
          const _Heading('Cover picture'),
          _cover(context),
        ],
      ],
    ),
  );

  /// The picture on the entry's card, and a button to change it (PN-UI-018).
  Widget _cover(BuildContext context) {
    final cover = draft.cover;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (cover != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox.square(
              dimension: 96,
              child: CoverPicture(pages: draft.data.pages, cover: cover),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => _chooseCover(context),
          icon: const Icon(Icons.wallpaper_outlined),
          label: Text(cover == null ? 'Add a cover' : 'Change cover'),
        ),
      ],
    );
  }

  Future<void> _chooseCover(BuildContext context) async {
    final chosen = await askForEntryCover(
      context,
      draft.data,
      current: draft.cover,
    );
    if (chosen != null && !draft.isDisposed) draft.cover = chosen.cover;
  }

  /// The collections the entry is in, and a button to choose (PN-UI-006).
  Widget _collections(BuildContext context) {
    final chosen = draft.collections;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (chosen.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final collection in chosen)
                Chip(
                  key: ValueKey(collection.id),
                  avatar: const Icon(Icons.collections_bookmark_outlined),
                  label: Text(collection.name),
                ),
            ],
          ),
        OutlinedButton.icon(
          onPressed: () => _chooseCollections(context),
          icon: const Icon(Icons.collections_bookmark_outlined),
          label: Text(
            chosen.isEmpty ? 'Add to collections' : 'Change collections',
          ),
        ),
      ],
    );
  }

  Future<void> _chooseCollections(BuildContext context) async {
    final title = draft.title.text.trim();
    final picked = await askForCollections(
      context,
      draft.data,
      what: title.isNotEmpty ? title : (draft.postIt ?? 'this entry'),
      chosen: draft.collectionIds,
    );
    // A collection may have been made in the window.
    await draft.reloadCollections();
    if (picked != null) draft.collectionIds = picked;
  }

  Widget _notebookList() => DropdownButton<EntityId?>(
    isExpanded: true,
    // Until the list has loaded, only "No notebook" can be shown.
    value: draft.notebook?.id,
    onChanged: (id) => draft.notebookId = id,
    items: [
      const DropdownMenuItem(value: null, child: Text('No notebook')),
      for (final notebook in draft.notebooks)
        DropdownMenuItem(
          value: notebook.id,
          child: Text(
            notebook.isArchived ? '${notebook.name} (archived)' : notebook.name,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
  );

  /// Anything the user types, emojis included.
  Widget _upTo(BuildContext context) => TextField(
    controller: draft.upTo,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: TextInputAction.done,
    decoration: InputDecoration(
      hintText: '💻 Coding, ☕ coffee...',
      // Phones have emojis on their keyboard already.
      helperText: Theme.of(context).platform == TargetPlatform.windows
          ? 'Windows key + . opens the emojis'
          : null,
      helperMaxLines: 2,
    ),
  );

  /// One emoji for each mood. Pressing the chosen one again removes it.
  Widget _moods(BuildContext context) {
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

/// The entry's tags, and a place to add more.
class _Tags extends StatefulWidget {
  const _Tags({required this.draft});

  final EntryDraft draft;

  @override
  State<_Tags> createState() => _TagsState();
}

class _TagsState extends State<_Tags> {
  static const _maxSuggestions = 8;

  final _name = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Adds what was typed. Commas separate several tags.
  void _addTyped() {
    _name.text.split(',').forEach(widget.draft.addTag);
    _name.clear();
    // Stay here, ready for the next tag.
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final tags = draft.tags;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tags.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in tags)
                InputChip(
                  key: ValueKey(tag.id),
                  label: Text(tag.name),
                  deleteButtonTooltipMessage: 'Remove ${tag.name}',
                  onDeleted: () => draft.removeTag(tag),
                ),
            ],
          ),
        TextField(
          controller: _name,
          focusNode: _focus,
          textInputAction: TextInputAction.done,
          onEditingComplete: _addTyped,
          decoration: InputDecoration(
            hintText: 'Add a tag',
            suffixIcon: IconButton(
              onPressed: _addTyped,
              tooltip: 'Add tag',
              icon: const Icon(Icons.add),
            ),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: _name,
          builder: (context, typed, _) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag
                    in draft.suggestions(typed.text).take(_maxSuggestions))
                  ActionChip(
                    avatar: const Icon(Icons.add),
                    label: Text(tag.name),
                    onPressed: () {
                      draft.addTag(tag.name);
                      _name.clear();
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Help with the writing itself. Only a word count for now.
class WritingTools extends StatelessWidget {
  const WritingTools({required this.draft, super.key});

  final EntryDraft draft;

  static final _word = RegExp(r'\S+');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([draft.text, draft]),
    builder: (context, _) {
      final words = [
        draft.text.text,
        for (final box in draft.layout.boxes) box.text,
      ].fold(0, (sum, text) => sum + _word.allMatches(text).length);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Heading('Length'),
          Text(
            words == 1 ? '1 word' : '$words words',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ],
      );
    },
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
