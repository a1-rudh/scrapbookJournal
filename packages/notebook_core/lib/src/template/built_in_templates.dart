import '../journal/journal_entry.dart';
import '../page/text_box.dart';
import 'page_template.dart';

/// The templates that come with the app (owner's choices of 2026-12-31).
///
/// Only those about wellbeing ask for a mood.
const builtInTemplates = [
  PageTemplate(
    id: 'gratitude',
    name: 'Gratitude',
    about: 'Three good things about today, and someone to thank',
    group: TemplateGroup.wellbeing,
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
    group: TemplateGroup.wellbeing,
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
    group: TemplateGroup.wellbeing,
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
    group: TemplateGroup.wellbeing,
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
  PageTemplate(
    id: 'daily_progress',
    name: 'Daily progress',
    about: 'What got done today, and where to start tomorrow',
    group: TemplateGroup.progress,
    writing: WritingPart('What I got done', 'Big or small, it all counts'),
    rows: [
      [
        WritingPart(
          'What helped',
          'Something to do again',
          look: BoxLook.sticky,
          colour: BoxColour.green,
        ),
        WritingPart(
          'What got in the way',
          'Can I do anything about it?',
          look: BoxLook.sticky,
          colour: BoxColour.orange,
        ),
      ],
      [WritingPart('First thing tomorrow', 'The one thing to start with')],
    ],
  ),
  PageTemplate(
    id: 'weekly_progress',
    name: 'Weekly progress',
    about: 'What moved forward this week, and a plan for the next',
    group: TemplateGroup.progress,
    writing: WritingPart(
      'What moved forward',
      'What is further along than it was a week ago?',
    ),
    rows: [
      [
        WritingPart(
          'What I am proud of',
          'Also if nobody else noticed',
          look: BoxLook.sticky,
          colour: BoxColour.green,
        ),
        WritingPart(
          'What is stuck',
          'What would get it moving again?',
          look: BoxLook.sticky,
          colour: BoxColour.orange,
        ),
      ],
      [
        WritingPart(
          'Numbers',
          'Hours, pages, kilometres: whatever I keep count of',
          look: BoxLook.plain,
          colour: BoxColour.blue,
        ),
      ],
      [
        WritingPart(
          'Plan for next week',
          'Three things at most, the most important one first',
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'goal',
    name: 'Goal',
    about: 'Something to reach, why it matters, and the first steps',
    group: TemplateGroup.progress,
    writing: WritingPart(
      'What I want',
      'Say it so clearly that I will know when I have it',
    ),
    rows: [
      [
        WritingPart(
          'Why it matters to me',
          'What will be different once I get there?',
          look: BoxLook.plain,
          colour: BoxColour.green,
          share: 2,
        ),
        WritingPart('By when', 'A date that is possible', look: BoxLook.sticky),
      ],
      [WritingPart('First steps', 'Small enough to start this week')],
      [
        WritingPart(
          'What might get in the way',
          'And what will I do then?',
          look: BoxLook.sticky,
          colour: BoxColour.orange,
        ),
        WritingPart(
          'Who or what can help',
          'People, books, tools, a place to work',
          look: BoxLook.sticky,
          colour: BoxColour.blue,
        ),
      ],
      [
        WritingPart(
          'How it is going',
          'Come back here and add a line, with the date',
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'study_notes',
    name: 'Study notes',
    about: 'For lectures, textbooks, reference books and videos',
    group: TemplateGroup.learning,
    writing: WritingPart(
      'Where this is from',
      'The lecture, the book and chapter, or the video, and what I want to find out',
    ),
    rows: [
      [
        WritingPart(
          'Notes',
          'Short lines in my own words, with the page or the time in the video',
          share: 2,
        ),
        WritingPart(
          'Questions',
          'What could someone ask me about this? Later, cover the notes and answer.',
          look: BoxLook.sticky,
          colour: BoxColour.blue,
        ),
      ],
      [DrawingPart()],
      [
        WritingPart(
          'In my own words',
          'Without looking: how would I explain this to a friend?',
          look: BoxLook.plain,
          colour: BoxColour.green,
        ),
      ],
      [
        WritingPart(
          'Worth memorising',
          'A formula, a date, a definition',
          look: BoxLook.sticky,
        ),
        WritingPart(
          'Still unclear',
          'What do I need to ask or look up?',
          look: BoxLook.sticky,
          colour: BoxColour.orange,
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'book_notes',
    name: 'Book notes',
    about: 'What to keep from a non-fiction book',
    group: TemplateGroup.learning,
    writing: WritingPart(
      'What the book says',
      'The title, the writer, and the main idea in a sentence or two',
    ),
    rows: [
      [
        WritingPart(
          'Ideas to keep',
          'With the page, so that I can find them again',
          share: 2,
        ),
        PicturePart(),
      ],
      [
        WritingPart(
          'In the words of the writer',
          'A sentence worth copying, with the page',
          look: BoxLook.sticky,
        ),
        WritingPart(
          'Where I disagree',
          'What is missing, or does not convince me?',
          look: BoxLook.sticky,
          colour: BoxColour.pink,
        ),
      ],
      [
        WritingPart(
          'What I will do with it',
          'One thing to try because of this book',
          look: BoxLook.plain,
          colour: BoxColour.green,
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'inventors_notebook',
    name: "Inventor's notebook",
    about: 'An idea for something new, with room to sketch it',
    group: TemplateGroup.ideas,
    writing: WritingPart('The idea', 'What is it, and what does it do?'),
    rows: [
      [
        WritingPart(
          'The problem it solves',
          'Who has it, and what do they do about it now?',
          look: BoxLook.sticky,
          colour: BoxColour.orange,
        ),
        WritingPart(
          'What is new about it',
          'What exists already, and how is this different?',
          look: BoxLook.sticky,
          colour: BoxColour.blue,
        ),
      ],
      [DrawingPart(height: 320)],
      [
        WritingPart(
          'How it works',
          'Step by step, so that someone else could build it',
        ),
      ],
      [
        WritingPart(
          'Parts and materials',
          'What it is made of, and where to get it',
          look: BoxLook.plain,
          colour: BoxColour.grey,
        ),
        WritingPart(
          'What to try first',
          'The smallest test that would teach me something',
          look: BoxLook.sticky,
          colour: BoxColour.green,
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'experiment',
    name: 'Experiment',
    about: 'A question, a guess, and what really happened',
    group: TemplateGroup.ideas,
    writing: WritingPart('The question', 'What do I want to find out?'),
    rows: [
      [
        WritingPart(
          'My guess',
          'What will happen, and why do I think so?',
          look: BoxLook.sticky,
        ),
        WritingPart(
          'What I need',
          'Everything to have ready before I start',
          look: BoxLook.plain,
          colour: BoxColour.grey,
        ),
      ],
      [
        WritingPart(
          'What I did',
          'Every step, so that I can do it again. Change one thing at a time.',
        ),
      ],
      [
        WritingPart(
          'What happened',
          'What I saw and measured, also if it went wrong',
          share: 2,
        ),
        PicturePart(),
      ],
      [
        WritingPart(
          'What I learned',
          'Was my guess right? What surprised me?',
          look: BoxLook.plain,
          colour: BoxColour.green,
        ),
      ],
      [
        WritingPart(
          'What to change next time',
          'One thing',
          look: BoxLook.sticky,
          colour: BoxColour.blue,
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'story',
    name: 'Story',
    about: 'Your first story, from one sentence to the first scene',
    group: TemplateGroup.writing,
    writing: WritingPart(
      'The story in one sentence',
      'Someone wants something, but something is in the way',
    ),
    rows: [
      [
        WritingPart(
          'Who it is about',
          'A name, what they want most, and what they are afraid of',
          look: BoxLook.sticky,
          colour: BoxColour.blue,
        ),
        WritingPart(
          'Where and when',
          'What can they see, hear and smell there?',
          look: BoxLook.sticky,
          colour: BoxColour.green,
        ),
      ],
      [
        WritingPart(
          'Beginning',
          'An ordinary day, until something changes',
          look: BoxLook.plain,
          colour: BoxColour.yellow,
        ),
      ],
      [
        WritingPart(
          'Middle',
          'They try, and it gets harder. What is the worst moment?',
          look: BoxLook.plain,
          colour: BoxColour.orange,
        ),
      ],
      [
        WritingPart(
          'End',
          'Do they get what they wanted? How have they changed?',
          look: BoxLook.plain,
          colour: BoxColour.purple,
        ),
      ],
      [
        WritingPart(
          'The first scene',
          'Start when something is already happening. It does not have to be good yet.',
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'script',
    name: 'Play or script',
    about: 'A first scene for the stage or a film',
    group: TemplateGroup.writing,
    writing: WritingPart(
      'What happens',
      'Who wants what, and who or what stops them?',
    ),
    rows: [
      [
        WritingPart(
          'Characters',
          'For each: a name, an age, and how they talk',
          look: BoxLook.sticky,
          colour: BoxColour.blue,
        ),
        WritingPart(
          'Where it happens',
          'One place is enough to begin with',
          look: BoxLook.sticky,
          colour: BoxColour.green,
        ),
      ],
      [
        WritingPart(
          'How to write a scene',
          'Notes on how to set it out',
          look: BoxLook.plain,
          colour: BoxColour.grey,
          text: _howToWriteAScene,
        ),
      ],
      [
        WritingPart(
          'The scene',
          'Only what people can see and hear, not what anyone thinks',
        ),
      ],
      [
        WritingPart(
          'What nobody says',
          'What does each of them really mean?',
          look: BoxLook.sticky,
          colour: BoxColour.pink,
        ),
        WritingPart(
          'After reading it aloud',
          'Which lines sounded wrong?',
          look: BoxLook.sticky,
          colour: BoxColour.orange,
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'trip_journal',
    name: 'Trip journal',
    about: 'A day on the way, with pictures',
    group: TemplateGroup.leisure,
    writing: WritingPart(
      'Today',
      'Where did I go, and what was the best part?',
    ),
    rows: [
      [PicturePart(), PicturePart()],
      [
        WritingPart(
          'Food and drink',
          'What did I try, and would I have it again?',
          look: BoxLook.sticky,
          colour: BoxColour.orange,
        ),
        WritingPart(
          'People I met',
          'Names, and what we talked about',
          look: BoxLook.sticky,
          colour: BoxColour.blue,
        ),
      ],
      [
        WritingPart(
          'What surprised me',
          'Something that is different at home',
          look: BoxLook.plain,
          colour: BoxColour.green,
        ),
      ],
      [
        WritingPart(
          'Good to know',
          'Prices, opening times and how to get there, for next time or for a friend',
        ),
      ],
    ],
  ),
  PageTemplate(
    id: 'guitar_tabs',
    name: 'Guitar tabs',
    about: 'A song, part by part, with empty tab lines to fill in',
    group: TemplateGroup.leisure,
    writing: WritingPart(
      'The song',
      'The title, who plays it, the tuning, the capo and the chords',
    ),
    rows: [
      [WritingPart('Intro', 'Tab', look: BoxLook.code, text: _tabLines)],
      [WritingPart('Verse', 'Tab', look: BoxLook.code, text: _tabLines)],
      [WritingPart('Chorus', 'Tab', look: BoxLook.code, text: _tabLines)],
      [
        WritingPart(
          'Signs',
          'What the signs in the tab mean',
          look: BoxLook.plain,
          colour: BoxColour.grey,
          text: _tabSigns,
        ),
        WritingPart(
          'What to practise',
          'The hard bars, and how fast I can play them now',
          look: BoxLook.sticky,
          colour: BoxColour.green,
        ),
      ],
    ],
  ),
];

const _howToWriteAScene =
    'Start with the place and the time: KITCHEN, NIGHT\n'
    'Say what happens, as if you see it now: Maya looks at the phone.\n'
    'Then who speaks, and what they say:\n'
    'MAYA: Do not answer it.';

// One line for each string, the thinnest at the top, and two bars with three
// places for each beat. A longer line would wrap on the owner's phone.
const _tabLines =
    'e|------------|------------|\n'
    'B|------------|------------|\n'
    'G|------------|------------|\n'
    'D|------------|------------|\n'
    'A|------------|------------|\n'
    'E|------------|------------|';

const _tabSigns =
    'h  hammer-on\n'
    'p  pull-off\n'
    '/  slide up\n'
    '\\  slide down\n'
    'b  bend\n'
    'x  muted string';
