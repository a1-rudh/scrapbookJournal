import 'package:material_ui/material_ui.dart';

/// The whole application: its name, its colours and its first screen.
class NotebookApp extends StatelessWidget {
  const NotebookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Personal Notebook',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 154, 179, 43),
        ),
      ),
      home: const _WelcomeScreen(),
    );
  }
}

/// A placeholder until the dashboard exists.
class _WelcomeScreen extends StatelessWidget {
  const _WelcomeScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Personal Notebook')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Your notebooks will appear here',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Icon(
              Icons.post_add_outlined,
              size: 150,
              color: theme.colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}
