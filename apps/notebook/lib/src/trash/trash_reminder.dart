import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/app_data.dart';
import 'trash_messages.dart';

/// A small note on the notebooks page when something has been in the trash
/// for three weeks. The trash is emptied only when the owner says so
/// (PN-TBD-011, owner's choice, 2026-12-20).
class TrashReminder extends StatefulWidget {
  const TrashReminder({required this.data, super.key});

  final AppData data;

  @override
  State<TrashReminder> createState() => _TrashReminderState();
}

class _TrashReminderState extends State<TrashReminder> {
  late final AppLifecycleListener _lifecycle;

  /// How many things are in the trash, or 0 if no reminder is due.
  int _count = 0;

  @override
  void initState() {
    super.initState();
    widget.data.addListener(_load);
    // The app can stay open for days.
    _lifecycle = AppLifecycleListener(onResume: _load);
    unawaited(_load());
  }

  @override
  void dispose() {
    widget.data.removeListener(_load);
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final trash = widget.data.trash;
    final count = await trash.isReminderDue() ? (await trash.list()).length : 0;
    if (mounted && count != _count) setState(() => _count = count);
  }

  Future<void> _empty() async {
    if (await confirmEmptyTrash(context)) await widget.data.emptyTrash();
  }

  @override
  Widget build(BuildContext context) {
    if (_count == 0) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final buttonStyle = TextButton.styleFrom(
      foregroundColor: colors.onTertiaryContainer,
    );
    return Material(
      color: colors.tertiaryContainer,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'You have $_count ${_count == 1 ? 'thing' : 'things'} in the '
                'trash.',
                style: TextStyle(color: colors.onTertiaryContainer),
              ),
            ),
            Wrap(
              children: [
                TextButton(
                  style: buttonStyle,
                  onPressed: widget.data.remindAboutTrashLater,
                  child: const Text('Not now'),
                ),
                TextButton(
                  style: buttonStyle,
                  onPressed: _empty,
                  child: const Text('Empty trash'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
