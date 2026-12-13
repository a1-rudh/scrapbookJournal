import 'package:material_ui/material_ui.dart';

import 'capture/quick_capture.dart';
import 'data/app_data.dart';
import 'shell/app_shell.dart';
import 'shell/cannot_open_page.dart';
import 'theme/app_theme.dart';

/// The whole application: its name, its look and its first screen.
class NotebookApp extends StatefulWidget {
  const NotebookApp({required this.open, super.key});

  /// Opens the user's notes. Called when the app starts, and again if the
  /// user asks to retry.
  final Future<AppData> Function() open;

  @override
  State<NotebookApp> createState() => _NotebookAppState();
}

class _NotebookAppState extends State<NotebookApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late Future<AppData> _opening = widget.open();

  void _retry() => setState(() {
    _opening = widget.open();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _opening,
    builder: (_, notes) {
      final data = notes.data;
      // Follows the device's light or dark setting.
      return MaterialApp(
        title: 'MindScribe',
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        navigatorKey: _navigatorKey,
        builder: (_, child) => data == null
            ? child!
            : QuickCaptureShortcut(
                data: data,
                navigatorKey: _navigatorKey,
                child: child!,
              ),
        home: notes.connectionState != ConnectionState.done
            // Opening takes a few hundredths of a second, so a progress sign
            // would only flicker.
            ? const Scaffold()
            : data == null
            ? CannotOpenPage(error: notes.error, onRetry: _retry)
            : AppShell(data: data),
      );
    },
  );
}
