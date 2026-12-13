import 'package:material_ui/material_ui.dart';

import 'capture/quick_capture.dart';
import 'data/app_data.dart';
import 'shell/app_shell.dart';
import 'theme/app_theme.dart';

/// The whole application: its name, its look and its first screen.
class NotebookApp extends StatefulWidget {
  const NotebookApp({required this.data, super.key});

  final AppData data;

  @override
  State<NotebookApp> createState() => _NotebookAppState();
}

class _NotebookAppState extends State<NotebookApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    // Follows the device's light or dark setting.
    return MaterialApp(
      title: 'MindScribe',
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      navigatorKey: _navigatorKey,
      builder: (_, child) => QuickCaptureShortcut(
        data: widget.data,
        navigatorKey: _navigatorKey,
        child: child!,
      ),
      home: AppShell(data: widget.data),
    );
  }
}
