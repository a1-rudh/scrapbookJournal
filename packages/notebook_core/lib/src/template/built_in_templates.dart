import '../journal/journal_entry.dart';
import '../page/text_box.dart';
import 'page_template.dart';

/// The templates that come with the app (owner's choices of 2026-12-31).
const builtInTemplates = [
  PageTemplate(
    id: 'gratitude',
    name: 'Gratitude',
    about: 'Three good things about today, and someone to thank',
    moodSpot: MoodSpot.page,
    writing: WritingPart(
      'Three good things',
      'What am I grateful for today? Small things count.',
    ),
    rows: [
      [
        WritingPart(
          'Someone who helped me',
          'Who was it, and what did they do?',
          look: BoxLook.sticky,
        ),
        PicturePart(),
      ],
      [
        WritingPart(
          'Why it mattered',
          'What would today have been like without it?',
          look: BoxLook.plain,
          colour: BoxColour.green,
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'weekly_look_back',
    name: 'Weekly look-back',
    about: 'The best of the week, what to learn from it, and what comes next',
    moodSpot: MoodSpot.page,
    writing: WritingPart(
      'Best moment',
      'What do I want to remember from this week?',
    ),
    rows: [
      [
        WritingPart(
          'What I learned',
          'About something, someone or myself',
          look: BoxLook.sticky,
          colour: BoxColour.blue,
        ),
        WritingPart(
          'What to let go of',
          'What can I stop carrying around?',
          look: BoxLook.sticky,
          colour: BoxColour.pink,
        ),
      ],
      [
        WritingPart(
          'What could have gone better',
          'What would I do differently?',
          look: BoxLook.plain,
          colour: BoxColour.orange,
        ),
      ],
      [WritingPart('Next week', 'One to three things that matter most')],
    ],
  ),
  PageTemplate(
    id: 'how_am_i',
    name: 'How am I doing?',
    about: 'A check-in with yourself, on any kind of day',
    moodSpot: MoodSpot.page,
    writing: WritingPart(
      "What's on my mind",
      'Write it as it comes. Nobody else reads this.',
    ),
    rows: [
      [
        WritingPart(
          'What went well',
          'Even one small thing',
          look: BoxLook.sticky,
          colour: BoxColour.green,
        ),
        WritingPart(
          'What was hard',
          'What made it hard?',
          look: BoxLook.sticky,
          colour: BoxColour.orange,
        ),
      ],
      [
        WritingPart(
          'One small thing for tomorrow',
          'Something kind and easy to do',
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'dear_diary',
    name: 'Dear diary',
    about: 'A classic diary page, with room for a picture',
    moodSpot: MoodSpot.page,
    writing: WritingPart('Dear diary,', 'Today...'),
    rows: [
      [
        PicturePart(),
        WritingPart(
          'A line to remember',
          'Something someone said, or a thought to keep',
          look: BoxLook.sticky,
          colour: BoxColour.purple,
        ),
      ],
    ],
  ),
];
