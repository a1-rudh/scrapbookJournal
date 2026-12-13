/// Why the saved notes could not be opened. Nothing is changed or deleted
/// when this is thrown, so the notes can still be rescued.
enum VaultProblem {
  /// There are notes, but the key file that opens them is gone.
  keyMissing,

  /// The device refused to open the key, for example because the files were
  /// copied from another device.
  keyLocked,

  /// The database doesn't open with the key, or it is damaged.
  unreadable,

  /// A newer version of the app saved these notes.
  tooNew,

  /// This build of the app can't encrypt, so it must not save anything.
  noEncryption,
}

/// Never holds user content, keys or file paths (PN-SEC-020).
final class VaultException implements Exception {
  const VaultException(this.problem);

  final VaultProblem problem;

  @override
  String toString() => 'VaultException: ${problem.name}';
}
