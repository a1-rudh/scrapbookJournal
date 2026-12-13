import 'package:notebook_core/notebook_core.dart';

/// The name of a quick capture until the user gives it a title, such as
/// "PostIt #1". Null for other entries.
String? postItName(JournalEntry? entry) {
  final number = entry?.postItNumber;
  return number == null ? null : 'PostIt #$number';
}
