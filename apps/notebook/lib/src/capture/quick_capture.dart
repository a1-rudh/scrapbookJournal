import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../journal/post_it.dart';
import '../shell/confirm_leaving.dart';
import '../shell/save_shortcut.dart';

const _captureKeys = SingleActivator(
  LogicalKeyboardKey.keyN,
  control: true,
  includeRepeats: false,
);

/// Opens a small box for writing something down straight away. It becomes a
/// journal entry dated today, in no notebook (PN-UI-010, PN-UI-011).
Future<void> openQuickCapture(BuildContext context, AppData data) async {
  final messenger = ScaffoldMessenger.of(context);
  final entry = await showDialog<JournalEntry>(
    context: context,
    builder: (_) => _QuickCaptureDialog(data: data),
  );
  if (entry == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('Saved as ${postItName(entry)}')));
}

/// Opens quick capture from anywhere in the app with Ctrl+N (PN-GEN-010).
class QuickCaptureShortcut extends StatelessWidget {
  const QuickCaptureShortcut({
    required this.data,
    required this.navigatorKey,
    required this.child,
    super.key,
  });

  final AppData data;

  /// This widget sits above the navigator, so that it covers every page. The
  /// key lets it open the box on top of them.
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      _captureKeys: () {
        final context = navigatorKey.currentContext;
        if (context != null) unawaited(openQuickCapture(context, data));
      },
    },
    child: child,
  );
}

class _QuickCaptureDialog extends StatefulWidget {
  const _QuickCaptureDialog({required this.data});

  final AppData data;

  @override
  State<_QuickCaptureDialog> createState() => _QuickCaptureDialogState();
}

class _QuickCaptureDialogState extends State<_QuickCaptureDialog> {
  final _text = TextEditingController();
  bool _isSaving = false;
  bool _hasFailed = false;

  late final AppLifecycleListener _lifecycle;

  bool get _isBlank => _text.text.trim().isEmpty;

  @override
  void initState() {
    super.initState();
    // Keep the writing if the app is closed, or goes to the background on a
    // phone, where it can be closed at any moment.
    _lifecycle = AppLifecycleListener(
      onPause: () => unawaited(_save()),
      onExitRequested: () async {
        await _save();
        return AppExitResponse.exit;
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving || _isBlank) return;
    _isSaving = true;
    try {
      final entry = await widget.data.capture(_text.text.trim());
      if (mounted) Navigator.pop(context, entry);
    } on Exception {
      // The writing is still in the box, so the user can try again.
      if (mounted) setState(() => _hasFailed = true);
    }
    _isSaving = false;
  }

  Future<void> _leave() async {
    if (await confirmLeaving(context) && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      // Stops Ctrl+N from opening a second box on top of this one.
      _captureKeys: () {},
    },
    child: SaveShortcut(
      onSave: _save,
      child: ListenableBuilder(
        listenable: _text,
        builder: (context, _) => PopScope<JournalEntry>(
          canPop: _isBlank,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_leave());
          },
          child: AlertDialog(
            title: const Text('Quick capture'),
            scrollable: true,
            content: SizedBox(
              width: 480,
              child: TextField(
                controller: _text,
                autofocus: true,
                minLines: 5,
                maxLines: 10,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: "What's on your mind?",
                  helperText:
                      "Goes into today's journal. "
                      'You can put it in a notebook later.'
                      '${SaveShortcut.isWorthShowing(context) ? '\nCtrl+Enter saves it.' : ''}',
                  helperMaxLines: 4,
                  errorText: _hasFailed ? "Couldn't save. Try again." : null,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.maybePop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: _isBlank ? null : _save,
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
