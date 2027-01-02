import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:notebook/src/backup/backup_files.dart';
import 'package:notebook/src/backup/backup_service.dart';
import 'package:notebook/src/backup/windows_backup_files.dart';
import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';

/// Leaves the key as it is. Only for tests.
final class _NoLock implements DeviceLock {
  @override
  Future<Uint8List> lock(Uint8List secret) async => secret;

  @override
  Future<Uint8List> unlock(Uint8List locked) async => locked;
}

/// A user who keeps one backup, or cancels.
final class _FakeFiles implements BackupFiles {
  _FakeFiles(this.kept);

  final File kept;
  bool? answer = true;
  String? name;

  @override
  Future<bool?> save(File file, String name) async {
    this.name = name;
    if (answer != null) await file.copy(kept.path);
    return answer;
  }

  @override
  Future<bool> choose(File target) async {
    if (answer == null) return false;
    await kept.copy(target.path);
    return true;
  }
}

void main() {
  const password = 'four words are better';
  late Directory folder;
  late Vault vault;
  late _FakeFiles files;
  late BackupService service;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('backup_service_test');
    vault = await Vault.open(folder, _NoLock());
    files = _FakeFiles(File('${folder.path}/kept'));
    service = BackupService(vault.backups, files, folder);
    await SqlJournalRepository(vault.database)
        .save(JournalEntry.create(text: 'one'));
  });
  tearDown(() {
    vault.close();
    folder.deleteSync(recursive: true);
  });

  void expectNoCopiesLeft() =>
      expect(Directory('${folder.path}/backup-work').listSync(), isEmpty);

  test('PN-EXP-006 a backup goes where the user wants it', () async {
    expect(await service.backUp(password), isTrue);
    expect(
      files.name,
      matches(r'^MindScribe \d{4}-\d\d-\d\d \d\d\.\d\d\.mindscribe$'),
    );
    expect(await service.lastBackup(), isNotNull);
    expectNoCopiesLeft();

    expect(await service.choose(), isTrue);
    expect(await service.check(password), (
      entries: 1,
      notebooks: 0,
      documents: 0,
    ));
    expect((await service.restore(password)).addedEntries, 0);
    await service.done();
    expectNoCopiesLeft();
  });

  test('it only counts as a backup once it is kept and checked', () async {
    for (final answer in [null, false]) {
      files.answer = answer;
      expect(await service.backUp(password), answer);
      expect(await service.lastBackup(), isNull);
      expectNoCopiesLeft();
    }
  });

  test(
    'saving replaces an older file only when the new one is complete',
    () async {
      final file = File('${folder.path}/new')..writeAsStringSync('new');
      final target = File('${folder.path}/target')..writeAsStringSync('old');
      await WindowsBackupFiles.copyTo(file, target.path);
      expect(target.readAsStringSync(), 'new');
      expect(File('${target.path}.part').existsSync(), isFalse);

      file.deleteSync();
      await expectLater(
        WindowsBackupFiles.copyTo(file, target.path),
        throwsA(isA<FileSystemException>()),
      );
      expect(target.readAsStringSync(), 'new');
    },
  );
}
