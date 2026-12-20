import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/app_data.dart';
import 'backup_page.dart';
import 'backup_service.dart';

/// A small note above the notebooks when the last backup is more than a week
/// old and something has changed since (owner's choice, 2026-12-13).
class BackupReminder extends StatefulWidget {
  const BackupReminder({required this.data, required this.backups, super.key});

  final AppData data;
  final BackupService backups;

  @override
  State<BackupReminder> createState() => _BackupReminderState();
}

class _BackupReminderState extends State<BackupReminder> {
  late final _changes = Listenable.merge([widget.data, widget.backups]);
  late final AppLifecycleListener _lifecycle;
  bool _isDue = false;

  @override
  void initState() {
    super.initState();
    _changes.addListener(_load);
    // The app can stay open for days.
    _lifecycle = AppLifecycleListener(onResume: _load);
    unawaited(_load());
  }

  @override
  void dispose() {
    _changes.removeListener(_load);
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final isDue = await widget.backups.isDue();
    if (mounted && isDue != _isDue) setState(() => _isDue = isDue);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isDue) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final buttonStyle = TextButton.styleFrom(
      foregroundColor: colors.onTertiaryContainer,
    );
    return Container(
      width: double.infinity,
      color: colors.tertiaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'It has been a while since your last backup.',
              style: TextStyle(color: colors.onTertiaryContainer),
            ),
          ),
          Wrap(
            children: [
              TextButton(
                style: buttonStyle,
                onPressed: widget.backups.remindTomorrow,
                child: const Text('Later'),
              ),
              TextButton(
                style: buttonStyle,
                onPressed: () =>
                    BackupPage.open(context, widget.data, widget.backups),
                child: const Text('Back up'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
