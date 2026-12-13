import 'package:flutter/foundation.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';

/// Does the dashboard's work: changes notebooks, saves them, and tells the
/// page to redraw. Loads the notebooks again whenever data changes, for
/// example after a restore.
class DashboardController extends ChangeNotifier {
  DashboardController(this._data) {
    _data.addListener(load);
  }

  final AppData _data;

  List<Notebook> _active = const [];
  List<Notebook> _archived = const [];
  bool _isDisposed = false;

  /// The notebooks on the dashboard, pinned ones first.
  List<Notebook> get active => _active;

  List<Notebook> get archived => _archived;

  Future<void> load() async {
    final active = await _data.notebooks.list();
    final archived = await _data.notebooks.list(archived: true);
    if (_isDisposed) return;
    _active = active;
    _archived = archived;
    notifyListeners();
  }

  Future<void> create(String name) => _save(Notebook.create(name: name));

  Future<void> rename(Notebook notebook, String name) =>
      _save(notebook.rename(name));

  Future<void> togglePin(Notebook notebook) =>
      _save(notebook.isPinned ? notebook.unpin() : notebook.pin());

  Future<void> archive(Notebook notebook) => _save(notebook.archive());

  Future<void> restore(Notebook notebook) => _save(notebook.restore());

  Future<void> _save(Notebook notebook) => _data.saveNotebook(notebook);

  @override
  void dispose() {
    _isDisposed = true;
    _data.removeListener(load);
    super.dispose();
  }
}
