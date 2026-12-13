import 'package:notebook_core/notebook_core.dart';

/// The emoji and the word the app shows for each mood.
extension MoodLook on Mood {
  String get emoji => switch (this) {
    Mood.great => '😄',
    Mood.good => '🙂',
    Mood.okay => '😐',
    Mood.low => '😔',
    Mood.rough => '😣',
  };

  String get label => switch (this) {
    Mood.great => 'Great',
    Mood.good => 'Good',
    Mood.okay => 'Okay',
    Mood.low => 'Low',
    Mood.rough => 'Rough',
  };
}
