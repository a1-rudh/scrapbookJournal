import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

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
  ///
  /// It runs on another thread, because it waits until the window closes.
  static Future<String?> _ask(String? name) => Isolate.run(() => _show(name));

  static String? _show(String? name) => using((arena) {
    final isSaving = name != null;
    final ole = DynamicLibrary.open('ole32.dll');
    final dialogs = DynamicLibrary.open('comdlg32.dll');
    final start = ole.lookupFunction<_StartC, _StartDart>('CoInitializeEx');
    final stop = ole.lookupFunction<_StopC, _StopDart>('CoUninitialize');
    final show = dialogs.lookupFunction<_ShowC, _ShowDart>(
      isSaving ? 'GetSaveFileNameW' : 'GetOpenFileNameW',
    );
    final lastError = dialogs.lookupFunction<_ErrorC, _ErrorDart>(
      'CommDlgExtendedError',
    );
    final findWindow = DynamicLibrary.open('user32.dll')
        .lookupFunction<_FindC, _FindDart>('FindWindowW');

    Pointer<Utf16> text(String value) => value.toNativeUtf16(allocator: arena);

    // Windows writes the chosen path here. It starts with the suggested name.
    final path = arena<Uint16>(_maxPath);
    path.asTypedList(_maxPath).setAll(0, [...?name?.codeUnits, 0]);

    final options = arena<_OpenFileName>();
    options.ref
      ..size = sizeOf<_OpenFileName>()
      // The app's own window, so that the new one stays in front of it.
      ..owner = findWindow(
        text('FLUTTER_RUNNER_WIN32_WINDOW'),
        text('MindScribe'),
      )
      ..filter = text(
        'MindScribe backup (*.mindscribe)\u0000*.mindscribe\u0000'
        'All files\u0000*.*\u0000',
      )
      ..filterIndex = 1
      ..file = path.cast()
      ..maxFile = _maxPath
      ..title = text(isSaving ? 'Save your backup' : 'Choose a backup')
      ..defaultExtension = text('mindscribe')
      ..flags =
          _explorer |
          _pathMustExist |
          _noChangeDir |
          _hideReadOnly |
          (isSaving ? _askBeforeReplacing : _fileMustExist);

    final started = start(nullptr, _apartmentThreaded) >= 0;
    try {
      if (show(options) != 0) return path.cast<Utf16>().toDartString();
      if (lastError() != 0) {
        throw const FileSystemException("Windows couldn't show the window.");
      }
      return null;
    } finally {
      if (started) stop();
    }
  });

  static const _maxPath = 32768;
  static const _apartmentThreaded = 2;

  // OFN_ flags.
  static const _askBeforeReplacing = 0x2;
  static const _hideReadOnly = 0x4;
  static const _noChangeDir = 0x8;
  static const _pathMustExist = 0x800;
  static const _fileMustExist = 0x1000;
  static const _explorer = 0x80000;
}

/// OPENFILENAMEW. The order and sizes must match Windows exactly.
final class _OpenFileName extends Struct {
  @Uint32()
  external int size;
  external Pointer<Void> owner;
  external Pointer<Void> instance;
  external Pointer<Utf16> filter;
  external Pointer<Utf16> customFilter;
  @Uint32()
  external int maxCustomFilter;
  @Uint32()
  external int filterIndex;
  external Pointer<Utf16> file;
  @Uint32()
  external int maxFile;
  external Pointer<Utf16> fileTitle;
  @Uint32()
  external int maxFileTitle;
  external Pointer<Utf16> initialFolder;
  external Pointer<Utf16> title;
  @Uint32()
  external int flags;
  @Uint16()
  external int fileOffset;
  @Uint16()
  external int fileExtension;
  external Pointer<Utf16> defaultExtension;
  @IntPtr()
  external int customData;
  external Pointer<Void> hook;
  external Pointer<Utf16> templateName;
  external Pointer<Void> reserved;
  @Uint32()
  external int reservedNumber;
  @Uint32()
  external int moreFlags;
}

typedef _ShowC = Int32 Function(Pointer<_OpenFileName>);
typedef _ShowDart = int Function(Pointer<_OpenFileName>);
typedef _ErrorC = Uint32 Function();
typedef _ErrorDart = int Function();
typedef _FindC = Pointer<Void> Function(Pointer<Utf16>, Pointer<Utf16>);
typedef _FindDart = Pointer<Void> Function(Pointer<Utf16>, Pointer<Utf16>);
typedef _StartC = Int32 Function(Pointer<Void>, Uint32);
typedef _StartDart = int Function(Pointer<Void>, int);
typedef _StopC = Void Function();
typedef _StopDart = void Function();
