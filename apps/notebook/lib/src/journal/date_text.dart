import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

/// A date as people say it: "Today", "Yesterday" or the full date.
String dateText(BuildContext context, JournalDate date) {
  final now = DateTime.now();
  if (date == JournalDate.fromDateTime(now)) return 'Today';
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  if (date == JournalDate.fromDateTime(yesterday)) return 'Yesterday';
  return MaterialLocalizations.of(context)
      .formatFullDate(DateTime(date.year, date.month, date.day));
}
