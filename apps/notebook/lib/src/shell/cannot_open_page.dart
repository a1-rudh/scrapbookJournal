import 'package:material_ui/material_ui.dart';
import 'package:notebook_storage/notebook_storage.dart';

/// Shown instead of the app when the saved notes can't be opened.
class CannotOpenPage extends StatelessWidget {
  const CannotOpenPage({
    required this.error,
    required this.onRetry,
    this.onStartAgain,
    super.key,
  });

  final Object? error;
  final VoidCallback onRetry;

  /// Puts the notes aside and opens the app without them.
  final VoidCallback? onStartAgain;

  /// Starting again only helps if these notes will never open.
  bool get _canStartAgain {
    final error = this.error;
    return onStartAgain != null &&
        error is VaultException &&
        switch (error.problem) {
          VaultProblem.keyMissing ||
          VaultProblem.keyLocked ||
          VaultProblem.unreadable => true,
          VaultProblem.tooNew || VaultProblem.noEncryption => false,
        };
  }

  Future<void> _askToStartAgain(BuildContext context) async {
    final start = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start again with a backup?'),
        scrollable: true,
        content: const Text(
          'MindScribe will open empty, and you can then restore a backup. The '
          "notes that can't be opened are put aside on this device, not "
          'deleted.\n\n'
          'Try restarting the device first. Sometimes that is enough.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Start again'),
          ),
        ],
      ),
    );
    if (start ?? false) onStartAgain!();
  }

  String get _reason {
    final error = this.error;
    return switch (error is VaultException ? error.problem : null) {
      VaultProblem.keyMissing =>
        'The key that unlocks your notes is missing from this device.',
      VaultProblem.keyLocked =>
        'This device refused to unlock your notes. This can happen if they '
            'were copied from another device or account.',
      VaultProblem.unreadable =>
        'The file with your notes is damaged, or it belongs to another key.',
      VaultProblem.tooNew =>
        'A newer version of MindScribe saved these notes. '
            'Please update MindScribe.',
      VaultProblem.noEncryption =>
        'This copy of MindScribe is missing its encryption. '
            'Please install it again.',
      null => 'Something went wrong while reading them.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    "Your notes can't be opened",
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$_reason\n\nMindScribe has not changed or deleted '
                    'anything.',
                    style: theme.textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
                  if (_canStartAgain) ...[
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => _askToStartAgain(context),
                      child: const Text('Start again with a backup'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
