import 'package:material_ui/material_ui.dart';

import 'data/app_data.dart';
import 'shell/app_shell.dart';
import 'theme/app_theme.dart';

/// The whole application: its name, its look and its first screen.
class NotebookApp extends StatelessWidget {
  const NotebookApp({required this.data, super.key});

  final AppData data;

  @override
  Widget build(BuildContext context) {
    // Follows the device's light or dark setting.
    return MaterialApp(
      title: 'MindScribe',
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      home: AppShell(data: data),
    );
  }
}
