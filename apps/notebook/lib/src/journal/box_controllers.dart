import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import 'code_text_controller.dart';
import 'entry_draft.dart';

/// The text of each text box on a page while it is written, by the box's id.
/// Typing in one updates the draft's layout.
class BoxControllers {
  BoxControllers(this._draft);

  final EntryDraft _draft;
  final _all = <EntityId, CodeTextController>{};

  /// The controller for [box], made the first time it is asked for.
  CodeTextController of(TextBox box) => _all.putIfAbsent(box.id, () {
    final controller = CodeTextController(text: box.text);
    controller.addListener(() {
      if (_draft.isDisposed) return;
      final layout = _draft.layout;
      final now = layout.boxes.where((b) => b.id == box.id).firstOrNull;
      if (now != null && now.text != controller.text) {
        _draft.layout = layout.updateBox(now.withText(controller.text));
      }
    });
    return controller;
  });

  /// Lets go of the controllers of boxes no longer on the page. Their text
  /// fields go away with this frame, so they are disposed after it.
  void keepOnly(Set<EntityId> ids) {
    final gone = [
      for (final id in _all.keys)
        if (!ids.contains(id)) id,
    ];
    for (final id in gone) {
      final controller = _all.remove(id)!;
      WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    }
  }

  void dispose() {
    for (final controller in _all.values) {
      controller.dispose();
    }
    _all.clear();
  }
}
