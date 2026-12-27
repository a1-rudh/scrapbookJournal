import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../pictures/picture_files.dart';
import '../pictures/picture_import.dart';

/// One place where a cover shows, to position the picture in. [over] is what
/// covers part of it, such as a notebook's name.
typedef CoverShape = ({Size size, Widget? over});

/// An entry's cover is a square on its card, and wide on its tile.
const _entryShapes = <CoverShape>[
  (size: Size(140, 140), over: null),
  (size: Size(220, 84), over: null),
];

/// Lets the owner choose, position or remove the cover of an entry
/// (PN-UI-018).
///
/// Returns null if they cancelled. With [picture], one already in the notes
/// is offered instead of choosing a file.
Future<({Cover? cover})?> askForEntryCover(
  BuildContext context,
  AppData data, {
  Cover? current,
  EntityId? picture,
}) => askForCover(
  context,
  data,
  shapes: _entryShapes,
  current: current,
  picture: picture,
);

/// Changes the cover of an entry from its card.
Future<void> changeEntryCover(
  BuildContext context,
  AppData data,
  JournalEntry entry,
) async {
  final chosen = await askForEntryCover(context, data, current: entry.cover);
  if (chosen != null) await data.saveEntry(entry.withCover(chosen.cover));
}

/// Whether to offer covers: a device that can't choose pictures can still
/// change or remove a cover that is there.
bool canChangeCover(AppData data, Cover? current) =>
    data.pictureFiles != null || current != null;

/// See [askForEntryCover]. [shapes] are the places where the cover shows.
Future<({Cover? cover})?> askForCover(
  BuildContext context,
  AppData data, {
  required List<CoverShape> shapes,
  Cover? current,
  EntityId? picture,
}) async {
  final _Look? look;
  if (picture ?? current?.pictureId case final id?) {
    // A picture chosen again keeps its position.
    final start = current?.pictureId == id ? current! : Cover(pictureId: id);
    look = await _stored(data, start);
  } else {
    look = await _choose(data);
  }
  if (look == null || !context.mounted) return null;
  return showDialog<({Cover? cover})>(
    context: context,
    builder: (_) => _CoverDialog(
      data: data,
      shapes: shapes,
      start: look!,
      canRemove: current != null,
    ),
  );
}

/// The picture shown in the window: one just chosen, one already in the
/// notes, or neither, with the [problem].
typedef _Look = ({
  Uint8List? bytes,
  double aspectRatio,
  ChosenPicture? chosen,
  Cover? stored,
  String? problem,
});

_Look _failed(String problem) =>
    (bytes: null, aspectRatio: 1, chosen: null, stored: null, problem: problem);

Future<_Look> _stored(AppData data, Cover cover) async {
  try {
    final bytes = await data.pages.pictureBytes(cover.pictureId);
    if (bytes == null) return _failed('The picture is missing');
    final (width, height) = await pictureSize(bytes);
    return (
      bytes: bytes,
      aspectRatio: width / height,
      chosen: null,
      stored: cover,
      problem: null,
    );
  } on Exception catch (error) {
    return _failed(pictureProblem(error));
  }
}

/// Null if the owner cancelled.
Future<_Look?> _choose(AppData data) async {
  try {
    final chosen = await data.pictureFiles?.choose();
    if (chosen == null) return null;
    final (width, height) = await pictureSize(chosen.bytes);
    return (
      bytes: chosen.bytes,
      aspectRatio: width / height,
      chosen: chosen,
      stored: null,
      problem: null,
    );
  } on Exception catch (error) {
    return _failed(pictureProblem(error));
  }
}

class _CoverDialog extends StatefulWidget {
  const _CoverDialog({
    required this.data,
    required this.shapes,
    required this.start,
    required this.canRemove,
  });

  final AppData data;
  final List<CoverShape> shapes;
  final _Look start;
  final bool canRemove;

  @override
  State<_CoverDialog> createState() => _CoverDialogState();
}

class _CoverDialogState extends State<_CoverDialog> {
  late _Look _look = widget.start;
  late double _x = _look.stored?.x ?? 0;
  late double _y = _look.stored?.y ?? 0;
  late String? _problem = _look.problem;
  bool _isBusy = false;

  Future<void> _chooseAnother() async {
    setState(() => _isBusy = true);
    final look = await _choose(widget.data);
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      if (look == null) return;
      _problem = look.problem;
      // Keep the picture that was there if the new one can't be used.
      if (look.bytes == null) return;
      _look = look;
      _x = _y = 0;
    });
  }

  /// A new picture is only kept in the notes now, so cancelling leaves
  /// nothing behind.
  Future<void> _save() async {
    setState(() => _isBusy = true);
    try {
      final id = switch (_look.chosen) {
        final chosen? => (await keepPicture(widget.data.pages, chosen)).id,
        null => _look.stored!.pictureId,
      };
      if (!mounted) return;
      Navigator.pop(context, (cover: Cover(pictureId: id, x: _x, y: _y)));
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _problem = pictureProblem(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bytes = _look.bytes;
    return AlertDialog(
      title: const Text('Cover picture'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          if (_problem case final problem?)
            Text(problem, style: TextStyle(color: theme.colorScheme.error)),
          if (bytes != null) ...[
            const Text('Drag the picture to choose the part that shows.'),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final shape in widget.shapes)
                  _Positioner(
                    bytes: bytes,
                    aspectRatio: _look.aspectRatio,
                    shape: shape,
                    x: _x,
                    y: _y,
                    onMoved: (x, y) => setState(() {
                      _x = x;
                      _y = y;
                    }),
                  ),
              ],
            ),
          ],
          Wrap(
            spacing: 8,
            children: [
              if (widget.data.pictureFiles != null)
                TextButton.icon(
                  onPressed: _isBusy ? null : () => unawaited(_chooseAnother()),
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Choose another'),
                ),
              if (widget.canRemove)
                TextButton.icon(
                  onPressed: _isBusy
                      ? null
                      : () => Navigator.pop(context, (cover: null)),
                  icon: const Icon(Icons.hide_image_outlined),
                  label: const Text('Remove cover'),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isBusy || bytes == null ? null : () => unawaited(_save()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// The picture as it will show in one place. Dragging moves it underneath.
class _Positioner extends StatelessWidget {
  const _Positioner({
    required this.bytes,
    required this.aspectRatio,
    required this.shape,
    required this.x,
    required this.y,
    required this.onMoved,
  });

  final Uint8List bytes;
  final double aspectRatio;
  final CoverShape shape;
  final double x;
  final double y;
  final void Function(double x, double y) onMoved;

  /// Enough for a sharp preview, whatever the size of the photo.
  static const _previewPixels = 1024;

  @override
  Widget build(BuildContext context) {
    final size = shape.size;
    // The picture fills the shape, so it sticks out on one side pair only.
    final extraWidth = size.height * aspectRatio - size.width;
    final extraHeight = size.width / aspectRatio - size.height;
    double moved(double from, double by, double extra) =>
        (from - by * 2 / extra).clamp(-1, 1).toDouble();
    return MouseRegion(
      cursor: SystemMouseCursors.move,
      child: GestureDetector(
        // Only the way it can move, so the window can still scroll the other
        // way on a small screen.
        onHorizontalDragUpdate: extraWidth > 0.5
            ? (drag) => onMoved(moved(x, drag.delta.dx, extraWidth), y)
            : null,
        onVerticalDragUpdate: extraHeight > 0.5
            ? (drag) => onMoved(x, moved(y, drag.delta.dy, extraHeight))
            : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image(
                  image: ResizeImage(
                    MemoryImage(bytes),
                    width: _previewPixels,
                    height: _previewPixels,
                    policy: ResizeImagePolicy.fit,
                  ),
                  fit: BoxFit.cover,
                  alignment: Alignment(x, y),
                  gaplessPlayback: true,
                  semanticLabel: 'Position of the cover picture',
                ),
                ?shape.over,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
