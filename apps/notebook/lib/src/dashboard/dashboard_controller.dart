import 'package:flutter/foundation.dart';
import 'package:notebook_core/notebook_core.dart';

/// Does the dashboard's work: changes notebooks, saves them, and tells the
/// page to redraw.
class DashboardController extends ChangeNotifier {
  DashboardController(this._notebooks);

  final NotebookRepository _notebooks;

  List<Notebook> _active = const [];
  List<Notebook> _archived = const [];
  bool _isDisposed = false;

  /// The notebooks on the dashboard, pinned ones first.
  List<Notebook> get active => _active;

  List<Notebook> get archived => _archived;

  Future<void> load() async {
    final active = await _notebooks.list();
    final archived = await _notebooks.list(archived: true);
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

  Future<void> _save(Notebook notebook) async {
    await _notebooks.save(notebook);
    await load();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
