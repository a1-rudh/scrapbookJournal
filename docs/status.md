# Project status

Where the project stands and what comes next. Every coding session reads this
first (`CLAUDE.md` imports it) and updates it before the session ends, so
the next session, in any tool, can pick up without the previous chat.

The project was set up in a claude.ai chat that can't be moved into VS Code.
Everything that chat decided is recorded here and in `docs/`.

_Last updated: 2027-01-02 (P4 step 1, formatting, built)_

## Current phase

- **P0 (requirements, architecture, threat model, repository): done.** Merged
  in PR #1.
- **P1 (application shell and dashboard): done.** Merged in PRs #3 to #6.
- **P2 (saving): done.** Merged in PRs #7 to #11.
- **Scrapbook pages stage:** step 1 (pictures) is done, merged in PR #12.
  Step 1b (text boxes and rotation) is done, merged in PR #13. Step 2
  (reading view) is done, merged in PRs #14 and #15. Step 3 (drawing boxes)
  is done, merged in PR #16. Step 4 (cover pictures) is done, merged in
  PR #17. The stage is complete.
- **P3 (templates, then documents): done.** Merged in PRs #18 to #21.
- **P4 (editor, tables, diagrams, canvas):** planned on 2027-01-02. Step 1
  (formatting) is built on branch `p4-formatting`. The plan is in
  `docs/roadmap.md`.
- **ADR-0002 (Flutter) is Accepted (provisional).** ADRs 0001, 0003 to
  0006 and 0008 are **Accepted**. ADR-0007 (passwords) is still **Proposed**, apart from how
  the key is kept until P6. ADR-0009 (pictures in the database) is
  **Proposed** until the owner accepts it, and so are ADR-0010 (drawings) and
  ADR-0011 (formatted writing).

## P1 plan

`docs/roadmap.md` has the agreed order of all the phases.

P1 is a Flutter app in `apps/notebook` for Windows, Android and Linux. Data
stays in memory; saving is P2. After each step, run the app on Windows, let
the owner try it, and commit.

- [x] 1. Record the Flutter decision (ADR-0002, workbook, mirror).
- [x] 2. Empty app that opens, added to the pub workspace.
- [x] 3. CI on Flutter: build Windows, an Android APK and Linux on every push,
      and attach the Windows and Android builds as downloads.
- [x] 4. Notebooks and entries in `notebook_core`, with repository interfaces.
- [x] 5. Navigation, theme, the "not saved yet" notice and the in-memory store.
- [x] 6. Dashboard: create, rename, pin, archive and restore notebooks.
- [x] 7. Journal: several entries per day, editor, filter by notebook.
- [x] 8. Quick capture button and Ctrl+N. The Journal tab lists only entries in
      no notebook, unless "All entries" is on.
- [x] 8b. Tools beside the page: date, notebook, mood and tags on the left, word
      count on the right. Narrow windows open them from a button.
- [x] 8c. Review points: quick captures look like yellow notes named "PostIt #1"
      and so on until they get a title; moods are emojis; a free-text "Up to"
      line (PN-UI-016, PN-JRN-015).
- [x] 9. Benchmark on Windows and the phone; update the register's traceability.
- [ ] 10. **On hold.** Proof of concept: highlight text in an entry and link it to a notebook
      or another entry. Requested by the owner on 2026-12-13. See the open item
      below before building it.

Owner's choices for P1:

- Quick capture saves a journal entry dated today, in no notebook.
- The app is called **MindScribe** (capital M and S, no space). It was
  "Personal Notebook" until 2026-12-13. The workbook's file name, the `PN-`
  IDs and the package names keep the old wording.
- The app ID is `dev.scrapbookjournal.notebook`.
- The app follows the device's light or dark setting.
- Agents make the commits. The owner merges the pull requests. Before asking
  for approval, show the test results, open the app on Windows and say what
  changed. The owner's review points go into later commits.

## Next step

**P4 step 1 (formatting)** is built on branch `p4-formatting`. After it is
merged, plan step 2 (tables) with the owner. They try features in their own
time, so don't wait for that (owner, 2027-01-02). Not tried by them yet: the
templates, documents and formatting. The PC has the app with documents; the
phone doesn't.

P4 step 1 (owner's choices of 2027-01-02):

- Formatting first, then tables, diagrams and the endless canvas.
- Buttons and shortcuts: a small bar, Ctrl+B and Ctrl+I, and typing "- " or
  "# " at the start of a line.

How it works:

- The bar shows at the bottom while writing in a box that isn't code. At the
  start of a line, `#`, `##`, `###`, `-`, `*`, `1.`, `[]` and `>` followed by a
  space also work. Tab moves a line to the right.
- Fleather is the editor (ADR-0011, **Proposed**). Only `lib/src/writing/` knows
  it. `WritingController` holds the writing of one box, and `TextFormat` (core)
  is the formatting that is stored, beside the plain text. No schema change.
- Every line is a whole number of ruled lines high, so writing stays on the
  paper's lines.
- Choosing a drawing ends the writing, and writing lets go of the drawing, so
  only one toolbar with Undo shows.
- In tests, `find.text` doesn't find writing. Use `written`, `writeIn` and
  `writtenIn` from `test_data.dart`.
- Typing in a long entry was about 3 times faster than before in a trial on the
  PC. **The phone hasn't been measured or tried:** check its keyboard,
  backspace, selecting and speed.
- Not there yet: links in the writing (PN-EDT-002), and formatting on cards.
  Typing in a box while it looks like code drops its formatting. Backspace
  can't undo a list on the very first line of a box; the button can.

P3 (owner's choices of 2026-12-31):

- Templates first, then documents. The new editor (paragraphs stored
  separately, headings, lists) moved to P4.
- Gratitude and Weekly look-back matter most; guitar tabs least. The full list
  is in `docs/roadmap.md`.
- Documents show one page at a time.

P3 step 1, how it works:

- "Templates" is next to "New entry", in the journal and in a notebook.
- `PageTemplate.newPage()` makes an ordinary scrapbook page. The templates are
  in `built_in_templates.dart` (core); a new one also needs an icon in
  `template_picker.dart`.
- A box's question is `BoxStyle.prompt`, shown while the box is empty. It is
  never part of the writing. An untouched template isn't saved.
- `MoodSpot` on an entry says where it asks for a mood: on the page, in the
  tools (the usual), or not at all. Schema version 7 adds it.
- A `PicturePiece` without a picture is a spot that waits for one.
- `Placement.height` of a text box now remembers how tall it was, so boxes
  written in as a column on a phone make room when the whole page is opened.
  Before, they could cover the box below. It is only noted while there is
  something else to save. Boxes from before this version have no height noted
  until they are next edited on the whole page.
- Cards still show only the first box of a page, which matters more now.

P3 step 4 (owner's choices of 2027-01-01):

- A document's page grows as you write, like a scrapbook page: text boxes,
  pictures and drawings anywhere. The owner decides when to start a new page.
- One page shows at a time, with a list of small page pictures to jump around.
- In a notebook, documents have their own row of cards at the top, above the
  dated entries.
- A document can be in no notebook. It then shows on a shelf of its own on the
  home page, where one can also be started, and can be moved into a notebook
  later.

How it works:

- "New document" is on the home page's Documents shelf and in a notebook, next
  to "New entry". A document's ⋮ menu renames it, moves it to a notebook or to
  the trash.
- Wide windows show the small page pictures on the left. Elsewhere a bar at the
  bottom turns the pages and opens the pictures. Ctrl+Page Up and Ctrl+Page
  Down turn pages too. Pages are dragged into another order (with a finger,
  hold first), or moved with Move earlier and Move later.
- "Add page" puts an empty page after the open one. Unlike a new entry, an
  empty page is kept.
- A page can go to the trash on its own, or to another document, where it
  becomes the last page. It keeps its id.
- Deleting a notebook asks about its documents too.
- Code: `document/` in core, `sql_document_repository.dart`, and
  `lib/src/documents/` in the app. `PageDraft` and `PageEditing`
  (`lib/src/journal/`) hold what the page of an entry and of a document share:
  add a new kind of box there, not in the entry editor.
- Schema version 9 adds `documents` and `document_pages`. In a backup, each page
  is a thing of its own, so pages written on two devices are both kept. If a
  document was deleted for good on one device and a page of it was written in
  later on the other, the document stays with that page.
- The agent chose these details; the owner may want them changed.
- Not there yet: documents in collections (PN-DAT-008), a page saved as a
  template or started from one, a cover for a document, and opening at the page
  that was open last.
- Opening a very large document hasn't been measured (PN-PER-005).

The Windows check of `f8d0252` failed once in the storage tests. Both later
runs of the same code passed. A slow GitHub computer is the likely cause, not
proven, so the storage tests now have 2 minutes each (`dart_test.yaml`).
The checks have passed since.

P3 step 3, how it works:

- "Save as template…" is in the writing page's ⋮ menu, also on a page with only
  empty boxes. The window has a name and a switch, "Keep what's on the page",
  off at first. Off, the boxes are emptied, pictures become spots, and gaps
  left by long writing close (`PageLayout.emptied`). A plain page always keeps
  its writing.
- The owner's templates come first in the Templates window, under "My
  templates", with Rename and Move to trash. A page saved under a name that
  exists takes that template's place, after saying so.
- What a template puts on a page doesn't count as writing, so a new page left
  as it is isn't saved, also when the template kept its content.
- `OwnTemplate` and the templates that come with the app are both an
  `EntryTemplate`. Schema version 8 adds the `templates` table; pages are kept
  as for entries. Backups and the trash include templates.
- The agent chose these details; the owner may want them changed.
- Not there yet: the owner can't set the question an empty box asks, only its
  name.

P3 step 2, how it works:

- Eleven more templates, 15 in all, under six headings in the window
  (`TemplateGroup`). Only those under Wellbeing ask for a mood.
- Play or script and Story are for people who have never written one. Study
  notes serve lectures, textbooks, reference books and videos.
- A `DrawingPart` puts a drawing box on a page. Any empty drawing box now says
  "Draw here".
- `share` makes one part of a row wider than the others. `text` is what a box
  starts with, such as empty guitar tab lines. An entry where that text is
  still the only text isn't saved, but the word count does count it.
- A tab line is 28 letters, so that it doesn't wrap on the owner's phone,
  which is 346 units wide. Check phone screens at that width, not 392.
- Boxes that move by themselves to make room on an untouched template no
  longer count as the owner's change (`EntryDraft.makeRoom`).

Scrapbook step 4 (cover pictures) is done, merged in PR #17.

Step 4 (PN-UI-018, owner's choices of 2026-12-27):

- A notebook's cover fills the front of its card. The spine stays, and the
  name label sits near the bottom.
- An entry's cover is a square beside the text on its card, and goes across
  the top of its tile on the home page. That shelf is taller while any tile
  has a cover.
- Choose it with "Cover picture…" in a card's menu, or on the writing page
  under "Cover picture" in the tools. "Use as cover" in a picture's menu uses
  one that is already on the page. Nothing gets a cover by itself.
- A window lets the owner drag the picture to choose the part that shows. The
  picture is kept whole; `Cover` holds its id and the position, from -1 to 1.
- An entry with only a cover is kept.
- Schema version 6 adds the cover columns to `notebooks` and `entries`. The
  real notes are upgraded the first time the new app opens them. After that,
  an older build can't open them.
- Deleting a picture for good now also checks covers.
- Positioning needs a mouse or finger; there is no keyboard way yet.
- Code: `cover.dart` (core), and `lib/src/covers/` in the app.

Still open from step 3: ADR-0010 is Proposed, saving a large drawing hasn't
been measured, and no real stylus has been tried.

Step 3 (owner's choices of 2026-12-27):

- Drawings live only in drawing boxes (PN-EDT-025). This replaces drawing
  anywhere on the page (PN-EDT-022, now Deferred).
- Only a stylus draws. The owner has none yet, so the drawing toolbar has a
  switch for a finger or mouse, off each time an entry opens (PN-EDT-026).
  **Nothing has been tried with a real stylus.**
- Pen with pressure, highlighter, whole-stroke eraser, set colours or any
  colour, three thicknesses, Undo and Redo.
- The Label tool puts short text in the drawing. A label belongs to the
  drawing, not to the page.
- A bigger box gives more room; the drawing keeps its size.
- Text box, Picture and Drawing are now in one "Add" menu, because a phone's
  top bar had no room for three buttons.
- Strokes are kept in an `ink` block (ADR-0010, **Proposed**). Saving a large
  drawing hasn't been measured yet, which PN-TBD-007 asks for.
- Code: `drawing.dart` (core), `DrawingCanvas`, `DrawingTools` and
  `DrawingToolbar`.

Step 2 (reading view) is done, merged in PRs #14 and #15. The owner tried it
on the phone and was happy with it.

How it works: the page remembers the order boxes and pictures were added
(`PageLayout.order`, `readingOrder`), and storage keeps it in
`reading_order`, giving a box put back with Undo a key between its
neighbours. `ReadingColumn` shows it; `BoxControllers` and `PagePhoto` are
shared with `ScrapbookPage`. On a phone the whole page's "Actual size" is in
the ⋮ menu, as the top bar has no room for it. The phone is set to stay awake
while plugged in by USB (`adb shell svc power stayon usb`, owner's request
of 2026-12-27); `svc power stayon false` turns it off.

The owner opens the PC app from a **MindScribe** shortcut on their desktop
(made 2026-12-27). It points to `notebook.exe` in
`apps/notebook/build/windows/x64/runner/Release`, so every release build
there updates it. Rebuild the normal app there after a benchmark build.

Step 2 (owner's choices of 2026-12-27):

- Phones (and windows narrower than 600 on their short side) open a
  scrapbook page as one column; a "Whole page" button switches. Tablets
  open the whole page first, with a "Reading view" button (owner's review
  of 2026-12-27). Windows wide enough for the page show only the page.
- In the column you can write in any box, but moving, resizing and turning
  happen on the whole page.
- The column shows the writing first, then boxes and pictures in the order
  they were added.
- The choice isn't remembered: each page opens as a column on a phone.

Step 1b (owner's choices of 2026-12-27):

- A page holds several text boxes (`text_box` blocks, ADR-0005), each moved
  and resized like a picture, so text is never hidden under a picture. A plain
  entry still looks like one lined page.
- Add a box with the "Add text box" button, which puts a full-width box below
  everything, or by double-tapping (double-clicking) an empty spot, which puts
  a smaller box there.
- Each box, the first writing included, has a look: Lined paper, Plain, Code
  or Sticky note (PN-EDT-020), chosen from its "..." menu. It can also have a
  name shown at the top, up to 60 characters (PN-EDT-021).
- An entry with only boxes is kept. The word count adds up every box. Cards
  still show only the first writing; decide in P3 whether they
  should join the boxes in reading order.
- Pictures turn with a handle at the bottom left, snapping to quarter turns
  within 5 degrees. Text boxes don't turn.

- Each box can have one of nine colours (PN-EDT-023), and a code box a
  language whose words are coloured as you type (PN-EDT-024): C, C++, C#,
  Java, Python, MATLAB, Bash, Shell, PowerShell, Batch, Make, HTML, XML and
  Markdown. The colourer is written for MindScribe (`code_highlight.dart`),
  with no package (owner's choices of 2026-12-27).
- When a box grows taller, what starts in its bottom quarter or below it
  moves down to make room (`PageLayout.makeRoomBelow`), so a box never
  covers the next. Boxes added below sit 48 apart, so their handles don't
  touch.
- Scope added during the stage is listed in `docs/roadmap.md` (owner's
  request of 2026-12-27, for project planning).
- Never type into the practice app while the owner is using the PC: the
  keystrokes can land in their window.

Step 1 (pictures) was merged in PR #12. The phone showed a photo the right
way up. After the owner tried it, two fixes were added: a finger tap chooses a
picture again, and pinching with two fingers zooms the page on a phone.

Step 1 (owner's choices of 2026-12-26):

- Pictures come from files (Windows) or the photo picker (Android) only. No
  camera, pasting or dragging in yet.
- A scrapbook page is 800 units wide and grows downwards. Narrow windows fit it
  to the screen; a button shows it at actual size, scrolling sideways.
- Adding a picture puts it below everything else, up to 360 wide. Handles move
  and resize it; its "..." menu has Bring to front, Send to back and Remove
  from page (with Undo). The writing box has the same handles, drawn faintly.
- Pictures are stored unchanged inside the encrypted database, up to 50 MB each
  (ADR-0009). Schema version 5 adds the `attachments` table. The real notes
  are upgraded the first time the new app opens them.

P2 Step 6 (2026-12-26):

- The freeze when jumping from the oldest entry to the newest is fixed. It was
  about 1 second on both devices with 1,000 entries.
- Typing in a long entry still stutters a little on the phone. The cause is the
  writing box, which P3 rebuilds as blocks; measure again then.
- The benchmark (`benchmark/journaling.dart`) now uses the encrypted database
  in a folder of its own. On the PC, run it with `LOCALAPPDATA` set to a
  practice folder. On the phone it installs over MindScribe, so install the
  normal build again afterwards. Keep the phone's screen on while it runs
  (`adb shell svc power stayon true`, then `false`).
- The benchmark build replaces the app in the build folder. Rebuild the normal
  app before the owner opens MindScribe from there.

The owner's goal (2026-12-26): MindScribe should be "like Notion, but better
and only mine", and should not depend on Claude, GitHub or any online service
once it is done. The exit plan and a pendrive kit with setup programs are in
`docs/roadmap.md` (P13). Sync stays as planned, through the owner's own server
(P8).

Step 5 (owner's choices of 2026-12-25):

- The home page has shelves (PN-UI-017; documents came on 2027-01-01): the 10 newest journal entries
  in no notebook and no collection ("See all" opens the Journal), the
  collections opened or changed most recently, and the notebooks. A notebook
  in a collection leaves the bottom shelf unless it is pinned.
- Collections hold notebooks and entries. Add them from the ⋮ menus or the
  writing page's tools. Deleting a collection never touches what is in it.
- Cards are dragged onto each other, or moved with Move earlier and Move
  later. Pinned cards stay first.
- When a collection was last opened is kept on the device only, so it doesn't
  trigger the backup reminder.
- Custom covers for notebooks and journal tiles (PN-UI-018) came after
  pictures, as step 4 of the scrapbook pages stage.

Steps 1 to 4 are done. Notes are saved in an encrypted database, and entries
save themselves within two seconds while writing (`EntryDraft`). Backups are one
file with a password (ADR-0008).

The trash (step 4, owner's choices of 2026-12-20):

- Entries go to the trash from their card or their page, with Undo. Deleting a
  notebook asks which of its entries go with it, with Select all (PN-DAT-037).
  Nothing is ticked at first. Kept entries show in the journal in no notebook,
  and go back into the notebook if it is restored.
- The Trash page is next to Archived on the notebooks page.
- Nothing leaves the trash until the owner deletes it forever or empties the
  trash. After 3 weeks the notebooks page suggests emptying it; "Not now" waits
  another 3 weeks (PN-TBD-011).
- Deleting forever keeps a small marker, so a backup restore doesn't bring the
  thing back. Trashing counts as a change for backups.

**The owner's real notes may now be on their PC and phone.** So:

- Never change a released step in `schema.dart`. Add a new one, with a test that
  opens a database made by the old version.
- A new table must also be added to `merge.dart`, or backups lose it.
- Never delete or change the app's folder: `%LOCALAPPDATA%\MindScribe` on the
  PC. Tests and benchmarks use folders of their own. To try the real Windows app
  safely, start it with `LOCALAPPDATA` set to another folder.
- Android only updates an app signed with the same key. Builds from the owner's
  PC share one key, but the app from CI has another. Installing that one means
  removing the old app, which **erases the notes on the phone**. Make a
  permanent signing key before anyone needs to install from CI.

On Linux nothing is saved yet, because there is no way to lock the key there
(ADR-0007). The app shows a warning instead.

`apps/notebook/benchmark/` has two programs to run on real devices: one for
journaling (ADR-0002) and one for storage (ADR-0003). After a Flutter upgrade,
run the first with both drawing engines (`windows/runner/main.cpp`).

Owner's choices for P2 (2026-12-13):

- Notes are encrypted from the first save. The device keeps the key until the
  password screen in P6.
- Pictures go anywhere on the page, as in a scrapbook. Drawings go in a box
  (changed on 2026-12-27 to anywhere on the page, and back later that day).
- Restoring a backup adds to the notes, and the copy changed last wins. The app
  suggests a backup after a week with changes.
- The memory use measured in P1 is acceptable for now. Measure again in step 6.

Finding entries by tag can wait; the owner is in no hurry for it.

Mood belongs to the journal and to templates about
wellbeing, not to goal setting or other notebooks (`MoodSpot`).

Every page shares one `AppData`, which holds the repositories. Save through it
so that all open pages refresh. `EntryDraft` holds an entry while it is being
written, and the page and its side tools share it. It is a `PageDraft`, like
the `DocumentPageDraft` of a document's page. New tools for the writing
page go in `entry_tools.dart`.

The five mood names (Great, Good, Okay, Low, Rough) are stored, so they can't
change.

From step 5 on, the owner wants "vibe coding": they describe what they want
and try the result, and the agent writes the code. Don't set coding exercises.

## Development environment

- Windows 11 PC, with VS Code and its Dart, Flutter and Claude Code
  extensions. The Claude Code CLI is also installed.
- Flutter stable 3.50 (Dart 3.14).
- **Windows builds:** Build Tools for Visual Studio with the "Desktop
  development with C++" workload, which includes the Windows SDK. The full
  Visual Studio IDE is deliberately not installed.
- **Android builds:** Android Studio supplies the SDK, cmdline-tools and
  licences. Testing happens on the owner's Android phone over USB; there is
  no emulator. On this PC, Flutter can't install the NDK by itself, because
  `sdkmanager.bat` splits `ndk;<version>` at the semicolon. If a Flutter
  upgrade needs a new NDK, run `android.exe sdk install "ndk/<version>"` from
  the SDK's `cmdline-tools/latest/bin` folder.
- Claude's cloud workspace (the claude.ai chat) can't download the Flutter or
  Dart SDK. All building and running happens on the owner's PC and in CI.

## Hardware and platform notes

- The DIY Kindle has a **colour** screen. It is the "future custom Linux
  tablet" of PN-PLT-005. E-ink optimisation is out of scope (PN-PLT-009).
- A custom phone OS was mentioned as a possible future target. It is **not**
  in the register, so add it there before designing for it (PN-DEV-013).

## Open items for the owner

- **On hold at the owner's request (2026-12-13): don't raise it until they
  do.** Decide how links from highlighted text should work (P1 step 10). The
  register covers linking whole entries (PN-JRN-007) and tagging items and
  content blocks (PN-DAT-011), but not linking a range of text inside a
  block. Add a requirement before it becomes more than a proof of concept
  (PN-DEV-013). Questions: is it a link, a tag, or both? Does the target show
  what points to it? What happens when the highlighted text is edited or the
  target is archived?
- **Diagrams in P4 (asked 2026-12-27):** the owner asked about building
  draw.io or a Figma-like tool into MindScribe. The advice was native diagram
  tools (PN-EDT-018), perhaps with `.drawio` import and export later, rather
  than embedding draw.io in a web view; draw.io's licence and trademarks need
  checking first. The owner will decide when P4 comes ("Let's see later when
  we get to this phase").
- Choose a licence. The repository is public and has none, which means
  "all rights reserved".
- Decide on the questions in section 7 of `docs/security/threat-model.md`.
  They are not requirements until they are added to the register.
