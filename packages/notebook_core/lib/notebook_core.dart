/// Domain model and rules for MindScribe.
///
/// Pure Dart: no Flutter, no `dart:io` and no database code, so it runs the
/// same on every platform and in plain `dart test` (PN-PLT-007, PN-EDT-017,
/// ADR-0006).
library;

export 'src/collection/collection.dart';
export 'src/collection/collection_repository.dart';
export 'src/document/document.dart';
export 'src/document/document_page.dart';
export 'src/document/document_repository.dart';
export 'src/identity/entity_id.dart';
export 'src/journal/journal_date.dart';
export 'src/journal/journal_entry.dart';
export 'src/journal/journal_repository.dart';
export 'src/journal/mood.dart';
export 'src/notebook/notebook.dart';
export 'src/notebook/notebook_repository.dart';
export 'src/page/code_highlight.dart';
export 'src/page/cover.dart';
export 'src/page/drawing.dart';
export 'src/page/page_layout.dart';
export 'src/page/page_repository.dart';
export 'src/page/picture.dart';
export 'src/page/placement.dart';
export 'src/page/text_box.dart';
export 'src/page/text_format.dart';
export 'src/tag/tag.dart';
export 'src/tag/tag_repository.dart';
export 'src/template/built_in_templates.dart';
export 'src/template/entry_template.dart';
export 'src/template/own_template.dart';
export 'src/template/page_template.dart';
export 'src/template/template_repository.dart';
export 'src/trash/trash_repository.dart';
