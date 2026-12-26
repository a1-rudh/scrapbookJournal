import 'dart:io';

import 'package:notebook_core/notebook_core.dart';

import '../platform/windows_file_window.dart';
import 'picture_files.dart';

/// The Windows "Open" window, showing pictures.
final class WindowsPictureFiles implements PictureFiles {
  const WindowsPictureFiles();

  static const _kinds = '*.jpg;*.jpeg;*.png;*.gif;*.webp;*.bmp';

  @override
  Future<ChosenPicture?> choose() async {
    final path = await askForFile(
      title: 'Choose a picture',
      filter: 'Pictures\u0000$_kinds\u0000All files\u0000*.*\u0000',
    );
    if (path == null) return null;
    final file = File(path);
    if (await file.length() > PageRepository.maxPictureBytes) {
      throw const PictureTooBig();
    }
    return (bytes: await file.readAsBytes(), mediaType: null);
  }
}
