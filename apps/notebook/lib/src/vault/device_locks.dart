import 'dart:io';

import 'package:notebook_storage/notebook_storage.dart';

import 'android_device_lock.dart';
import 'windows_device_lock.dart';

/// The lock built into this device, or null if the app doesn't support one
/// here yet. Without a lock, nothing may be saved (PN-SEC-001).
DeviceLock? deviceLock() {
  if (Platform.isWindows) return const WindowsDeviceLock();
  if (Platform.isAndroid) return const AndroidDeviceLock();
  return null;
}

/// The app's own folder on this device. Only for devices with a
/// [deviceLock].
///
/// Never change these places: the app would no longer find the user's notes.
Future<Directory> appFolder() async {
  if (Platform.isAndroid) return AndroidDeviceLock.appFolder();
  // The local folder rather than the roaming one, because the key only works
  // on this PC.
  final local = Platform.environment['LOCALAPPDATA'];
  if (!Platform.isWindows || local == null) {
    throw UnsupportedError('No folder for saving on this device.');
  }
  return Directory('$local\\MindScribe');
}
