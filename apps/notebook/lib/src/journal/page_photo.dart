import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../pictures/picture_image.dart';

/// A picture, framed like a print, decoded only at the size it is shown.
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
          PictureImage(pages, piece.pictureId),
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
