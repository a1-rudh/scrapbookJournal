import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/vault/device_locks.dart';
import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';

/// Checks the encrypted storage on a real device and times it, for ADR-0003.
///
///     flutter build windows --release -t benchmark/storage.dart
///     flutter build apk --release -t benchmark/storage.dart
///
/// It works in a folder of its own with made-up entries, and deletes that
/// folder afterwards. It never touches the user's notes. Results go to the
/// log, and to a file if its path is given as an argument. Build the app
/// again without `-t` afterwards.
const _entryCount = int.fromEnvironment('SEED_ENTRIES', defaultValue: 10000);
const _sentence = 'The morning was quiet and the coffee was strong. ';

File? _results;
final _lines = ValueNotifier<String>('Checking the storage...');

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (args.isNotEmpty) _results = File(args.first)..writeAsStringSync('');
  runApp(
    MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: ValueListenableBuilder(
            valueListenable: _lines,
            builder: (_, lines, _) => Text(lines),
          ),
        ),
      ),
    ),
  );
  final folder = Directory('${(await appFolder()).path}/storage_benchmark');
  if (await folder.exists()) await folder.delete(recursive: true);
  try {
    await _check(folder);
    _report('DONE');
  } on Object catch (error) {
    // Only made-up entries can be in this message.
    _report('FAILED $error');
  } finally {
    if (await folder.exists()) await folder.delete(recursive: true);
  }
}

Future<void> _check(Directory folder) async {
  final lock = deviceLock()!;
  var vault = await Vault.open(folder, lock);
  final database = vault.database;
  _report(
    'cipher ${database.select('PRAGMA cipher_version').first.values.first}',
  );

  final ids = [for (var i = 0; i < _entryCount; i++) '${EntityId.generate()}'];
  final watch = Stopwatch()..start();
  database.execute('BEGIN');
  for (final (i, id) in ids.indexed) {
    _addEntry(vault, id, i);
  }
  database.execute('COMMIT');
  _report('add $_entryCount entries: ${watch.elapsedMilliseconds} ms');

  // One save at a time, each waiting for the disk, as when writing.
  final text = jsonEncode({'text': _sentence * 40});
  _time('save one entry', 100, (i) {
    database.execute('UPDATE blocks SET payload = ? WHERE surface_id = ?', [
      text,
      's$i',
    ]);
  });
  vault.close();

  watch.reset();
  vault = await Vault.open(folder, lock);
  _report('open again: ${watch.elapsedMilliseconds} ms');

  _time('read the newest 50 entries with their writing', 100, (_) {
    // Choose the entries first. Otherwise SQLite goes through every block.
    final rows = vault.database.select('''
      SELECT e.*, b.payload FROM (
        SELECT * FROM entries ORDER BY date DESC, created_at DESC, id LIMIT 50
      ) e
      JOIN surfaces s ON s.owner_id = e.id JOIN blocks b ON b.surface_id = s.id
      ORDER BY e.date DESC, e.created_at DESC, e.id, b.reading_order''');
    if (rows.length != 50) throw StateError('Entries are missing.');
  });
  vault.close();

  for (final file in folder.listSync().whereType<File>()) {
    final bytes = latin1.decode(file.readAsBytesSync());
    if (bytes.contains('coffee') || bytes.contains('SQLite format')) {
      throw StateError('A file can be read without the key.');
    }
    _report('a file of ${bytes.length ~/ 1024} KB is unreadable: yes');
  }
}

void _addEntry(Vault vault, String id, int i) {
  final day = DateTime.utc(2026, 12, 13 - i ~/ 4);
  final date = JournalDate.fromDateTime(day);
  vault.database
    ..execute("INSERT INTO entities (id, type) VALUES (?, 'entry')", [id])
    ..execute("INSERT INTO entities (id, type) VALUES (?, 'surface')", ['s$i'])
    ..execute("INSERT INTO entities (id, type) VALUES (?, 'block')", ['b$i'])
    ..execute(
      'INSERT INTO entries (id, title, date, created_at) VALUES (?, ?, ?, ?)',
      [id, 'Entry number $i', '$date', day.microsecondsSinceEpoch + i],
    )
    ..execute("INSERT INTO surfaces VALUES (?, ?, 'paginated', NULL)", [
      's$i',
      id,
    ])
    ..execute(
      'INSERT INTO blocks (id, surface_id, reading_order, type, '
      'payload_version, payload) VALUES (?, ?, ?, ?, 1, ?)',
      [
        'b$i',
        's$i',
        'a',
        'text',
        jsonEncode({'text': _sentence * (1 + (i * 7) % 35)}),
      ],
    );
}

void _time(String name, int times, void Function(int) action) {
  final taken = <int>[];
  for (var i = 0; i < times; i++) {
    final watch = Stopwatch()..start();
    action(i);
    taken.add(watch.elapsedMicroseconds);
  }
  taken.sort();
  String ms(int micros) => (micros / 1000).toStringAsFixed(1);
  _report(
    '$name: middle ${ms(taken[times ~/ 2])} ms, slowest ${ms(taken.last)} ms',
  );
}

void _report(String line) {
  // ignore: avoid_print
  print('BENCH $line');
  _lines.value += '\n$line';
  _results?.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
}
