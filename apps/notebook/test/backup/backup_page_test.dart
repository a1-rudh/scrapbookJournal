import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/app.dart';
import 'package:notebook/src/backup/backup_service.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';

import '../test_data.dart';

const _password = 'four words are better';

/// Stands in for the files and the database. The real ones are tested in
/// `backup_service_test.dart` and in `notebook_storage`.
final class _FakeService extends ChangeNotifier implements BackupService {
  late final AppData data;

  bool isReminderDue = false;
  bool isCancelled = false;
  bool canUndo = false;
  BackupProblem? problem;
  bool? saved = true;
  String? usedPassword;
  DateTime? last;

  void _failIfAsked() {
    if (problem case final problem?) throw BackupException(problem);
  }

  @override
  Future<bool?> backUp(String password) async {
    _failIfAsked();
    usedPassword = password;
    if (saved ?? false) last = DateTime.now();
    return saved;
  }

  @override
  Future<bool> choose() async => !isCancelled;

  @override
  Future<BackupContents> check(String password) async {
    if (password != _password) {
      throw const BackupException(BackupProblem.cannotOpen);
    }
    return (entries: 1, notebooks: 2, documents: 0);
  }

  @override
  Future<MergeResult> restore(String password) async {
    _failIfAsked();
    final notebook = Notebook.create(name: 'Phone notebook');
    await data.notebooks.save(notebook);
    await data.journal.save(JournalEntry.create(title: 'From the backup'));
    await data.journal.save(
      JournalEntry.create(title: 'Filed', notebookId: notebook.id),
    );
    canUndo = true;
    return (
      addedEntries: 1,
      updatedEntries: 3,
      addedNotebooks: 0,
      addedDocuments: 0,
    );
  }

  @override
  Future<void> undoRestore() async => canUndo = false;

  @override
  Future<bool> canUndoRestore() async => canUndo;

  @override
  Future<DateTime?> lastBackup() async => last;

  @override
  Future<bool> isDue() async => isReminderDue;

  @override
  Future<void> remindTomorrow() async {
    isReminderDue = false;
    notifyListeners();
  }

  @override
  Future<void> done() async {}
}

void main() {
  late _FakeService service;
  late AppData data;

  setUp(() {
    final memory = emptyData();
    service = _FakeService();
    data = service.data = AppData(
      notebooks: memory.notebooks,
      journal: memory.journal,
      documents: memory.documents,
      tags: memory.tags,
      collections: memory.collections,
      trash: memory.trash,
      pages: memory.pages,
      templates: memory.templates,
      keepsNotes: true,
      backups: service,
    );
  });

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> openPage(WidgetTester tester) async {
    await openApp(tester);
    await tester.tap(find.byTooltip('Backup and restore'));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.enterText(find.widgetWithText(TextField, label), text);
  }

  testWidgets('PN-EXP-006 PN-SEC-017 a backup needs a password, typed twice', (
    tester,
  ) async {
    await openPage(tester);
    expect(find.textContaining('not made a backup'), findsOneWidget);
    await tap(tester, 'Back up now');
    expect(find.textContaining('nobody can open the backup'), findsOneWidget);

    await type(tester, 'Password', 'short');
    await tap(tester, 'Make backup');
    expect(find.text('Use at least 8 characters.'), findsOneWidget);

    await type(tester, 'Password', _password);
    await type(tester, 'Password again', 'four words are bitter');
    await tap(tester, 'Make backup');
    expect(find.text("The passwords don't match."), findsOneWidget);
    expect(service.usedPassword, isNull);

    await type(tester, 'Password again', _password);
    await tap(tester, 'Make backup');
    expect(find.text('Backup made'), findsOneWidget);
    expect(service.usedPassword, _password);
    await tap(tester, 'OK');
    expect(find.textContaining('Last backup: Today'), findsOneWidget);
  });

  testWidgets('a backup that failed or is unchecked is not called complete', (
    tester,
  ) async {
    await openPage(tester);
    Future<void> backUp() async {
      await tap(tester, 'Back up now');
      await type(tester, 'Password', _password);
      await type(tester, 'Password again', _password);
      await tap(tester, 'Make backup');
      expect(find.text('Backup made'), findsNothing);
    }

    service.saved = false;
    await backUp();
    expect(find.text('Backup saved, but not checked'), findsOneWidget);
    await tap(tester, 'OK');

    service.problem = BackupProblem.failed;
    await backUp();
    expect(find.text("That didn't work"), findsOneWidget);
    expect(find.textContaining('notes are unchanged'), findsOneWidget);
    await tap(tester, 'OK');

    // Cancelled while choosing a place.
    service
      ..problem = null
      ..saved = null;
    await backUp();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('PN-EXP-010 a restore asks first, and can be undone', (
    tester,
  ) async {
    await openPage(tester);
    expect(find.text('Undo restore'), findsNothing);
    await tap(tester, 'Choose a backup');
    await type(tester, 'Password', 'wrong');
    await tap(tester, 'Continue');
    expect(find.textContaining('Check the password'), findsOneWidget);

    await type(tester, 'Password', _password);
    await tap(tester, 'Continue');
    expect(find.textContaining('1 entry and 2 notebooks'), findsOneWidget);
    expect(await data.journal.page(limit: 9), isEmpty);

    await tap(tester, 'Add to my notes');
    expect(find.textContaining('1 entry added'), findsOneWidget);
    expect(find.textContaining('3 entries updated'), findsOneWidget);
    await tap(tester, 'OK');
    await tap(tester, 'Undo restore');
    expect(find.text('Restore undone'), findsOneWidget);
    expect(find.text('Undo restore'), findsNothing);
  });

  testWidgets('the open pages show what was restored', (tester) async {
    await openPage(tester);
    await tap(tester, 'Choose a backup');
    await type(tester, 'Password', _password);
    await tap(tester, 'Continue');
    await tap(tester, 'Add to my notes');
    await tap(tester, 'OK');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Phone notebook'), findsOneWidget);
    await tap(tester, 'Phone notebook');
    expect(find.text('Filed'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, 'Journal');
    expect(find.text('From the backup'), findsOneWidget);
  });

  testWidgets('cancelling at any point restores nothing', (tester) async {
    await openPage(tester);
    service.isCancelled = true;
    await tap(tester, 'Choose a backup');
    expect(find.byType(AlertDialog), findsNothing);

    service.isCancelled = false;
    await tap(tester, 'Choose a backup');
    await tap(tester, 'Cancel');

    await tap(tester, 'Choose a backup');
    await type(tester, 'Password', _password);
    await tap(tester, 'Continue');
    await tap(tester, 'Cancel');
    expect(find.byType(AlertDialog), findsNothing);
    expect(await data.journal.page(limit: 9), isEmpty);
  });

  testWidgets('PN-TBD-014 a reminder can be followed or put off', (
    tester,
  ) async {
    service.isReminderDue = true;
    await openApp(tester);
    final reminder = find.textContaining('since your last backup');
    expect(reminder, findsOneWidget);
    await tap(tester, 'Back up');
    expect(find.text('Backup and restore'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, 'Later');
    expect(reminder, findsNothing);
  });

  testWidgets('without a way to keep notes, there is no backup button', (
    tester,
  ) async {
    data = emptyData();
    await openApp(tester);
    expect(find.byTooltip('Backup and restore'), findsNothing);
  });

  testWidgets('notes that will never open can be put aside', (tester) async {
    var isAside = false;
    Widget app(VaultProblem problem) => NotebookApp(
      key: ValueKey(problem),
      open: () async {
        if (!isAside) throw VaultException(problem);
        return data;
      },
      setAside: () async => isAside = true,
    );
    const start = 'Start again with a backup';

    await tester.pumpWidget(app(VaultProblem.tooNew));
    await tester.pumpAndSettle();
    expect(find.text(start), findsNothing);

    await tester.pumpWidget(app(VaultProblem.keyLocked));
    await tester.pumpAndSettle();
    await tap(tester, start);
    await tap(tester, 'Cancel');
    expect(isAside, isFalse);
    await tap(tester, start);
    await tap(tester, 'Start again');
    expect(isAside, isTrue);
    expect(find.text('Your notebooks will appear here'), findsOneWidget);
  });
}
