import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';

import '../data/app_data.dart';
import '../journal/date_text.dart';
import 'backup_service.dart';
import 'password_dialog.dart';

/// Where the user makes a backup or restores one (PN-EXP-006, PN-EXP-010).
class BackupPage extends StatefulWidget {
  const BackupPage({required this.data, required this.backups, super.key});

  final AppData data;
  final BackupService backups;

  static Future<void> open(
    BuildContext context,
    AppData data,
    BackupService backups,
  ) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => BackupPage(data: data, backups: backups),
    ),
  );

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  BackupService get _backups => widget.backups;

  DateTime? _lastBackup;
  bool _canUndo = false;

  /// What is going on, while the user has to wait.
  String? _busy;

  @override
  void initState() {
    super.initState();
    // Undo goes away as soon as something is written.
    widget.data.addListener(_load);
    unawaited(_load());
  }

  @override
  void dispose() {
    widget.data.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final last = await _backups.lastBackup();
    final canUndo = await _backups.canUndoRestore();
    if (!mounted) return;
    setState(() {
      _lastBackup = last;
      _canUndo = canUndo;
    });
  }

  /// Does [action] while the page says [message], and explains if it fails.
  Future<void> _run(String message, Future<void> Function() action) async {
    if (_busy != null) return;
    setState(() => _busy = message);
    String? problem;
    try {
      await action();
    } on Object catch (error) {
      problem = _explain(error);
    }
    if (!mounted) return;
    setState(() => _busy = null);
    await _load();
    if (problem != null && mounted) {
      await _tell("That didn't work", '$problem\n\nYour notes are unchanged.');
    }
  }

  static String _explain(Object error) =>
      switch (error is BackupException ? error.problem : null) {
        BackupProblem.cannotOpen =>
          "That didn't open it. Check the password, and that this is a "
              'MindScribe backup.',
        BackupProblem.damaged =>
          'The password is right, but the backup is damaged. '
              'Try another copy of it.',
        BackupProblem.tooNew =>
          'A newer version of MindScribe made this backup. '
              'Please update MindScribe first.',
        BackupProblem.failed || null =>
          'Something went wrong. Check that there is enough space, then '
              'try again.',
      };

  Future<void> _tell(String title, String message) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      scrollable: true,
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  Future<void> _backUp() async {
    final password = await askForNewPassword(context);
    if (password == null || !mounted) return;
    bool? isChecked;
    await _run('Making your backup', () async {
      isChecked = await _backups.backUp(password);
    });
    if (!mounted || isChecked == null) return;
    await (isChecked!
        ? _tell(
            'Backup made',
            'MindScribe has checked the file, and it is complete. Keep a copy '
                'somewhere other than this device, and remember your password.',
          )
        : _tell(
            'Backup saved, but not checked',
            "MindScribe couldn't read the file back, perhaps because it is "
                'still uploading. To check it, choose it under Restore a '
                'backup a little later. You can stop before anything is added.',
          ));
  }

  Future<void> _restore() async {
    var isChosen = false;
    await _run('Opening your backup', () async {
      isChosen = await _backups.choose();
    });
    if (isChosen && mounted) await _restoreChosen();
    await _backups.done();
  }

  Future<void> _restoreChosen() async {
    late BackupContents contents;
    final password = await askForPassword(
      context,
      onSubmit: (password) async {
        try {
          contents = await _backups.check(password);
          return null;
        } on BackupException catch (error) {
          return _explain(error);
        }
      },
    );
    if (password == null || !mounted) return;
    if (!await _confirm(contents) || !mounted) return;
    MergeResult? result;
    await _run('Restoring your backup', () async {
      result = await _backups.restore(password);
      widget.data.reload();
    });
    if (mounted && result != null) {
      await _tell('Backup restored', _summary(result!));
    }
  }

  Future<bool> _confirm(BackupContents contents) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Add this backup to your notes?'),
          scrollable: true,
          content: Text(
            'The backup is complete. It holds '
            '${_count(contents.entries, 'entry', 'entries')}'
            '${contents.documents == 0 ? '' : ', ${_count(contents.documents, 'document', 'documents')}'}'
            ' and ${_count(contents.notebooks, 'notebook', 'notebooks')}.\n\n'
            'Everything on this device stays. If an entry or a page is in '
            'both, the one changed last is kept.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add to my notes'),
            ),
          ],
        ),
      ) ??
      false;

  static String _summary(MergeResult result) {
    final parts = [
      if (result.addedEntries > 0)
        '${_count(result.addedEntries, 'entry', 'entries')} added',
      if (result.updatedEntries > 0)
        '${_count(result.updatedEntries, 'entry', 'entries')} updated',
      if (result.addedNotebooks > 0)
        '${_count(result.addedNotebooks, 'notebook', 'notebooks')} added',
      if (result.addedDocuments > 0)
        '${_count(result.addedDocuments, 'document', 'documents')} added',
    ];
    return parts.isEmpty
        ? 'Your notes already had every entry in this backup.'
        : '${parts.join('\n')}\n\n'
              'You can undo this here until you write something new.';
  }

  static String _count(int count, String one, String many) =>
      '$count ${count == 1 ? one : many}';

  Future<void> _undo() => _run('Undoing the restore', () async {
    await _backups.undoRestore();
    widget.data.reload();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Restore undone')));
  });

  String _lastBackupText(BuildContext context) {
    final last = _lastBackup?.toLocal();
    if (last == null) return 'You have not made a backup on this device yet.';
    final day = dateText(context, JournalDate.fromDateTime(last));
    final time = TimeOfDay.fromDateTime(last).format(context);
    return 'Last backup: $day, $time';
  }

  @override
  Widget build(BuildContext context) {
    final busy = _busy;
    return PopScope(
      canPop: busy == null,
      child: Scaffold(
        appBar: AppBar(title: const Text('Backup and restore')),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              if (busy != null) LinearProgressIndicator(semanticsLabel: busy),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: Column(children: _sections(context)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context) {
    final isFree = _busy == null;
    return [
      _Section(
        icon: Icons.save_alt,
        title: 'Make a backup',
        text:
            'Puts all your notes in one file, locked with a password you '
            'choose. Save it on a USB stick or an online drive, so that you '
            'still have it if something happens to this device.\n\n'
            '${_lastBackupText(context)}',
        button: FilledButton(
          onPressed: isFree ? _backUp : null,
          child: const Text('Back up now'),
        ),
      ),
      _Section(
        icon: Icons.settings_backup_restore,
        title: 'Restore a backup',
        text:
            'Adds the notes in a backup to the ones on this device. Nothing '
            'here is removed. You can also use this to bring notes over from '
            'another device.',
        button: OutlinedButton(
          onPressed: isFree ? _restore : null,
          child: const Text('Choose a backup'),
        ),
      ),
      if (_canUndo)
        _Section(
          icon: Icons.undo,
          title: 'Undo the last restore',
          text:
              'Puts your notes back as they were before it. You can do this '
              'until you write something new.',
          button: OutlinedButton(
            onPressed: isFree ? _undo : null,
            child: const Text('Undo restore'),
          ),
        ),
    ];
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.text,
    required this.button,
  });

  final IconData icon;
  final String title;
  final String text;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      color: colors.surfaceContainerLowest,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colors.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 12),
            Text(text, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            button,
          ],
        ),
      ),
    );
  }
}
