import 'dart:io';

import 'android_backup_files.dart';
import 'windows_backup_files.dart';

/// Lets the user choose where a backup goes and which one to restore, with the
/// device's own windows for that.
abstract interface class BackupFiles {
  /// Copies [file] to a place the user chooses, suggesting [name]. Null means
  /// they cancelled.
  ///
  /// The copy is read back afterwards. False means that didn't work, which can
  /// happen while an online drive is still uploading it.
  Future<bool?> save(File file, String name);

  /// Copies the file the user chooses to [target]. False means they cancelled.
  Future<bool> choose(File target);
}

/// The file windows of this device, or null if it isn't supported yet.
BackupFiles? backupFiles() {
  if (Platform.isWindows) return const WindowsBackupFiles();
  if (Platform.isAndroid) return const AndroidBackupFiles();
  return null;
}

/// Whether two files hold the same bytes.
Future<bool> haveSameBytes(File a, File b) async {
  if (await a.length() != await b.length()) return false;
  final first = await a.open();
  final second = await b.open();
  try {
    const size = 1 << 16;
    while (true) {
      final left = await first.read(size);
      final right = await second.read(size);
      if (left.length != right.length) return false;
      if (left.isEmpty) return true;
      for (var i = 0; i < left.length; i++) {
        if (left[i] != right[i]) return false;
      }
    }
  } finally {
    await first.close();
    await second.close();
  }
}
