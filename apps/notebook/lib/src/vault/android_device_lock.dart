import 'dart:io';

import 'package:flutter/services.dart';
import 'package:notebook_storage/notebook_storage.dart';

/// Locks secrets with a key that never leaves Android's Keystore. The other
/// half is in `MainActivity.kt` and `DeviceLock.kt`.
final class AndroidDeviceLock implements DeviceLock {
  const AndroidDeviceLock();

  static const _channel = MethodChannel('mindscribe/device_lock');

  /// The folder that only this app can read.
  static Future<Directory> appFolder() async =>
      Directory((await _channel.invokeMethod<String>('folder'))!);

  @override
  Future<Uint8List> lock(Uint8List secret) => _call('lock', secret);

  @override
  Future<Uint8List> unlock(Uint8List locked) => _call('unlock', locked);

  Future<Uint8List> _call(String method, Uint8List bytes) async =>
      (await _channel.invokeMethod<Uint8List>(method, bytes))!;
}
