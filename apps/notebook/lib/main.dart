import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/data/app_data.dart';
import 'src/data/in_memory_journal_repository.dart';
import 'src/data/in_memory_notebook_repository.dart';
import 'src/data/in_memory_tag_repository.dart';

/// The program starts here. [runApp] puts the first widget on the screen.
void main() {
  runApp(
    NotebookApp(
      data: AppData(
        notebooks: InMemoryNotebookRepository(),
        journal: InMemoryJournalRepository(),
        tags: InMemoryTagRepository(),
      ),
    ),
  );
}
