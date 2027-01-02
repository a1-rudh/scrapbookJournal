# Roadmap

What we plan to build, in order. The owner agreed this order on 2026-12-13. It
can change as they try things. `docs/status.md` has the detail for the current
phase, and the workbook has the requirements behind each phase.

## P1: the app and its basic screens (done)

| Step | What you get | Status |
|---|---|---|
| 1–6 | Flutter, automatic builds, navigation, paper look, notebook covers | Done |
| 7 | Journal: write, edit, date and file entries | Done |
| 8 | Quick capture. The Journal tab shows only entries in no notebook, unless you turn on "All entries" | Done |
| 8b | Tools beside the page: date, notebook, mood and tags on the left, word count on the right | Done |
| 8c | Quick captures as yellow "PostIt #1" notes, emoji moods, and an "Up to" line | Done |
| 9 | Speed and memory tests with 1,000 entries on the PC and phone | Done |
| 10 | Linking highlighted text to a notebook or entry | On hold |

## P2: saving (done)

The owner approved this plan on 2026-12-13.

| Step | What you get | Status |
|---|---|---|
| 1 | An encrypted database, tested on the PC and phone. Nothing new to see. | Done |
| 2 | Notes are still there after closing the app. They save while you type. | Done |
| 3 | Backup and restore: one file, protected by a password you choose | Done |
| 4 | Delete entries and notebooks, with a trash to restore them from | Done |
| 5 | Collections, a home page of three shelves, and dragging notebook cards into your own order | Done |
| 6 | Speed and memory tests again, and a fix for the freeze when jumping to the newest entry | Done |

## After P2: scrapbook pages (done)

An entry starts as plain writing. Adding a picture or a drawing turns it into a
scrapbook page, where the writing, pictures and drawings are boxes to drag,
resize and overlap.

| Step | What you get |
|---|---|
| 1 | Pictures from files or the phone's gallery, placed anywhere. **Done** (PR #12, 2026-12-27). |
| 1b | **Text boxes:** several writing boxes on a page, each moved and resized like pictures, so text is never hidden under a picture. Add one with a button or by double-tapping an empty spot. Each box has a look (lined paper, plain, code or sticky note) and an optional name at the top. Pictures can also be **rotated**. Also box colours and code coloured by language (see below). **Done** (PR #13, 2026-12-27). |
| 2 | A reading view on the phone: the boxes in one readable column. A button shows the whole page, and you can zoom. The column follows the order things were added, and you can write in it; arranging happens on the whole page. **Done** (PR #14, 2026-12-27); tablets open the whole page first. |
| 3 | **Drawing boxes** for a stylus: pen, highlighter, eraser, any colour, three thicknesses, pressure, Undo and Redo, and text labels in the drawing. **Done** (PR #16, 2026-12-27). |
| 4 | Cover pictures for notebooks and journal tiles, from the device: a trip photo, or an equation or Newton's face for a calculus notebook (PN-UI-018). Also from a picture on the entry's page, and you choose which part shows. **Done** (PR #17). |

### Scope added during the stage

The stage was planned on 2026-12-13 with steps 1 to 3. Requests that come up
while a step is under way are listed here first, with the step they joined,
so the growth stays visible. For each one, the owner decides whether it
belongs now or in a later phase.

| Added | Joined | What | Why |
|---|---|---|---|
| 2026-12-25 | Step 4 (new) | Cover pictures for notebooks and journal tiles (PN-UI-018) | Owner's request while planning collections |
| 2026-12-26 | Step 1 | Pinch to zoom on the phone; a finger tap chooses a picture | Found when the owner tried step 1 on the phone |
| 2026-12-27 | Step 1b (new) | Several text boxes, double-tap to add, turning pictures (PN-EDT-020) | Text typed under a picture was hidden |
| 2026-12-27 | Step 3 (changed) | Drawing anywhere on the page instead of in a box (PN-EDT-022) | Owner's choice when planning text boxes |
| 2026-12-27 | Step 1b | Box looks: plain, code and sticky note besides lined paper (PN-EDT-020) | Owner's request |
| 2026-12-27 | Step 1b | A name at the top of a box (PN-EDT-021) | Owner's request |
| 2026-12-27 | Step 1b | Nine box colours (PN-EDT-023) | Owner's request after trying text boxes |
| 2026-12-27 | Step 1b | Code coloured by language, for 14 languages (PN-EDT-024) | Owner's request after trying text boxes; could have waited for P4 |
| 2026-12-27 | Step 1b | A box that grows moves what is below it down; wider gap between boxes | Found while trying colours: a growing box covered the one below, the original hidden-text problem |
| 2026-12-27 | Step 2 | Tablets open the whole page first, not the reading view | Owner's review of step 2 |
| 2026-12-27 | Step 3 (changed) | Drawing in boxes again, not anywhere on the page (PN-EDT-025 replaces PN-EDT-022) | Owner's choice when planning step 3 |
| 2026-12-27 | Step 3 | Highlighter, own colours, pressure, Undo and Redo, labels in drawings (PN-EDT-027 to 029) | Owner's choices when planning step 3 |

## Later phases

| Phase | What you get |
|---|---|
| P3 (done) | **Templates**, then longer documents with pages (plan below) |
| P4 (now) | The new editor with formatting, then tables, **diagrams** whose lines stay joined when you move things (PN-EDT-018), and an endless canvas (plan below). May run into P5. |
| P5 | Goals, activities, ideas, learning, projects and people |
| P6 | Password, encryption and recovery |
| P7 | Search and older versions of entries. Backups came early, in P2. |
| P8 | Sync between the PC and phone, through the owner's own server |
| P9 | Optional AI assistant that runs on the device, including a **writing coach** and suggested headings for PostIts |
| P10 | Turning entries into stories, and sharing them privately |
| P11 | Git integration and other extras |
| P12 | Final testing and tuning on every device |
| P13 | **Exit plan:** the owner keeps, builds and changes MindScribe without Claude and without GitHub |

The writing coach is covered by PN-AI-013. It must run on the device
(PN-AI-001, PN-AI-002), stay off until asked (PN-AI-006), and never change the
owner's writing without approval (PN-AI-010, PN-AI-011).

## Exit plan (P13)

The owner asked on 2026-12-27 about hosting Git on their own PC instead of
GitHub. It is possible (a plain Git repository, or Gitea for a web page); what
goes away is GitHub's automatic checks. Decide when this phase comes.

The owner asked for this on 2026-12-26. MindScribe is to be "like Notion, but
better and only mine", so once it is done it should not depend on Claude, GitHub
or any other online service. The notes already don't: they live only on the
owner's devices and in their backup files. The phase covers the rest:

- **The code:** a full copy with its history on the owner's PC and a backup
  drive, using Git without GitHub. Making the GitHub repository private, or
  deleting it, is the owner's choice.
- **Building:** a step-by-step guide to build the PC and phone apps by hand, the
  tools to keep installed, and a permanent Android signing key kept safe.
- **Handover:** a plain description of how the app is put together, so the
  owner or another developer can change it later.
- **Pendrive kit** (owner's idea of 2026-12-26): one pendrive with everything
  needed to set up a new device:
  - Windows: a setup program, and the plain app folder that runs from the
    pendrive. The app is about 33 MB.
  - Android: the APK, signed with the permanent key so that updates keep the
    notes.
  - Linux (the tablet): a single-file app (AppImage) or an install package.
- **First start on a new device:** a wizard that offers "Bring my notes":
  restore a backup file, or sync through the owner's server (P8). Windows
  doesn't let anything start by itself when a phone or pendrive is plugged in,
  so the owner opens the setup program.
- **Sync (P8):** through the owner's own server, never through someone else's
  service. (Syncing directly over the home Wi-Fi was suggested on 2026-12-26
  and set aside by the owner the same day.)
- Until P6, the PC's notes are locked to the Windows account. Copying the notes
  folder to another PC won't open it; a backup or sync will.

## Templates (P3)

Planned with the owner on 2026-12-31 (PN-UI-009). A template is a page that
opens with named boxes, each asking something. The entry is an ordinary one
from then on. Similar uses share a template.

| Step | What you get |
|---|---|
| 1 | Choosing a template, and the first four, which ask for a mood on the page: **Gratitude** and **Weekly look-back** (the owner's top priorities), How am I doing?, and Dear diary. Done, merged in PR #18. |
| 2 | The others, without a mood: daily and weekly progress; goal; study notes, one template for lectures, textbooks, reference books and videos; notes on a non-fiction book; inventor's notebook; experiment journal; story, play and script writing for people who have never done it; trip journal; and guitar tabs last. Eleven templates. Done, merged in PR #19. |
| 3 | Saving your own page as a template, with or without what is on it. **Done,** merged in PR #20. |
| 4 | Documents: one long piece of writing with several pages, in a notebook next to its entries. One page shows at a time, like a book, with small page pictures to jump around. A page grows as you write. Documents in no notebook have a shelf on the home page. **Done,** merged in PR #21. |

Finance tracking waits for tables (P4).

## Editor, tables, diagrams and canvas (P4)

Order chosen by the owner on 2027-01-02.

| Step | What you get |
|---|---|
| 1 | **Formatting** in entries, text boxes and documents: bold, italic, underline, strikethrough, three sizes of heading, bullet and numbered lists, checklists and quotes. A bar of buttons, Ctrl+B and Ctrl+I, and typing "- " or "# " at the start of a line. **Built** on branch `p4-formatting`. |
| 2 | Tables |
| 3 | Diagrams on the pages there are now |
| 4 | The endless canvas |

Links in the writing (PN-EDT-002) don't have a step yet.

## Ideas without a place yet

- **The name "PostIt":** Post-it is a 3M trademark. Choose another name, such
  as "Sticky note", before the app goes to other people.
- **Diary look:** spiral rings, an elastic band and a matching app icon. The
  owner is still thinking about it. Draw our own; don't copy the picture they
  shared, because its owner is unknown and this repository is public.
- **Spellcheck:** the phone first, then Windows. Not in the register yet.
- **Finding entries by tag:** part of search (PN-SRC-003) in P7, unless the
  owner wants it sooner.
- **iPhone version:** required (PN-PLT-002), but waits for a Mac to build on.
