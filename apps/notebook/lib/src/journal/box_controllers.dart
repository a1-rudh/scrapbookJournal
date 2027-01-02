import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../writing/writing_controller.dart';
import 'page_draft.dart';

/// The writing in each text box on a page while it is written, by the box's id.
/// Typing in one updates the draft's layout.
class BoxControllers {
  BoxControllers(this._draft);

  final PageDraft _draft;
  final _all = <EntityId, WritingController>{};

  /// The controller for [box], made the first time it is asked for.
  WritingController of(TextBox box) => _all.putIfAbsent(box.id, () {
    final controller = WritingController(text: box.text, format: box.format)
      ..writingIn = _draft.writingIn;
    controller.addListener(() {
      if (_draft.isDisposed) return;
      final layout = _draft.layout;
      final now = layout.boxes.where((b) => b.id == box.id).firstOrNull;
      if (now == null) return;
      final (text, format) = (controller.text, controller.format);
      if (now.text != text || now.format != format) {
        _draft.layout = layout.updateBox(now.withText(text, format));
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
