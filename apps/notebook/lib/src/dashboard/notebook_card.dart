import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../covers/cover_dialog.dart';
import '../covers/cover_picture.dart';
import '../data/app_data.dart';

enum NotebookAction {
  rename,
  cover,
  togglePin,
  moveEarlier,
  moveLater,
  collections,
  archive,
  restore,
  trash,
}

/// A notebook drawn as a small book: a coloured cover, a darker spine and a
/// paper label with the name. A cover picture fills the front instead of the
/// colour (PN-UI-018).
class NotebookCard extends StatelessWidget {
  const NotebookCard({
    required this.notebook,
    required this.data,
    required this.onOpen,
    required this.onAction,
    this.canMoveEarlier = false,
    this.canMoveLater = false,
    super.key,
  });

  final Notebook notebook;

  /// Where the cover picture is kept.
  final AppData data;
  final VoidCallback onOpen;
  final ValueChanged<NotebookAction> onAction;

  /// Whether the menu offers to move the card, for those who can't drag
  /// (PN-UI-004).
  final bool canMoveEarlier;
  final bool canMoveLater;

  /// Cover colours, all dark enough for white icons.
  static const _covers = [
    Color(0xFF5F6F1E), // Olive, from the app's lemon green.
    Color(0xFF8C4A32), // Terracotta.
    Color(0xFF2F6266), // Teal.
    Color(0xFF7A3B52), // Plum.
    Color(0xFF3F5580), // Ink blue.
    Color(0xFF80601A), // Mustard.
  ];

  /// Picked from the id, so a notebook always keeps its colour.
  Color get _cover =>
      _covers[int.parse(notebook.id.value.substring(0, 6), radix: 16) %
          _covers.length];

  @override
  Widget build(BuildContext context) => Material(
    color: _cover,
    elevation: 4,
    shadowColor: Colors.black54,
    clipBehavior: Clip.antiAlias,
    borderRadius: const BorderRadius.horizontal(
      left: Radius.circular(4),
      right: Radius.circular(12),
    ),
    child: InkWell(
      onTap: onOpen,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(width: 14, child: ColoredBox(color: Colors.black26)),
          Expanded(child: _front()),
        ],
      ),
    ),
  );

  Widget _front() {
    final cover = notebook.cover;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (cover != null) ...[
          CoverPicture(pages: data.pages, cover: cover),
          const _Shade(),
        ],
        Column(
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  if (notebook.isPinned)
                    const Padding(
                      padding: EdgeInsets.only(left: 12),
                      child: Icon(
                        Icons.push_pin,
                        size: 20,
                        color: Colors.white,
                        semanticLabel: 'Pinned',
                      ),
                    ),
                  const Spacer(),
                  _menu(),
                ],
              ),
            ),
            Expanded(
              child: cover == null
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 28),
                      child: Center(child: NotebookNameLabel(notebook.name)),
                    )
                  : NameOnCover(notebook.name),
            ),
          ],
        ),
      ],
    );
  }

  Widget _menu() => PopupMenuButton<NotebookAction>(
    tooltip: 'Options for ${notebook.name}',
    icon: const Icon(Icons.more_vert, color: Colors.white),
    onSelected: onAction,
    itemBuilder: (_) => [
      if (notebook.isArchived)
        _item(NotebookAction.restore, Icons.unarchive_outlined, 'Restore')
      else ...[
        _item(NotebookAction.rename, Icons.edit_outlined, 'Rename'),
        if (canChangeCover(data, notebook.cover))
          _item(
            NotebookAction.cover,
            Icons.wallpaper_outlined,
            'Cover picture…',
          ),
        _item(
          NotebookAction.togglePin,
          notebook.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
          notebook.isPinned ? 'Unpin' : 'Pin',
        ),
        if (canMoveEarlier)
          _item(NotebookAction.moveEarlier, Icons.arrow_back, 'Move earlier'),
        if (canMoveLater)
          _item(NotebookAction.moveLater, Icons.arrow_forward, 'Move later'),
        _item(
          NotebookAction.collections,
          Icons.collections_bookmark_outlined,
          'Add to collections…',
        ),
        _item(NotebookAction.archive, Icons.archive_outlined, 'Archive'),
      ],
      _item(NotebookAction.trash, Icons.delete_outline, 'Move to trash'),
    ],
  );

  static PopupMenuItem<NotebookAction> _item(
    NotebookAction action,
    IconData icon,
    String label,
  ) => PopupMenuItem(
    value: action,
    child: Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        // Wraps rather than overflows with large text on a phone.
        Flexible(child: Text(label)),
      ],
    ),
  );
}

/// Darkens the top of a cover picture, so that the white pin and menu can be
/// seen on any picture.
class _Shade extends StatelessWidget {
  const _Shade();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x80000000), Color(0x00000000)],
        stops: [0, 0.3],
      ),
    ),
  );
}

/// The name near the bottom of a cover picture, so that more of it shows.
class NameOnCover extends StatelessWidget {
  const NameOnCover(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Align(
      alignment: Alignment.bottomCenter,
      child: NotebookNameLabel(name),
    ),
  );
}

/// The paper label on the cover. Cream in light and dark mode alike.
class NotebookNameLabel extends StatelessWidget {
  const NotebookNameLabel(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFCF4),
      borderRadius: BorderRadius.circular(3),
      border: Border.all(color: const Color(0xFFD5C7AD)),
    ),
    child: Text(
      name,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontSize: 18, color: const Color(0xFF332B20)),
    ),
  );
}
