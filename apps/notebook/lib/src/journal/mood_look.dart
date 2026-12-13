import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

/// The face and the word the app shows for each mood.
extension MoodLook on Mood {
  IconData get icon => switch (this) {
    Mood.great => Icons.sentiment_very_satisfied,
    Mood.good => Icons.sentiment_satisfied,
    Mood.okay => Icons.sentiment_neutral,
    Mood.low => Icons.sentiment_dissatisfied,
    Mood.rough => Icons.sentiment_very_dissatisfied,
  };

  String get label => switch (this) {
    Mood.great => 'Great',
    Mood.good => 'Good',
    Mood.okay => 'Okay',
    Mood.low => 'Low',
    Mood.rough => 'Rough',
  };
}
