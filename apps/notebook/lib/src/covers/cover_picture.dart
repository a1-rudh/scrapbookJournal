import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../pictures/picture_image.dart';

/// A cover picture, filling the space it is given (PN-UI-018). What doesn't
/// fit is cut off, as the owner positioned it.
///
/// Shows nothing if the picture is missing, so what is behind it is seen.
class CoverPicture extends StatelessWidget {
  const CoverPicture({required this.pages, required this.cover, super.key});

  final PageRepository pages;
  final Cover cover;

  /// Sizes are rounded up to steps of this many pixels, so that resizing the
  /// window doesn't decode the picture again and again.
  static const _step = 128;

  @override
  Widget build(BuildContext context) {
    final device = MediaQuery.devicePixelRatioOf(context);
    int pixels(double size) => (size * device / _step).ceil() * _step;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Image(
          image: PictureImage(
            pages,
            cover.pictureId,
            fill: (width: pixels(size.width), height: pixels(size.height)),
          ),
          width: size.width,
          height: size.height,
          fit: BoxFit.cover,
          alignment: Alignment(cover.x, cover.y),
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          semanticLabel: 'Cover picture',
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        );
      },
    );
  }
}
