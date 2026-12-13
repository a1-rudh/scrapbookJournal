import 'dart:typed_data';

/// Locks a small secret so that only this user on this device can open it.
///
/// Windows and Android each have their own way of doing this, so the app
/// supplies it (PN-PLT-007).
abstract interface class DeviceLock {
  Future<Uint8List> lock(Uint8List secret);

  /// Opens what [lock] returned. Throws if that isn't possible, for example
  /// on another device.
  Future<Uint8List> unlock(Uint8List locked);
}
