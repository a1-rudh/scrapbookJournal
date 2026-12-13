import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:notebook_storage/notebook_storage.dart';

/// Locks secrets with the Windows Data Protection API. Only the same Windows
/// account on the same PC can open them.
final class WindowsDeviceLock implements DeviceLock {
  const WindowsDeviceLock();

  @override
  Future<Uint8List> lock(Uint8List secret) async => _run('Protect', secret);

  @override
  Future<Uint8List> unlock(Uint8List locked) async => _run('Unprotect', locked);

  static Uint8List _run(String action, Uint8List bytes) => using((arena) {
    final convert = DynamicLibrary.open('crypt32.dll')
        .lookupFunction<_ConvertC, _ConvertDart>('Crypt${action}Data');
    final free = DynamicLibrary.open('kernel32.dll')
        .lookupFunction<_LocalFreeC, _LocalFreeDart>('LocalFree');

    final input = arena<_Blob>();
    input.ref
      ..size = bytes.length
      ..data = arena<Uint8>(bytes.length);
    input.ref.data.asTypedList(bytes.length).setAll(0, bytes);
    final output = arena<_Blob>();

    final worked = convert(
      input,
      nullptr,
      nullptr,
      nullptr,
      nullptr,
      _neverAsk,
      output,
    );
    if (worked == 0) throw const DeviceLockException();
    try {
      return Uint8List.fromList(output.ref.data.asTypedList(output.ref.size));
    } finally {
      free(output.ref.data.cast());
    }
  });

  /// CRYPTPROTECT_UI_FORBIDDEN: fail rather than show a window.
  static const _neverAsk = 1;
}

/// Windows refused to lock or unlock a secret.
final class DeviceLockException implements Exception {
  const DeviceLockException();
}

/// DATA_BLOB: some bytes and how many there are.
final class _Blob extends Struct {
  @Uint32()
  external int size;

  external Pointer<Uint8> data;
}

// CryptProtectData and CryptUnprotectData take the same kinds of values.
typedef _ConvertC = Int32 Function(
  Pointer<_Blob>,
  Pointer<Void>,
  Pointer<_Blob>,
  Pointer<Void>,
  Pointer<Void>,
  Uint32,
  Pointer<_Blob>,
);
typedef _ConvertDart = int Function(
  Pointer<_Blob>,
  Pointer<Void>,
  Pointer<_Blob>,
  Pointer<Void>,
  Pointer<Void>,
  int,
  Pointer<_Blob>,
);
typedef _LocalFreeC = Pointer<Void> Function(Pointer<Void>);
typedef _LocalFreeDart = Pointer<Void> Function(Pointer<Void>);
