import 'dart:io';

import 'package:flutter/services.dart';

import 'backup_files.dart';

/// Android's own screens for choosing a file, which also offer Google Drive.
/// The other half is in `BackupFiles.kt`.
final class AndroidBackupFiles implements BackupFiles {
  const AndroidBackupFiles();

  static const _channel = MethodChannel('mindscribe/backup_files');

  @override
  Future<bool?> save(File file, String name) =>
      _channel.invokeMethod<bool>('save', {'path': file.path, 'name': name});

  @override
  Future<bool> choose(File target) async =>
      await _channel.invokeMethod<bool>('choose', {'path': target.path}) ??
      false;
}
