import 'dart:typed_data';

import 'package:notebook_storage/notebook_storage.dart';

/// Stands in for Windows or Android in tests. It marks the secret instead of
/// encrypting it, and refuses what another device locked.
final class FakeDeviceLock implements DeviceLock {
  FakeDeviceLock([this.device = 1]);

  final int device;

  @override
  Future<Uint8List> lock(Uint8List secret) async =>
      Uint8List.fromList([device, ...secret.map((byte) => byte ^ 0xff)]);

  @override
  Future<Uint8List> unlock(Uint8List locked) async {
    if (locked.isEmpty || locked.first != device) {
      throw const FormatException('Locked by another device.');
    }
    return Uint8List.fromList([for (final byte in locked.skip(1)) byte ^ 0xff]);
  }
}
