import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import 'shell/app_shell.dart';
import 'theme/app_theme.dart';

/// The whole application: its name, its look and its first screen.
class NotebookApp extends StatelessWidget {
  const NotebookApp({required this.notebooks, super.key});

  final NotebookRepository notebooks;

  @override
  Widget build(BuildContext context) {
    // Follows the device's light or dark setting.
    return MaterialApp(
      title: 'MindScribe',
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      home: AppShell(notebooks: notebooks),
    );
  }
}
