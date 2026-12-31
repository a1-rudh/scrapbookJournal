import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../pictures/picture_image.dart';

/// A picture, framed like a print, decoded only at the size it is shown. A
/// spot that waits for a picture asks for one.
class PagePhoto extends StatelessWidget {
  const PagePhoto({
    required this.pages,
    required this.piece,
    required this.pixelsWide,
    super.key,
  });

  final PageRepository pages;
  final PicturePiece piece;

  /// How wide it is on the screen, in logical pixels.
  final double pixelsWide;

  /// Decoding again at every step of a resize would be slow, so sizes are
  /// rounded up to steps of this many pixels.
  static const _step = 256;

  @override
  Widget build(BuildContext context) {
    final pictureId = piece.pictureId;
    if (pictureId == null) return const _Spot();
    final device = MediaQuery.devicePixelRatioOf(context);
    final wanted = (pixelsWide * device / _step).ceil() * _step;
    final colors = Theme.of(context).colorScheme;
    return Container(
      // A white edge, like a printed photo.
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Image(
        image: ResizeImage(
          PictureImage(pages, pictureId),
          width: max(_step, wanted),
          policy: ResizeImagePolicy.fit,
        ),
        fit: BoxFit.fill,
        gaplessPlayback: true,
        semanticLabel: 'Picture',
        errorBuilder: (context, _, _) => ColoredBox(
          color: colors.surfaceContainerHighest,
          child: Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: colors.onSurfaceVariant,
              semanticLabel: 'Picture missing',
            ),
          ),
        ),
      ),
    );
  }
}

/// A place on a template that waits for a picture.
class _Spot extends StatelessWidget {
  const _Spot();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      child: Container(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest.withValues(alpha: 0.6),
          border: Border.all(color: colors.outlineVariant, width: 2),
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.center,
        // Shrinks rather than overflows when the spot is made small.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              spacing: 8,
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 32,
                  color: colors.onSurfaceVariant,
                ),
                Text(
                  'Add a picture',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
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
