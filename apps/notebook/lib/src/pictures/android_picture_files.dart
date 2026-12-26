import 'package:flutter/services.dart';

import 'picture_files.dart';

/// Android's photo picker. The app needs no permission for it: it only gets
/// the picture the user picks. The other half is in `PictureFiles.kt`.
final class AndroidPictureFiles implements PictureFiles {
  const AndroidPictureFiles();

  static const _channel = MethodChannel('mindscribe/picture_files');

  @override
  Future<ChosenPicture?> choose() async {
    try {
      final chosen = await _channel.invokeMapMethod<String, Object?>('choose');
      if (chosen == null) return null;
      return (
        bytes: chosen['bytes']! as Uint8List,
        mediaType: chosen['type'] as String?,
      );
    } on PlatformException catch (error) {
      if (error.message == 'TooBig') throw const PictureTooBig();
      rethrow;
    }
  }
}
