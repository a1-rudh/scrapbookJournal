/// Why a backup could not be made or restored. The user's notes are the same
/// as before when this is thrown.
enum BackupProblem {
  /// The password is wrong, or the file is not a backup. Encrypted files look
  /// like noise, so there is no way to tell which.
  cannotOpen,

  /// The password is right, but part of the file is damaged.
  damaged,

  /// A newer version of the app made the backup.
  tooNew,

  /// Something else went wrong, for example because the disk is full.
  failed,
}

/// Never holds user content, passwords or file paths (PN-SEC-020).
final class BackupException implements Exception {
  const BackupException(this.problem);

  final BackupProblem problem;

  @override
  String toString() => 'BackupException: ${problem.name}';
}
