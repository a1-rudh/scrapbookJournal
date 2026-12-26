import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

/// Shows the Windows "Save as" window if there is a [saveName], and "Open" if
/// not. Returns the chosen path, or null if the user cancelled.
///
/// [filter] lists the kinds of file to offer, Windows style: a name and a
/// pattern, each ending in a zero character. It runs on another thread,
/// because it waits until the window closes.
Future<String?> askForFile({
  required String title,
  required String filter,
  String? saveName,
  String? defaultExtension,
}) => Isolate.run(
  () => _show(
    title: title,
    filter: filter,
    saveName: saveName,
    defaultExtension: defaultExtension,
  ),
);

String? _show({
  required String title,
  required String filter,
  required String? saveName,
  required String? defaultExtension,
}) => using((arena) {
  final isSaving = saveName != null;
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
  path.asTypedList(_maxPath).setAll(0, [...?saveName?.codeUnits, 0]);

  final options = arena<_OpenFileName>();
  options.ref
    ..size = sizeOf<_OpenFileName>()
    // The app's own window, so that the new one stays in front of it.
    ..owner = findWindow(
      text('FLUTTER_RUNNER_WIN32_WINDOW'),
      text('MindScribe'),
    )
    ..filter = text(filter)
    ..filterIndex = 1
    ..file = path.cast()
    ..maxFile = _maxPath
    ..title = text(title)
    ..defaultExtension = defaultExtension == null
        ? nullptr
        : text(defaultExtension)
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

const _maxPath = 32768;
const _apartmentThreaded = 2;

// OFN_ flags.
const _askBeforeReplacing = 0x2;
const _hideReadOnly = 0x4;
const _noChangeDir = 0x8;
const _pathMustExist = 0x800;
const _fileMustExist = 0x1000;
const _explorer = 0x80000;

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
