import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/data/in_memory_notebook_repository.dart';

/// The program starts here. [runApp] puts the first widget on the screen.
void main() {
  runApp(NotebookApp(notebooks: InMemoryNotebookRepository()));
}
