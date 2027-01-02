import 'dart:io';
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/app.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/data/open_data.dart';
import 'package:notebook/src/journal/entry_card.dart';
import 'package:notebook/src/vault/device_locks.dart';
import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';

/// Measures ordinary journaling for ADR-0002 and PN-PER-012.
///
/// It runs the real app with made-up entries, then scrolls through all of
/// them and opens, edits and saves some, over and over. Build it in release
/// mode:
///
///     flutter build windows --release -t benchmark/journaling.dart
///     flutter build apk --release -t benchmark/journaling.dart
///
/// Results go to the log, and to a file if its path is given as an argument.
/// They hold only numbers, never entries (PN-SEC-020). Build the app again
/// without `-t` afterwards.
const _entryCount = int.fromEnvironment('SEED_ENTRIES', defaultValue: 1000);
const _rounds = int.fromEnvironment('ROUNDS', defaultValue: 8);
const _opensPerRound = 10;

/// Keep the entries in memory instead of the encrypted database, as in P1.
const _inMemory = bool.fromEnvironment('IN_MEMORY');

/// How long to sit still where memory is read from outside the app.
const _pause = Duration(seconds: 8);

File? _results;

/// Holds the encrypted database while the benchmark runs. It is deleted
/// afterwards, and is never the user's notes folder.
Directory? _folder;

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (args.isNotEmpty) _results = File(args.first)..writeAsStringSync('');
  try {
    final data = await _openData();
    final watch = Stopwatch()..start();
    await _addEntries(data);
    _report(
      'storage ${_inMemory ? 'memory' : 'database'}, '
      'added $_entryCount entries in ${watch.elapsedMilliseconds} ms',
    );
    runApp(NotebookApp(open: () async => data));
    await _run(LiveWidgetController(WidgetsBinding.instance));
  } on Object catch (error) {
    // Only made-up entries can be in this message.
    _report('FAILED $error');
  } finally {
    if (_folder case final folder? when await folder.exists()) {
      await folder.delete(recursive: true);
    }
  }
}

Future<AppData> _openData() async {
  if (_inMemory) return memoryData();
  final folder = _folder = Directory(
    '${(await appFolder()).path}/journaling_benchmark',
  );
  if (await folder.exists()) await folder.delete(recursive: true);
  final vault = await Vault.open(folder, deviceLock()!);
  return AppData(
    notebooks: SqlNotebookRepository(vault.database),
    journal: SqlJournalRepository(vault.database),
    documents: SqlDocumentRepository(vault.database),
    tags: SqlTagRepository(vault.database),
    collections: SqlCollectionRepository(vault.database),
    trash: SqlTrashRepository(vault.database),
    pages: SqlPageRepository(vault.database),
    templates: SqlTemplateRepository(vault.database),
    keepsNotes: true,
  );
}

/// Four entries a day, from one line to about 300 words.
Future<void> _addEntries(AppData data) async {
  const sentence = 'The morning was quiet and the coffee was strong. ';
  final tags = ['life', 'work', 'travel'].map(Tag.create).toList();
  final today = DateTime.now();
  for (var i = 0; i < _entryCount; i++) {
    final day = DateTime(today.year, today.month, today.day - i ~/ 4);
    await data.saveEntry(
      JournalEntry.create(
            title: i.isEven ? 'Entry number $i' : '',
            text: sentence * (1 + (i * 7) % 35),
            date: JournalDate.fromDateTime(day),
            now: day.add(Duration(hours: 8 + i % 4)),
            postItNumber: i % 5 == 0 ? i ~/ 5 + 1 : null,
          )
          .edit(upTo: i % 3 == 0 ? '☕ coffee' : '')
          .withMood(Mood.values[i % Mood.values.length])
          .withTags([tags[i % tags.length].id]),
      tags: i == 0 ? tags : const [],
    );
  }
}

Future<void> _run(LiveWidgetController app) async {
  final frames = <FrameTiming>[];
  SchedulerBinding.instance.addTimingsCallback(frames.addAll);

  await app.pumpAndSettle();
  final display = _view.display;
  _report('display ${display.refreshRate.toStringAsFixed(1)} Hz');
  await Future<void>.delayed(_pause);
  _report('READY idle rss=${_rss()}');
  await Future<void>.delayed(_pause);

  await app.tap(find.text('Journal'));
  await app.pumpAndSettle();

  for (var round = 1; round <= _rounds; round++) {
    frames.clear();
    final flings = await _scrollToEnd(app);
    // The engine hands over frame times in batches, up to a second late.
    await Future<void>.delayed(const Duration(seconds: 2));
    _reportFrames('round $round scroll flings=$flings', frames, display);

    frames.clear();
    for (var i = 0; i < _opensPerRound; i++) {
      await _editOne(app, save: i.isEven);
    }
    await Future<void>.delayed(const Duration(seconds: 2));
    _reportFrames('round $round editing', frames, display);

    // Writing for a while, so that the entry saves itself a few times while
    // every entry is loaded in the list underneath.
    frames.clear();
    await _typeSlowly(app);
    await Future<void>.delayed(const Duration(seconds: 2));
    _reportFrames('round $round typing', frames, display);

    frames.clear();
    _position().jumpTo(0);
    await app.pumpAndSettle();
    await Future<void>.delayed(const Duration(seconds: 2));
    _reportFrames('round $round jump to newest', frames, display);
    _report('round $round rss=${_rss()}');
  }
  await Future<void>.delayed(_pause);
  _report('READY journaling rss=${_rss()}');
  await Future<void>.delayed(_pause);
  _report('DONE');
}

FlutterView get _view =>
    WidgetsBinding.instance.platformDispatcher.implicitView!;

ScrollPosition _position() =>
    Scrollable.of(find.byType(EntryCard).evaluate().first).position;

/// Swipes quickly, the way a person does, until the oldest entry shows.
Future<int> _scrollToEnd(LiveWidgetController app) async {
  final size = _view.physicalSize / _view.devicePixelRatio;
  final from = Offset(size.width / 2, size.height * 0.75);
  var flings = 0;
  while (_position().extentAfter > 0 && flings < 500) {
    await app.flingFrom(
      from,
      Offset(0, -size.height * 0.45),
      6000,
      view: _view,
    );
    await Future<void>.delayed(const Duration(milliseconds: 500));
    flings++;
  }
  await app.pumpAndSettle();
  return flings;
}

/// Opens an entry that is on the screen, adds a sentence to it or
/// not, and goes back.
Future<void> _editOne(LiveWidgetController app, {required bool save}) async {
  await app.tap(find.byType(EntryCard).hitTestable().first);
  await app.pumpAndSettle();
  if (save) {
    final text = app.widgetList<EditableText>(find.byType(EditableText)).last;
    for (final word in ['Later', 'it', 'rained', 'again.']) {
      text.controller.text += ' $word';
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
  }
  await _close(app, save ? find.text('Done') : find.byType(BackButton));
}

/// Opens an entry that is on the screen and adds a word every 300 ms for
/// 7 seconds, long enough for it to save itself several times.
Future<void> _typeSlowly(LiveWidgetController app) async {
  await app.tap(find.byType(EntryCard).hitTestable().first);
  await app.pumpAndSettle();
  final text = app.widgetList<EditableText>(find.byType(EditableText)).last;
  for (var i = 0; i < 24; i++) {
    text.controller.text += ' word';
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
  await _close(app, find.text('Done'));
}

/// Taps [button] until the entry closes. Once on the PC, a tap was lost and
/// the benchmark waited on the entry for ever.
Future<void> _close(LiveWidgetController app, Finder button) async {
  for (
    var tries = 0;
    find.byType(EditableText).evaluate().isNotEmpty;
    tries++
  ) {
    if (tries == 5) throw StateError('The entry did not close.');
    await app.tap(button.hitTestable().first);
    await app.pumpAndSettle();
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
}

/// How many frames were late. Building and drawing happen side by side, so a
/// frame is late if either one takes longer than the display's refresh time.
void _reportFrames(String name, List<FrameTiming> frames, Display display) {
  if (frames.isEmpty) return _report('$name frames=0');
  final budget = 1e6 / display.refreshRate;
  final late = frames.where(
    (f) =>
        f.buildDuration.inMicroseconds > budget ||
        f.rasterDuration.inMicroseconds > budget,
  );
  String ms(Iterable<Duration> times, double part) {
    final sorted = times.map((time) => time.inMicroseconds).toList()..sort();
    final value = sorted[((sorted.length - 1) * part).round()];
    return (value / 1000).toStringAsFixed(1);
  }

  final build = frames.map((f) => f.buildDuration);
  final raster = frames.map((f) => f.rasterDuration);
  _report(
    '$name frames=${frames.length} late=${late.length} '
    '(${(100 * late.length / frames.length).toStringAsFixed(2)}%) '
    'build p50=${ms(build, 0.5)} p99=${ms(build, 0.99)} '
    'max=${ms(build, 1)} '
    'raster p50=${ms(raster, 0.5)} p99=${ms(raster, 0.99)} '
    'max=${ms(raster, 1)} ms',
  );
}

String _rss() => '${(ProcessInfo.currentRss / (1 << 20)).round()}MB';

void _report(String line) {
  // ignore: avoid_print
  print('BENCH $line');
  _results?.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
}
