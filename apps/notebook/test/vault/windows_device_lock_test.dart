@TestOn('windows')
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:notebook/src/vault/windows_device_lock.dart';

void main() {
  const lock = WindowsDeviceLock();
  final secret = Uint8List.fromList(List.generate(32, (i) => i));

  test('PN-SEC-001 Windows locks a secret and opens it again', () async {
    final locked = await lock.lock(secret);
    expect(locked, isNot(containsAllInOrder(secret)));
    expect(await lock.unlock(locked), secret);
  });

  test('PN-SEC-025 a changed secret is refused', () async {
    final locked = await lock.lock(secret);
    locked[locked.length - 1] ^= 1;
    await expectLater(lock.unlock(locked), throwsA(isA<DeviceLockException>()));
  });
}
