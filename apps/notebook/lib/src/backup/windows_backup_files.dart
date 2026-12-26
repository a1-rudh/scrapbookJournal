import 'dart:io';

import '../platform/windows_file_window.dart';
import 'backup_files.dart';

/// The Windows "Save as" and "Open" windows.
final class WindowsBackupFiles implements BackupFiles {
  const WindowsBackupFiles();

  @override
  Future<bool?> save(File file, String name) async {
    final path = await _ask(name);
    if (path == null) return null;
    await copyTo(file, path);
    return true;
  }

  @override
  Future<bool> choose(File target) async {
    final path = await _ask(null);
    if (path == null) return false;
    await File(path).copy(target.path);
    return true;
  }

  /// Copies [file] to [path] and reads it back. An older file at [path] is only
  /// replaced once the new one is complete.
  static Future<void> copyTo(File file, String path) async {
    final draft = File('$path.part');
    try {
      await file.copy(draft.path);
      if (!await haveSameBytes(file, draft)) {
        throw const FileSystemException('The copy is different.');
      }
      await draft.rename(path);
    } on Object {
      if (await draft.exists()) await draft.delete();
      rethrow;
    }
  }

  /// Shows "Save as" if there is a [name], and "Open" if not. Null means the
  /// user cancelled.
  static Future<String?> _ask(String? name) => askForFile(
    title: name != null ? 'Save your backup' : 'Choose a backup',
    filter:
        'MindScribe backup (*.mindscribe)\u0000*.mindscribe\u0000'
        'All files\u0000*.*\u0000',
    saveName: name,
    defaultExtension: 'mindscribe',
  );
}
