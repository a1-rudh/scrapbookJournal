import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/data/open_data.dart';

/// The program starts here. [runApp] puts the first widget on the screen.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NotebookApp(open: openData, setAside: setNotesAside));
}
