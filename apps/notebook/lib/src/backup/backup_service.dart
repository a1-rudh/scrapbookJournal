import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:notebook_storage/notebook_storage.dart';

import 'backup_files.dart';

/// Backs up the notes to a file the user chooses, and restores them from one.
///
/// The app works on its own copy of each file, in a folder that is emptied
/// afterwards. Those copies are encrypted too. Listeners hear when the last
/// backup or the reminder changes.
class BackupService extends ChangeNotifier {
  BackupService(this._backups, this._files, Directory folder)
    : _work = Directory('${folder.path}/backup-work');

  final Backups _backups;
  final BackupFiles _files;
  final Directory _work;

  File get _outgoing => File('${_work.path}/outgoing');
  File get _incoming => File('${_work.path}/incoming');

  Future<DateTime?> lastBackup() => _backups.lastBackup();

  Future<bool> isDue() => _backups.isDue();

  Future<void> remindTomorrow() async {
    await _backups.remindTomorrow();
    notifyListeners();
  }

  Future<bool> canUndoRestore() => _backups.canUndoRestore();

  Future<void> undoRestore() => _backups.undoRestore();

  /// Makes a backup, then asks where to put it. Null means the user cancelled.
  /// False means the file is there, but could not be read back.
  Future<bool?> backUp(String password) async {
    await _emptyWork();
    try {
      final change = await _backups.make(_outgoing, password);
      final isChecked = await _files.save(_outgoing, _name(DateTime.now()));
      if (isChecked ?? false) {
        await _backups.noteBackup(change);
        notifyListeners();
      }
      return isChecked;
    } finally {
      await _emptyWork();
    }
  }

  /// Asks for the backup to restore. False means the user cancelled. Call
  /// [done] after the last use of it.
  Future<bool> choose() async {
    await _emptyWork();
    return _files.choose(_incoming);
  }

  /// Opens the chosen backup and checks all of it.
  Future<BackupContents> check(String password) =>
      _backups.check(_incoming, password);

  /// Adds the chosen backup to the notes.
  Future<MergeResult> restore(String password) =>
      _backups.restore(_incoming, password);

  Future<void> done() => _emptyWork();

  Future<void> _emptyWork() async {
    if (await _work.exists()) await _work.delete(recursive: true);
    await _work.create();
  }

  /// Such as "MindScribe 2026-12-13 23.45.mindscribe". Windows doesn't allow a
  /// colon.
  static String _name(DateTime now) {
    final time = now.toIso8601String().substring(0, 16);
    return 'MindScribe ${time.replaceFirst('T', ' ').replaceFirst(':', '.')}'
        '.mindscribe';
  }
}
