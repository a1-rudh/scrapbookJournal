import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../backup/backup_page.dart';
import '../backup/backup_reminder.dart';
import '../capture/quick_capture.dart';
import '../dashboard/dashboard_page.dart';
import '../data/app_data.dart';
import '../journal/journal_page.dart';
import 'not_saved_notice.dart';

/// The frame around every main page: the title, the notice and the
/// navigation.
///
/// Wide windows get a rail down the side and narrow ones, such as phones, a
/// bar along the bottom (PN-PLT-008).
class AppShell extends StatefulWidget {
  const AppShell({required this.data, super.key});

  final AppData data;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _railFromWidth = 600.0;
  static const _wideRailFromWidth = 1000.0;

  static const _destinations = [
    (
      label: 'Notebooks',
      icon: Icons.auto_stories_outlined,
      selectedIcon: Icons.auto_stories,
    ),
    (
      label: 'Journal',
      icon: Icons.edit_note_outlined,
      selectedIcon: Icons.edit_note,
    ),
  ];

  int _selected = 0;

  void _select(int index) => setState(() => _selected = index);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final hasRail = width >= _railFromWidth;
    final isRailWide = width >= _wideRailFromWidth;
    final backups = widget.data.backups;

    // IndexedStack keeps both pages alive, so switching doesn't lose your
    // place.
    final page = IndexedStack(
      index: _selected,
      children: [
        DashboardPage(data: widget.data, onSeeJournal: () => _select(1)),
        JournalPage(data: widget.data),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('MindScribe'),
        actions: [
          if (backups != null)
            IconButton(
              onPressed: () => BackupPage.open(context, widget.data, backups),
              tooltip: 'Backup and restore',
              icon: const Icon(Icons.settings_backup_restore),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (!widget.data.keepsNotes) const NotSavedNotice(),
            // Only with the notebooks, so that it doesn't get in the way of
            // writing.
            if (backups != null && _selected == 0)
              BackupReminder(data: widget.data, backups: backups),
            Expanded(
              child: hasRail
                  ? Row(
                      children: [
                        NavigationRail(
                          extended: isRailWide,
                          minExtendedWidth: 200,
                          labelType: isRailWide
                              ? NavigationRailLabelType.none
                              : NavigationRailLabelType.all,
                          selectedIndex: _selected,
                          onDestinationSelected: _select,
                          destinations: [
                            for (final d in _destinations)
                              NavigationRailDestination(
                                icon: Icon(d.icon),
                                selectedIcon: Icon(d.selectedIcon),
                                label: Text(d.label),
                              ),
                          ],
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: page),
                      ],
                    )
                  : page,
            ),
          ],
        ),
      ),
      floatingActionButton: _captureButton(withLabel: hasRail),
      bottomNavigationBar: hasRail
          ? null
          : NavigationBar(
              selectedIndex: _selected,
              onDestinationSelected: _select,
              destinations: [
                for (final d in _destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
              ],
            ),
    );
  }

  /// Phones get a small round button, so that it covers less of the page.
  Widget _captureButton({required bool withLabel}) {
    const icon = Icon(Icons.bolt);
    const label = 'Quick capture';
    void capture() => unawaited(openQuickCapture(context, widget.data));
    return withLabel
        ? FloatingActionButton.extended(
            onPressed: capture,
            tooltip: '$label (Ctrl+N)',
            icon: icon,
            label: const Text(label),
          )
        : FloatingActionButton(onPressed: capture, tooltip: label, child: icon);
  }
}
