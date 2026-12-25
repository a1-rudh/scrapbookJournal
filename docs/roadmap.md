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

## P2: saving (now)

The owner approved this plan on 2026-12-13.

| Step | What you get | Status |
|---|---|---|
| 1 | An encrypted database, tested on the PC and phone. Nothing new to see. | Done |
| 2 | Notes are still there after closing the app. They save while you type. | Done |
| 3 | Backup and restore: one file, protected by a password you choose | Done |
| 4 | Delete entries and notebooks, with a trash to restore them from | Done |
| 5 | Collections, a home page of three shelves, and dragging notebook cards into your own order | Done |
| 6 | Speed and memory tests again, and a fix for the half-second freeze | Next |

## After P2: scrapbook pages

An entry starts as plain writing. Adding a picture or a drawing turns it into a
scrapbook page, where the writing, pictures and drawings are boxes to drag,
resize and overlap.

| Step | What you get |
|---|---|
| 1 | Pictures from files or the phone's gallery, placed anywhere |
| 2 | A reading view on the phone: the boxes in one readable column. A button shows the whole page, and you can zoom. |
| 3 | A drawing box, with pen colours, thickness and an eraser |
| 4 | Cover pictures for notebooks and journal tiles, from the device: a trip photo, or an equation or Newton's face for a calculus notebook (PN-UI-018) |

## Later phases

| Phase | What you get |
|---|---|
| P3 | Longer documents with pages, the block system, and **templates** |
| P4 | Headings, lists and tables; an endless canvas; **diagrams** whose lines stay joined when you move things (PN-EDT-018). May run into P5. |
| P5 | Goals, activities, ideas, learning, projects and people |
| P6 | Password, encryption and recovery |
| P7 | Search and older versions of entries. Backups came early, in P2. |
| P8 | Sync between the PC and phone, through the owner's own server |
| P9 | Optional AI assistant that runs on the device, including a **writing coach** and suggested headings for PostIts |
| P10 | Turning entries into stories, and sharing them privately |
| P11 | Git integration and other extras |
| P12 | Final testing and tuning on every device |

The writing coach is covered by PN-AI-013. It must run on the device
(PN-AI-001, PN-AI-002), stay off until asked (PN-AI-006), and never change the
owner's writing without approval (PN-AI-010, PN-AI-011).

## Templates (P3)

Before building them, hold a planning session with the owner to choose the
templates and what each contains (PN-UI-009). Ideas so far:

- **About wellbeing, with a mood:** Gratitude, and "How am I doing?".
- **Without a mood:** goal setting or a goal journal, finance tracking, and an
  inventor's notebook.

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
