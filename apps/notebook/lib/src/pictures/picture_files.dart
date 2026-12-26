import 'dart:io';
import 'dart:typed_data';

import 'android_picture_files.dart';
import 'windows_picture_files.dart';

/// A picture the user chose, not yet looked at or kept.
typedef ChosenPicture = ({Uint8List bytes, String? mediaType});

/// The chosen file is larger than a picture may be.
final class PictureTooBig implements Exception {
  const PictureTooBig();
}

/// Lets the user choose a picture with the device's own window for that: the
/// "Open" window on Windows, and the photo picker on Android.
abstract interface class PictureFiles {
  /// The picture the user chose, or null if they cancelled.
  ///
  /// Throws [PictureTooBig] for a file over `PageRepository.maxPictureBytes`.
  Future<ChosenPicture?> choose();
}

/// The picture windows of this device, or null if it has none yet.
PictureFiles? devicePictureFiles() {
  if (Platform.isWindows) return const WindowsPictureFiles();
  if (Platform.isAndroid) return const AndroidPictureFiles();
  return null;
}
