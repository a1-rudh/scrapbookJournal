import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/data/in_memory_journal_repository.dart';
import 'package:notebook/src/data/in_memory_notebook_repository.dart';
import 'package:notebook/src/data/in_memory_tag_repository.dart';

/// Empty storage for a test.
AppData emptyData() => AppData(
  notebooks: InMemoryNotebookRepository(),
  journal: InMemoryJournalRepository(),
  tags: InMemoryTagRepository(),
);
