# MindScribe — Requirements Register (PN-SRS-001 v1.0)

> Generated from `Personal_Notebook_Requirements_Register_v1.0.xlsx` by
> `tools/requirements_to_md.py`. The workbook is the source of truth; do not
> edit this file by hand.

## Baseline

- **Document ID:** PN-SRS-001
- **Version:** 1.0
- **Status:** Pre-development baseline
- **Product:** MindScribe
- **Platforms:** Android, iOS, Windows, Linux
- **Development environment:** Windows, VS Code, Codex, GitHub
- **Requirements count:** 355
- **Open decisions:** 22
- **Acceptance scenarios:** 20

## Workbook rules

1. Use the Requirements sheet as the master requirements register. Filter by Module / Category, Priority / Status or Implementation Status.
2. Requirement IDs are permanent. Do not renumber or reuse an ID.
3. Update Implementation Status, Architecture Reference, Source File(s), Test File(s), Verification Method and Verification Status as work progresses.
4. Do not mark a requirement Verified merely because code has been written. Record passing test or acceptance evidence.
5. Proposed targets and TBD items are not frozen engineering decisions. Resolve them before implementing the affected module.
6. Use the Open Decisions sheet to record decisions, owners and resolution notes.
7. Use the Acceptance Tests sheet to track end-to-end verification scenarios.
8. Print the Requirements sheet in landscape orientation; it is configured to repeat the header row and fit to page width.

Priority counts: MUST 274, SHOULD 70, FUTURE 5, BASELINE 4, DEFERRED 4, TBD 4, PROPOSED 4.

## Development phases

| Phase | Scope | Status |
|---|---|---|
| P0 | Requirements, architecture, threat model and repository | Not Started |
| P1 | Cross-platform application shell and dashboard | Not Started |
| P2 | Identity, notebooks, collections and persistence | Not Started |
| P3 | Journal, document pages and content engine | Not Started |
| P4 | Rich text, attachments, canvas and handwriting | Not Started |
| P5 | Goals, activities, ideas, learning, projects and people | Not Started |
| P6 | Local security, encryption and recovery | Not Started |
| P7 | Search, revision history and backup | Not Started |
| P8 | Self-hosted encrypted synchronisation | Not Started |
| P9 | Local AI assistant | Not Started |
| P10 | Story Studio and private sharing | Not Started |
| P11 | Git integration and other optional capabilities | Not Started |
| P12 | Platform validation and performance optimisation | Not Started |

## Requirements

### General Product

- **PN-GEN-001** [MUST] The application shall function as a private personal notebook and knowledge-management environment.
- **PN-GEN-002** [MUST] The application shall combine journaling, personal organisation, brainstorming, scrapbooking, learning and project documentation.
- **PN-GEN-003** [MUST] The application shall support independent content creation without forcing users into predefined productivity workflows.
- **PN-GEN-004** [MUST] The application shall support both structured and free-form content.
- **PN-GEN-005** [MUST] Content shall be able to exist independently or be associated with notebooks and collections. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-GEN-006** [MUST] All user-created content shall be private by default.
- **PN-GEN-007** [MUST] The application shall support offline operation for its core functionality. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-GEN-008** [MUST] The application shall preserve user ownership and portability of data.
- **PN-GEN-009** [MUST] Ordinary notebook operation shall not require an external cloud service. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-GEN-010** [MUST] The application shall support keyboard, touch and stylus interactions where the platform provides them. _(Implementation: Tested; Verification: Not Verified)_

### Platforms

- **PN-PLT-001** [MUST] The application shall support Android. _(Implementation: Tested; Verification: Not Verified)_
- **PN-PLT-002** [MUST] The application shall support iOS.
- **PN-PLT-003** [MUST] The application shall support Windows. _(Implementation: Tested; Verification: Not Verified)_
- **PN-PLT-004** [MUST] The application shall support Linux. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-PLT-005** [SHOULD] The architecture should support a future custom Linux tablet with a colour display and stylus.
- **PN-PLT-006** [MUST] The application shall provide a consistent underlying data model across platforms. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-PLT-007** [MUST] Platform-specific capabilities shall be isolated behind suitable abstractions. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-PLT-008** [SHOULD] The application should adapt its layout to different display sizes and input methods. _(Implementation: Tested; Verification: Not Verified)_
- **PN-PLT-009** [BASELINE] E-ink-specific optimisation is not required.

### UI & Navigation

- **PN-UI-001** [MUST] The application shall provide a home dashboard. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-002** [MUST] The dashboard shall display notebook cards. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-003** [MUST] Users shall be able to create, rename, archive and delete notebooks. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-004** [MUST] Users shall be able to pin and rearrange notebook cards. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-005** [MUST] Users shall be able to customise notebook card appearances.
- **PN-UI-006** [MUST] Users shall be able to create and manage collections. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-007** [MUST] The application shall provide configurable navigation.
- **PN-UI-008** [SHOULD] The dashboard should support configurable widgets and layouts.
- **PN-UI-009** [SHOULD] The application should provide reusable customisable templates. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-010** [MUST] The application shall provide a universal quick-capture mechanism. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-011** [MUST] Quick capture shall allow users to record information before deciding where to organise it. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-012** [SHOULD] The interface should use a notebook/scrapbook-inspired visual language. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-UI-013** [MUST] The interface shall prioritise usability over reproducing physical notebook dimensions.
- **PN-UI-014** [MUST] The application shall provide an archive or trash area for recoverable deleted content. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-015** [SHOULD] The application should provide recent-content and relevant activity views. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-016** [SHOULD] Quick captures should stay recognisable in entry lists and carry a numbered default name until the user gives them a title. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-017** [MUST] The home dashboard shall show four shelves: the newest journal entries that are in no notebook and no collection, the documents in no notebook, the most recently opened or changed collections, and the notebooks in no collection together with every pinned notebook. _(Implementation: Tested; Verification: Not Verified)_
- **PN-UI-018** [MUST] Users shall be able to give a notebook or a journal entry a cover picture taken from the device, shown on its card or tile. _(Implementation: Tested; Verification: Not Verified)_

### Journal

- **PN-JRN-001** [MUST] Users shall be able to create independent journal entries. _(Implementation: Tested; Verification: Not Verified)_
- **PN-JRN-002** [MUST] Users shall be able to create multiple journal entries on the same date. _(Implementation: Tested; Verification: Not Verified)_
- **PN-JRN-003** [MUST] Journal entries shall not be restricted to one entry per day. _(Implementation: Tested; Verification: Not Verified)_
- **PN-JRN-004** [MUST] Journal entries shall not be forced into a single daily document. _(Implementation: Tested; Verification: Not Verified)_
- **PN-JRN-005** [MUST] Journal date shall be stored independently from the entry's creation timestamp. _(Implementation: Tested; Verification: Not Verified)_
- **PN-JRN-006** [MUST] Users shall be able to associate entries with notebooks and collections. _(Implementation: Tested; Verification: Not Verified)_
- **PN-JRN-007** [MUST] Users shall be able to link journal entries to other entries and application entities.
- **PN-JRN-008** [MUST] The application shall support a daily index of entries.
- **PN-JRN-009** [SHOULD] Daily grouping should be derived from journal dates unless the user adds persistent day-level information. _(Implementation: Tested; Verification: Not Verified)_
- **PN-JRN-010** [MUST] Users shall be able to search and filter journal entries. _(Implementation: Tested; Verification: Not Verified)_
- **PN-JRN-011** [MUST] Journal entries shall support rich text and mixed-media content.
- **PN-JRN-012** [SHOULD] Journal entries should support optional mood and reflection metadata. _(Implementation: Tested; Verification: Not Verified)_
- **PN-JRN-013** [MUST] Journal entries shall retain their identity when moved between notebooks. _(Implementation: Tested; Verification: Not Verified)_
- **PN-JRN-014** [MUST] Journal entries shall remain usable independently of linked projects, people or documents.
- **PN-JRN-015** [SHOULD] Journal entries should support an optional free-text note, which may include emoji, about what the user was doing. _(Implementation: Tested; Verification: Not Verified)_

### Notebook Documents

- **PN-DOC-001** [MUST] The application shall support Notebook Documents as entities distinct from Journal Entries. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-002** [MUST] A Notebook Document shall contain an ordered collection of Document Pages. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-003** [MUST] Each Document Page shall have a permanent independent identity. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-004** [MUST] A Document Page shall belong to exactly one parent document at a time. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-005** [MUST] Users shall be able to add, delete, reorder and navigate document pages. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-006** [MUST] Users shall be able to assign independent titles to pages. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-007** [MUST] The application shall provide page thumbnails or an equivalent page-navigation view. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-008** [MUST] Users shall be able to move pages between documents while retaining page identity and references. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-009** [MUST] Users shall be able to link pages to other pages and documents.
- **PN-DOC-010** [MUST] Documents shall support mixed-media content. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-011** [MUST] Documents shall support paginated and infinite-canvas page modes. _(Implementation: In Progress; Verification: Not Verified)_
- **PN-DOC-012** [MUST] Documents shall support independent notebook membership. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-013** [MUST] Deleting a document shall move its owned pages into the corresponding recoverable deletion state. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-014** [MUST] Restoring a document shall restore its owned pages. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DOC-015** [MUST] Document pages shall resolve through permanent page references rather than unstable page positions. _(Implementation: Tested; Verification: Not Verified)_

### Editor, Canvas & Handwriting

- **PN-EDT-001** [MUST] The application shall provide a rich-text editing environment. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-002** [MUST] Rich text shall support headings, paragraphs, lists, checklists, tables and hyperlinks. _(Implementation: In Progress; Verification: Not Verified)_
- **PN-EDT-003** [MUST] The application shall support Markdown import/export interoperability.
- **PN-EDT-004** [MUST] The application shall support paginated content surfaces.
- **PN-EDT-005** [MUST] The application shall support infinite-canvas content surfaces.
- **PN-EDT-006** [MUST] Canvas users shall be able to pan and zoom.
- **PN-EDT-007** [MUST] Content surfaces shall support text, images, drawings and other supported blocks. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-008** [MUST] Users shall be able to move, resize and arrange supported blocks. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-009** [MUST] Canvas objects shall support placement and stacking order. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-010** [MUST] The application shall support vector-based handwriting storage. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-011** [MUST] Handwriting shall retain editable stroke information. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-012** [SHOULD] Stroke data should retain position, pressure, colour, thickness and brush information where supported. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-013** [SHOULD] The application should support layers and eraser operations. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-EDT-014** [SHOULD] Raster previews may be generated from vector handwriting.
- **PN-EDT-015** [MUST] The application shall support stylus input on compatible devices. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-016** [SHOULD] The application should render only visible canvas regions where practical.
- **PN-EDT-017** [MUST] The content data format shall remain independent of the specific editor implementation. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-018** [SHOULD] Users should be able to join blocks on a canvas with connecting lines that stay attached when the blocks are moved.
- **PN-EDT-019** [SHOULD] On small displays, users should be able to read freely arranged content as a single column, in reading order. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-020** [MUST] Users shall be able to add several text boxes to a page, and choose a look for each: lined paper, plain, code or sticky note. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-021** [SHOULD] Users should be able to give a text box an optional name, shown at the top of the box. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-022** [MUST] Users shall be able to draw anywhere on a page, not only inside a box. _(Implementation: Deferred; Verification: Not Verified)_
- **PN-EDT-023** [SHOULD] Users should be able to give a text box one of a few set colours, which tints it in a way that suits its look. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-024** [SHOULD] Users should be able to choose the programming language of a code box, so that its keywords, literals and comments are coloured. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-025** [MUST] Users shall be able to draw in drawing boxes on a page. Making a drawing box larger shall give more room without changing the size of the drawing. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-026** [SHOULD] Only a stylus should draw, unless the user turns on drawing with a finger or mouse. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-027** [SHOULD] Users should be able to undo and redo changes to a drawing. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-028** [SHOULD] Users should be able to draw with a pen or a see-through highlighter, in a set colour or one of their own, in three thicknesses. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EDT-029** [SHOULD] Users should be able to put short text labels in a drawing, which belong to the drawing and move with it. _(Implementation: Tested; Verification: Not Verified)_

### Scrapbook

- **PN-SCR-001** [MUST] Users shall be able to create scrapbook records.
- **PN-SCR-002** [MUST] Scrapbook records shall support photographs and images. _(Implementation: Tested; Verification: Not Verified)_
- **PN-SCR-003** [MUST] Scrapbook records shall support documents, web links and references.
- **PN-SCR-004** [MUST] Users shall be able to record books, places, quotations and inspiration.
- **PN-SCR-005** [SHOULD] Users should be able to maintain wishlists and future-experience lists.
- **PN-SCR-006** [MUST] Scrapbook content shall support links to journal entries, projects and people.
- **PN-SCR-007** [MUST] Users shall be able to organise scrapbook content using notebooks, collections and tags.

### Ideas Laboratory

- **PN-IDM-001** [MUST] Users shall be able to capture ideas independently.
- **PN-IDM-002** [MUST] Ideas shall support free-form descriptions and mixed-media references.
- **PN-IDM-003** [MUST] Ideas shall support lifecycle states: Captured, Exploring, Developing and Implemented.
- **PN-IDM-004** [MUST] Ideas shall support archiving from an active state.
- **PN-IDM-005** [MUST] Ideas shall be convertible into projects or goals without losing their original identity and history.
- **PN-IDM-006** [SHOULD] The application should support brainstorming canvases and mind maps.
- **PN-IDM-007** [MUST] Capturing an idea shall not automatically create a task or project.

### Goals

- **PN-GOA-001** [MUST] Users shall be able to create goals.
- **PN-GOA-002** [MUST] Goals shall support an outcome description.
- **PN-GOA-003** [SHOULD] Goals may have target dates, milestones and sub-goals.
- **PN-GOA-004** [SHOULD] Goals should support measurable targets.
- **PN-GOA-005** [MUST] Goal progress shall support manual updates.
- **PN-GOA-006** [SHOULD] Goal progress should be derivable from associated milestones where configured.

### Activities

- **PN-ACT-001** [MUST] The application shall support a common Activity entity.
- **PN-ACT-002** [MUST] Activities shall support tasks, scheduled events and completed activity logs.
- **PN-ACT-003** [MUST] Activity-specific information shall be stored separately from shared activity fields.
- **PN-ACT-004** [MUST] Activities shall be linkable to goals and projects.
- **PN-ACT-005** [MUST] Activities shall support optional dates and scheduling information.
- **PN-ACT-006** [SHOULD] Activities should support reminders.
- **PN-ACT-007** [MUST] The application shall avoid maintaining separate incompatible task systems for goals and projects.

### Learning Library

- **PN-LRN-001** [MUST] Users shall be able to create learning subjects.
- **PN-LRN-002** [MUST] Subjects shall support topics.
- **PN-LRN-003** [MUST] Topics shall support associated resources and learning records.
- **PN-LRN-004** [MUST] Users shall be able to create learning notes.
- **PN-LRN-005** [MUST] Users shall be able to associate learning sessions with relevant subjects and topics.
- **PN-LRN-006** [MUST] The application shall support revision-status tracking.
- **PN-LRN-007** [MUST] Learning records shall support links to journal entries, projects and documents.
- **PN-LRN-008** [DEFERRED] Quizzes, spaced repetition and mastery scoring are deferred unless introduced in a later release.
- **PN-LRN-009** [TBD] The physical integration between Learning Sessions and Activities shall be finalised during schema design.

### Projects

- **PN-PRJ-001** [MUST] Users shall be able to create projects.
- **PN-PRJ-002** [MUST] Projects shall support names and descriptions.
- **PN-PRJ-003** [MUST] Projects shall support status tracking.
- **PN-PRJ-004** [SHOULD] Projects may have start and end dates.
- **PN-PRJ-005** [MUST] Projects shall be linkable to common Activities.
- **PN-PRJ-006** [MUST] Projects shall be linkable to goals, documents, journal entries, ideas and learning records.
- **PN-PRJ-007** [MUST] Project completion shall support manual status updates.
- **PN-PRJ-008** [SHOULD] Project progress may be calculated from milestones or associated activities.
- **PN-PRJ-009** [MUST] Project records shall provide an overview of associated content rather than duplicate that content.
- **PN-PRJ-010** [MUST] Separate project-specific task entities shall not be introduced.

### People

- **PN-PPL-001** [MUST] The application shall provide a personal phonebook and memory layer.
- **PN-PPL-002** [MUST] A person's name shall be mandatory.
- **PN-PPL-003** [MUST] Phone numbers shall be optional and support multiple labelled values.
- **PN-PPL-004** [MUST] Email addresses shall be optional and support multiple labelled values.
- **PN-PPL-005** [MUST] Addresses shall be optional and support multiple labelled values.
- **PN-PPL-006** [MUST] Organisations and company associations shall be supported.
- **PN-PPL-007** [MUST] Social profile references shall be supported.
- **PN-PPL-008** [SHOULD] People records should support profile photographs.
- **PN-PPL-009** [SHOULD] People records should support relationship context and important dates.
- **PN-PPL-010** [SHOULD] People records should support interaction history and notes.
- **PN-PPL-011** [MUST] Journal entries and documents shall be linkable to people records.
- **PN-PPL-012** [MUST] Memories shall remain ordinary journal entries or documents rather than a separate restrictive memory entity.
- **PN-PPL-013** [MUST] The application shall not introduce full CRM workflows as a requirement.
- **PN-PPL-014** [MUST] Contact data shall receive the same privacy and encryption protection as other personal data.

### Story Studio

- **PN-STY-001** [MUST] The application shall provide a Story Studio for producing curated outputs from private notebook content.
- **PN-STY-002** [MUST] Story Studio shall support newsletter/publication creation.
- **PN-STY-003** [MUST] Story Studio shall support animated video logs.
- **PN-STY-004** [MUST] Story Studio shall support Viewer Parties.
- **PN-STY-005** [MUST] Users shall select the source content used in a publication.
- **PN-STY-006** [MUST] Publications shall be separate approved derivatives of original private content.
- **PN-STY-007** [MUST] Original notebook content shall remain private when a publication is shared.
- **PN-STY-008** [MUST] AI-generated publication content shall require user review and approval.
- **PN-STY-009** [MUST] Publications shall support PDF and image export.
- **PN-STY-010** [SHOULD] Publications should support plain-text and share-sheet-compatible output.
- **PN-STY-011** [SHOULD] Users should be able to select recipients and sharing permissions.
- **PN-STY-012** [MUST] The application shall not publish content autonomously.

### Video Logs

- **PN-VID-001** [MUST] Video logs shall support a presentation-dominant visual style with documentary elements.
- **PN-VID-002** [SHOULD] Video logs should support illustrated journeys from an initial point through milestones to a destination.
- **PN-VID-003** [SHOULD] Video logs should support animated paths, branches and annotations.
- **PN-VID-004** [SHOULD] Video logs should support photographs, diagrams, clips and narration.
- **PN-VID-005** [SHOULD] The editor should provide Journey Canvas and Sequence Editor views over the same underlying story.
- **PN-VID-006** [SHOULD] AI may propose storyboards, themes, timelines, captions and narration.
- **PN-VID-007** [MUST] AI shall not invent personal events or factual milestones.
- **PN-VID-008** [MUST] Users shall review and approve storyboards before rendering.
- **PN-VID-009** [SHOULD] Video logs should retain references to their source notebook records.
- **PN-VID-010** [SHOULD] Local video rendering should be supported.

### Viewer Parties

- **PN-VPT-001** [MUST] Users shall be able to initiate a Viewer Party from an approved publication.
- **PN-VPT-002** [MUST] Hosts shall be able to invite selected participants.
- **PN-VPT-003** [MUST] Viewer Parties shall support shared presentation viewing.
- **PN-VPT-004** [MUST] Hosts shall be able to control shared navigation.
- **PN-VPT-005** [SHOULD] Viewer Parties should support text discussion.
- **PN-VPT-006** [SHOULD] Independent viewing of approved publications should be supported.
- **PN-VPT-007** [MUST] Viewer Party access shall not expose the original notebook database or master encryption key.
- **PN-VPT-008** [MUST] Access revocation shall prevent future authorised access where technically possible.
- **PN-VPT-009** [MUST] The application shall explain that revocation cannot erase previously downloaded or captured content.
- **PN-VPT-010** [TBD] Browser-based access without application installation is a proposed requirement requiring final confirmation.
- **PN-VPT-011** [DEFERRED] Voice and video calls are not required in the initial release.

### Sharing & Privacy

- **PN-SHR-001** [MUST] Sharing shall be explicit and recipient-specific.
- **PN-SHR-002** [MUST] The application shall not provide public profiles.
- **PN-SHR-003** [MUST] The application shall not provide a public social feed.
- **PN-SHR-004** [MUST] The application shall not use followers, likes or engagement scores as a product requirement.
- **PN-SHR-005** [MUST] Sharing shall not be automatically granted based on a person's contact record.
- **PN-SHR-006** [MUST] Sharing shall use a security boundary separate from the private notebook and its encryption keys.
- **PN-SHR-007** [MUST] Users shall be warned when exporting content to external services that the application cannot enforce its own encryption after export.
- **PN-SHR-008** [MUST] Publications containing code shall warn users to check for credentials, tokens and private repository references.

### Local AI Assistant

- **PN-AI-001** [MUST] The assistant shall run inference locally on the user's device.
- **PN-AI-002** [MUST] Personal content shall not be sent to external AI services.
- **PN-AI-003** [MUST] The application shall not silently fall back to cloud inference.
- **PN-AI-004** [MUST] The assistant shall be accessible through a floating interface control.
- **PN-AI-005** [SHOULD] The assistant should open in a compact panel or responsive bottom sheet.
- **PN-AI-006** [MUST] The assistant shall be inactive until explicitly invoked by the user.
- **PN-AI-007** [SHOULD] The assistant should support retrieval across permitted personal content.
- **PN-AI-008** [MUST] The assistant shall support configurable permissions for reading and modifying content.
- **PN-AI-009** [MUST] The assistant shall be read-only by default.
- **PN-AI-010** [MUST] Modifications shall require user approval.
- **PN-AI-011** [MUST] The assistant shall preserve original user writing.
- **PN-AI-012** [SHOULD] The assistant should cite or identify source records used in its responses.
- **PN-AI-013** [SHOULD] The assistant may help with planning, organisation, writing, reflection and learning revision.
- **PN-AI-014** [MUST] The assistant shall not publish content autonomously.
- **PN-AI-015** [MUST] The assistant shall respect access permissions for notebooks and other entities.
- **PN-AI-016** [MUST] Private repositories shall not be accessed without explicit authorisation.
- **PN-AI-017** [DEFERRED] Voice assistant functionality is excluded from the initial release.
- **PN-AI-018** [TBD] Model installation, selection and lifecycle management shall be finalised before implementing local inference.

### Security

- **PN-SEC-001** [MUST] The application shall encrypt private user data at rest. _(Implementation: Tested; Verification: Not Verified)_
- **PN-SEC-002** [MUST] Database encryption shall be supported. _(Implementation: Tested; Verification: Not Verified)_
- **PN-SEC-003** [MUST] Attachments shall be encrypted independently or through an equivalent protected storage mechanism. _(Implementation: Tested; Verification: Not Verified)_
- **PN-SEC-004** [MUST] Backups shall be encrypted. _(Implementation: Tested; Verification: Not Verified)_
- **PN-SEC-005** [MUST] Synchronised data shall remain end-to-end encrypted.
- **PN-SEC-006** [MUST] The synchronisation server shall not possess the keys required to decrypt private content.
- **PN-SEC-007** [MUST] The application shall use established cryptographic libraries and algorithms. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-SEC-008** [MUST] Custom cryptographic algorithms shall not be developed for this application. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-SEC-009** [MUST] Password-derived keys shall use an appropriate password-based key derivation function. _(Implementation: Tested; Verification: Not Verified)_
- **PN-SEC-010** [SHOULD] A randomly generated data-encryption key should be protected by a password-derived key-encryption key.
- **PN-SEC-011** [MUST] The application shall support a master password.
- **PN-SEC-012** [SHOULD] The application should support biometric unlocking through operating-system facilities.
- **PN-SEC-013** [MUST] Biometric information shall not be stored directly by the application.
- **PN-SEC-014** [MUST] Password unlocking shall remain available when biometric unlocking is unavailable.
- **PN-SEC-015** [MUST] The application shall support a secure offline recovery mechanism.
- **PN-SEC-016** [MUST] Recovery material shall be generated using cryptographically secure randomness.
- **PN-SEC-017** [MUST] The application shall communicate the consequences of losing both password and recovery material.
- **PN-SEC-018** [SHOULD] The application should support automatic locking after configurable inactivity.
- **PN-SEC-019** [MUST] Temporary plaintext files and previews shall receive appropriate protection.
- **PN-SEC-020** [MUST] Sensitive information shall not appear in application logs. _(Implementation: Tested; Verification: Not Verified)_
- **PN-SEC-021** [MUST] The application shall support device revocation.
- **PN-SEC-022** [MUST] The security design shall consider stolen locked devices, copied databases, copied attachments and backup compromise.
- **PN-SEC-023** [MUST] The application shall not rely on obscurity as its primary security mechanism.
- **PN-SEC-024** [MUST] The application shall not claim protection against malware operating within an already compromised or unlocked device.
- **PN-SEC-025** [MUST] Security testing shall include device-loss, tampering and storage-related scenarios. _(Implementation: Tested; Verification: Not Verified)_

### Synchronization

- **PN-SYN-001** [MUST] The application shall support offline-first operation.
- **PN-SYN-002** [MUST] The application shall support self-hosted synchronisation.
- **PN-SYN-003** [MUST] Synchronisation shall support multiple registered devices.
- **PN-SYN-004** [MUST] Users shall approve device registration.
- **PN-SYN-005** [MUST] Users shall be able to revoke registered devices.
- **PN-SYN-006** [MUST] The application shall support automatic synchronisation when connectivity is available.
- **PN-SYN-007** [MUST] Users shall be able to initiate manual synchronisation.
- **PN-SYN-008** [MUST] The application shall display synchronisation status.
- **PN-SYN-009** [MUST] Synchronisation shall replicate application changes rather than copying the live SQLite database file. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-SYN-010** [MUST] Synchronisation shall support attachments and associated metadata.
- **PN-SYN-011** [MUST] The application shall detect unresolved concurrent-edit conflicts.
- **PN-SYN-012** [SHOULD] Safe conflicts should be resolved automatically.
- **PN-SYN-013** [MUST] Unresolved conflicts shall be presented for user resolution.
- **PN-SYN-014** [MUST] Interrupted synchronisation shall be recoverable.
- **PN-SYN-015** [SHOULD] Server deployment should support a home computer, NAS and VPS.
- **PN-SYN-016** [SHOULD] Initial server access should be restricted to the local network.
- **PN-SYN-017** [FUTURE] Remote access through VPN or another explicitly approved mechanism may be supported later.
- **PN-SYN-018** [MUST] The application shall not silently expose the synchronisation server to the public internet.
- **PN-SYN-019** [MUST] Sync conflicts shall be handled according to content type and its semantics.
- **PN-SYN-020** [MUST] Synchronisation shall remain separate from backup functionality.

### Data Architecture

- **PN-DAT-001** [MUST] Every persistent independently addressable entity shall have a permanent UUIDv4 identity. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-002** [MUST] Entity identity shall remain stable when content moves between notebooks. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-003** [MUST] The data model shall distinguish user-facing Items from independently addressable subordinate objects.
- **PN-DAT-004** [SHOULD] A central addressable-object registry should be used to validate cross-entity references. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-DAT-005** [MUST] Notebook membership shall be represented separately from content ownership.
- **PN-DAT-006** [MUST] An Item may exist without a notebook. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-007** [MUST] An Item shall have at most one primary notebook.
- **PN-DAT-008** [MUST] Collections shall support many-to-many references to Items. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-009** [MUST] Deleting a notebook shall not delete its content. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-010** [MUST] Deleting a collection shall not delete referenced content. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-011** [MUST] Tags shall support assignment to applicable top-level Items and content blocks. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-012** [MUST] Tags shall support flat and hierarchical organisation. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-013** [MUST] Parent tag inheritance shall not occur implicitly.
- **PN-DAT-014** [MUST] Circular tag hierarchies shall be prevented.
- **PN-DAT-015** [MUST] Custom metadata shall support typed fields.
- **PN-DAT-016** [MUST] Metadata field types shall include text, number, date, checkbox, single-select and multi-select.
- **PN-DAT-017** [MUST] Metadata field definitions shall be scoped to applicable entity types.
- **PN-DAT-018** [MUST] Changes to metadata field types shall use an explicit migration process.
- **PN-DAT-019** [MUST] Attachments shall have independent identities. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-020** [MUST] The original imported attachment shall be preserved. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-021** [MUST] Derivatives such as thumbnails shall be distinguishable from original files.
- **PN-DAT-022** [MUST] A single attachment shall be reusable by multiple content blocks. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-023** [MUST] Removing one attachment reference shall not delete the original if other references exist. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-024** [MUST] Attachment deletion shall check references and support recovery. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-025** [MUST] Content blocks shall have independent permanent identities. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-DAT-026** [MUST] Duplicating a block shall create a new identity.
- **PN-DAT-027** [MUST] Moving a block shall preserve its identity.
- **PN-DAT-028** [MUST] Content surfaces shall be associated with their owning Journal Entry or Document Page. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-029** [MUST] A content surface shall support its selected layout mode.
- **PN-DAT-030** [MUST] Paginated and canvas layouts shall retain their respective ordering and placement information. _(Implementation: Tested; Verification: Not Verified)_
- **PN-DAT-031** [MUST] Relationships shall support predefined and user-defined relationship types.
- **PN-DAT-032** [MUST] Relationship types shall distinguish directional and non-directional semantics.
- **PN-DAT-033** [MUST] Non-directional duplicate relationships shall be prevented.
- **PN-DAT-034** [MUST] Relationship endpoints shall resolve to valid addressable entities.
- **PN-DAT-035** [MUST] AI relationship suggestions shall remain separate until approved by the user.
- **PN-DAT-036** [SHOULD] Permanent deletion may retain minimal tombstone information to preserve reference integrity. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-DAT-037** [MUST] When deleting a notebook, users shall be able to choose which of its entries and documents go to the trash with it, including all or none. Those not chosen shall remain. _(Implementation: Tested; Verification: Not Verified)_

### Revision History & Deletion

- **PN-HIS-001** [MUST] The application shall maintain meaningful content revisions.
- **PN-HIS-002** [MUST] Revisions shall not be generated for every keystroke.
- **PN-HIS-003** [MUST] Working changes shall be persisted frequently independently of revision snapshots. _(Implementation: Tested; Verification: Not Verified)_
- **PN-HIS-004** [SHOULD] Revision history should be retained indefinitely initially.
- **PN-HIS-005** [MUST] Historical revisions shall be immutable.
- **PN-HIS-006** [MUST] Restoring a historical revision shall create a new revision.
- **PN-HIS-007** [MUST] Document revisions shall account for page membership and ordering.
- **PN-HIS-008** [MUST] Linked independent entities shall not create unrelated revisions automatically.
- **PN-HIS-009** [MUST] Content revisions, sync events and security audit events shall remain conceptually separate.
- **PN-HIS-010** [MUST] The application shall support Active, Trashed and Purged lifecycle states. _(Implementation: Tested; Verification: Not Verified)_
- **PN-HIS-011** [MUST] Trash operations shall preserve identities and references. _(Implementation: Tested; Verification: Not Verified)_
- **PN-HIS-012** [MUST] Permanent deletion shall be an explicit user action. _(Implementation: Tested; Verification: Not Verified)_

### Search & Retrieval

- **PN-SRC-001** [MUST] The application shall provide local search.
- **PN-SRC-002** [MUST] Search shall support relevant content types, including journal entries and documents.
- **PN-SRC-003** [SHOULD] Search should support tags and metadata filters.
- **PN-SRC-004** [SHOULD] Search should support content-block-level results where applicable.
- **PN-SRC-005** [MUST] Search indexing shall operate locally.
- **PN-SRC-006** [MUST] Search results shall respect access and deletion states.
- **PN-SRC-007** [SHOULD] AI retrieval should be capable of using permitted local search/indexing sources.

### Export & Backup

- **PN-EXP-001** [MUST] Users shall be able to export text content as Markdown.
- **PN-EXP-002** [MUST] Users shall be able to export structured data as JSON.
- **PN-EXP-003** [SHOULD] Vector drawings should be exportable as SVG where appropriate.
- **PN-EXP-004** [MUST] Original media files shall be included in appropriate exports.
- **PN-EXP-005** [MUST] Exports shall preserve relevant relationships and metadata.
- **PN-EXP-006** [MUST] The application shall support a complete encrypted archive. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EXP-007** [MUST] Complete archives shall include attachments and supported handwriting/canvas data.
- **PN-EXP-008** [MUST] Complete archives shall preserve supported revision history.
- **PN-EXP-009** [MUST] The application shall support archive integrity verification. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EXP-010** [MUST] The application shall support restoration from a complete archive. _(Implementation: Tested; Verification: Not Verified)_
- **PN-EXP-011** [MUST] Basic exported text and structured content shall not depend on proprietary application-only formats.
- **PN-EXP-012** [TBD] Per-notebook and incremental export behaviour requires further specification.

### Git Integration

- **PN-GIT-001** [FUTURE] The application should support registering local Git repositories.
- **PN-GIT-002** [FUTURE] Users should be able to associate repositories with projects.
- **PN-GIT-003** [FUTURE] The application should display repository information and recent commits.
- **PN-GIT-004** [FUTURE] Journal entries should be linkable to commits.
- **PN-GIT-005** [MUST] Git repositories shall remain independently managed from notebook revision history.
- **PN-GIT-006** [MUST] Missing repositories shall not make associated journal entries unusable.
- **PN-GIT-007** [DEFERRED] Source browsing, branch management, commit/push/pull and AI code review are outside the current scope.

### Performance & Resources

- **PN-PER-001** [PROPOSED] The application should remain usable on a device with 4 GB RAM without local AI inference.
- **PN-PER-002** [PROPOSED] Basic journaling should be evaluated on 2 GB RAM devices.
- **PN-PER-003** [SHOULD] Unused feature modules should be unloaded or kept dormant.
- **PN-PER-004** [SHOULD] Inactive screens should release unnecessary resources.
- **PN-PER-005** [MUST] Large documents shall not require loading all content into memory simultaneously. _(Implementation: Implemented; Verification: Not Verified)_
- **PN-PER-006** [SHOULD] Images should use appropriately sized previews and thumbnails. _(Implementation: Tested; Verification: Not Verified)_
- **PN-PER-007** [SHOULD] Full-resolution media should be decoded only when required. _(Implementation: Tested; Verification: Not Verified)_
- **PN-PER-008** [SHOULD] Infinite canvases should render visible regions rather than every object.
- **PN-PER-009** [MUST] Database queries shall support pagination where result sets can become large. _(Implementation: Tested; Verification: Not Verified)_
- **PN-PER-010** [MUST] Search and indexing shall avoid unnecessary full-database materialisation.
- **PN-PER-011** [MUST] Video rendering and local AI inference shall not be permanently loaded into the core application process unless required.
- **PN-PER-012** [PROPOSED] The application should target approximately 40–80 MB idle RAM and 80–150 MB for ordinary journaling on representative devices. _(Implementation: Tested; Verification: Not Verified)_
- **PN-PER-013** [PROPOSED] Normal intensive editing should target approximately 150–250 MB RAM, subject to workload and platform.
- **PN-PER-014** [SHOULD] Installation size should be monitored separately from user data and AI model storage.
- **PN-PER-015** [SHOULD] Performance regression tests should be included in release validation.

### Development & Quality

- **PN-DEV-001** [MUST] The source repository shall be maintained using Git.
- **PN-DEV-002** [BASELINE] GitHub shall be used for source-code hosting.
- **PN-DEV-003** [BASELINE] VS Code shall be supported as the primary development IDE.
- **PN-DEV-004** [BASELINE] Codex should be used as the primary coding agent.
- **PN-DEV-005** [MUST] The application shall be developed incrementally using documented milestones.
- **PN-DEV-006** [MUST] Each significant feature shall include appropriate automated tests.
- **PN-DEV-007** [MUST] Architectural decisions shall be documented.
- **PN-DEV-008** [MUST] Dependencies shall be reviewed and justified.
- **PN-DEV-009** [MUST] Credentials, passwords, tokens and encryption keys shall not be committed to source control.
- **PN-DEV-010** [MUST] Requirements changes shall be reflected in the requirements document.
- **PN-DEV-011** [MUST] Refactoring shall preserve existing requirement traceability.
- **PN-DEV-012** [MUST] Codex shall read relevant project requirements and architecture documentation before implementation.
- **PN-DEV-013** [MUST] Codex shall not invent product requirements when implementation details are missing.
- **PN-DEV-014** [SHOULD] Significant changes should be committed at logical Git checkpoints.
- **PN-DEV-015** [MUST] The application shall build reproducibly for its supported development targets.

## Open decisions

| ID | Decision required | Proposed direction | Status | Resolution |
|---|---|---|---|---|
| PN-TBD-001 | Exact minimum supported OS versions | Decide after platform prototypes | TBD |  |
| PN-TBD-002 | Final Flutter suitability | Benchmark Windows and Android | Accepted (provisional) | Flutter accepted provisionally on 2026-12-12 (ADR-0002). The P1 app is the benchmark: Windows and the owner's Android phone at the end of P1, the DIY tablet's Linux board when it exists. ADR-0002 lists the conditions for rejecting it. iOS is postponed until a Mac is available. |
| PN-TBD-003 | Exact database and encryption implementation | Validate SQLite + SQLCipher | Accepted | SQLite with SQLCipher, through the Dart sqlite3 package (ADR-0003). Accepted by the owner on 2026-12-13. |
| PN-TBD-004 | Exact recovery phrase format and length | Cryptographically random offline recovery phrase | TBD |  |
| PN-TBD-005 | Exact biometric key-protection mechanism | Use platform secure storage | TBD |  |
| PN-TBD-006 | Exact content-block serialization format | Versioned structured representation | TBD |  |
| PN-TBD-007 | Exact vector stroke encoding | Benchmark compact binary representation | Proposed | ADR-0010 proposes strokes as packed 32-bit floats (x, y, pressure) in base64, inside one ink block per drawing box. Waiting for a benchmark and the owner. |
| PN-TBD-008 | Revision snapshot and deduplication mechanism | Content-addressed/incremental storage | TBD |  |
| PN-TBD-009 | Activity and Learning Session physical schema | Validate common Activity integration | TBD |  |
| PN-TBD-010 | Smart collection behaviour | Defer until manual collections are established | TBD |  |
| PN-TBD-011 | Permanent purge and tombstone retention | Define retention policy | Accepted | Decided by the owner on 2026-12-20. Nothing leaves the trash until the owner deletes it forever or empties the trash, each after a question. When something has been in the trash for 3 weeks, the notebooks page suggests emptying it; "Not now" waits another 3 weeks. Deleting forever keeps only a small marker (the id, the kind of thing and when it changed), kept indefinitely for now, so backups and sync don't bring the thing back. |
| PN-TBD-012 | Sync conflict rules by content type | Define before sync implementation | TBD |  |
| PN-TBD-013 | Remote VPS access policy | LAN-only initially; explicit remote-access decision | TBD |  |
| PN-TBD-014 | Backup frequency and retention | Define before production data use | Accepted | Decided on 2026-12-13 (ADR-0008). The user makes each backup by hand, because it needs their password. The app suggests one when the last is more than 7 days old and something has changed since. The user decides which old files to keep. |
| PN-TBD-015 | Device registration limits | Define before multi-device rollout | TBD |  |
| PN-TBD-016 | AI model manager and model selection | In-app local model manager is recommended | TBD |  |
| PN-TBD-017 | AI hardware and storage requirements | Benchmark candidate models | TBD |  |
| PN-TBD-018 | Browser-based Viewer Party access | Confirm before sharing implementation | TBD |  |
| PN-TBD-019 | Incremental and per-notebook exports | Define export contract | TBD |  |
| PN-TBD-020 | Import from third-party notebook applications | Define supported formats | TBD |  |
| PN-TBD-021 | Multiple Git paths across devices | Define during Git integration | TBD |  |
| PN-TBD-022 | Detailed RAM and installation-size budgets | Establish through profiling | TBD |  |

## Acceptance tests

| ID | Scenario | Related requirements | Status |
|---|---|---|---|
| AT-001 | Create multiple independent journal entries on one date. |  | Not Started |
| AT-002 | Create a Notebook Document containing multiple pages. |  | Not Started |
| AT-003 | Move a document between notebooks without changing its identity. |  | Not Started |
| AT-004 | Move a page between documents without breaking references. |  | Not Started |
| AT-005 | Reuse one attachment in multiple content blocks. |  | Not Started |
| AT-006 | Remove one attachment reference while retaining other references. |  | Not Started |
| AT-007 | Delete and restore a document with its pages. |  | Not Started |
| AT-008 | Restore an earlier document revision. |  | Not Started |
| AT-009 | Create concurrent offline edits on two devices and resolve conflicts. |  | Not Started |
| AT-010 | Delete a notebook without deleting its content. |  | Not Started |
| AT-011 | Convert an idea into a project while retaining its identity and history. |  | Not Started |
| AT-012 | Search for a tagged paragraph or content block. |  | Not Started |
| AT-013 | Restore a complete encrypted archive. |  | Not Started |
| AT-014 | Attempt to access a copied database without valid credentials. |  | Not Started |
| AT-015 | Revoke a registered device. |  | Not Started |
| AT-016 | Use the application offline without losing core functionality. |  | Not Started |
| AT-017 | Open a large canvas without loading all its content into rendering memory. |  | Not Started |
| AT-018 | Use the application without an AI model installed. |  | Not Started |
| AT-019 | Share an approved publication without exposing the original private notebook. |  | Not Started |
| AT-020 | Verify that a missing Git repository does not break associated notebook records. |  | Not Started |
