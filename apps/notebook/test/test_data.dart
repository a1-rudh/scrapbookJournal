import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:notebook/src/app.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/data/open_data.dart';
import 'package:notebook/src/journal/text_box_field.dart';
import 'package:notebook/src/pictures/picture_files.dart';

/// Empty storage for a test. Without [pictureFiles], choosing a picture is
/// always cancelled, so that tests behave the same on every computer.
AppData emptyData({PictureFiles? pictureFiles}) =>
    memoryData(pictureFiles: pictureFiles ?? FakePictureFiles());

/// The app, showing what is in [data].
NotebookApp appWith(AppData data) => NotebookApp(open: () async => data);

/// A real picture, 400 by 200 pixels.
final testPicture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAZAAAADICAIAAABJdyC1AAACBUlEQVR42u3UMQ0AAAgEsZeD'
  'HGQjCxUMJE2q4IbLdAG8EAkAwwIwLMCwAAwLwLAAwwIwLADDAgwLwLAADAswLADDAjAswLAA'
  'DAvAsADDAjAsAMMCDAvAsAAMCzAsAMMCMCzAsAAMCzAsFQDDAjAswLAADAvAsADDAjAsAMMC'
  'DAvAsAAMCzAsAMMCMCzAsAAMC8CwAMMCMCwAwwIMC8CwAAwLMCwAwwIwLMCwAAwLMCwVAMMC'
  'MCzAsAAMC8CwAMMCMCwAwwIMC8CwAAwLMCwAwwIwLMCwAAwLwLAAwwIwLADDAgwLwLAADAsw'
  'LADDAjAswLAADAswLADDAjAswLAADAvAsADDAjAsAMMCDAvAsAAMCzAsAMMCMCzAsAAMC8Cw'
  'AMMCMCwAwwIMC8CwAAwLMCwAwwIwLMCwAAwLMCwAwwIwLMCwAAwLwLAAwwIwLADDAgwLwLAA'
  'DAswLADDAjAswLAADAvAsADDAjAsAMMCDAvAsAAMCzAsAMMCMCzAsAAMCzAsAMMCMCzAsAAM'
  'C8CwAMMCMCwAwwIMC8CwAAwLMCwAwwIwLMCwAAwLwLAAwwIwLADDAgwLwLAADAswLADDAjAs'
  'wLAADAswLADDAjAswLAADAvAsADDAjAsAMMCDAvAsAAMCzAsAMMCMCzAsAAMC8CwAMMCMCwA'
  'wwIMC8CwAAwLMCyAOwvCD7bbo8krpwAAAABJRU5ErkJggg==',
);

/// Chooses whatever the test puts in [next], or nothing.
final class FakePictureFiles implements PictureFiles {
  /// What the next [choose] returns. An exception is thrown instead.
  Object? next;

  @override
  Future<ChosenPicture?> choose() async {
    final next = this.next;
    if (next is Exception) throw next;
    return next as ChosenPicture?;
  }

  /// Makes the next [choose] return [bytes].
  void willChoose(Uint8List bytes) => next = (bytes: bytes, mediaType: null);
}

/// Chooses [item] from the writing page's Add menu.
Future<void> addFromMenu(WidgetTester tester, String item) async {
  await tester.tap(find.byTooltip('Add'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item).last);
  await tester.pumpAndSettle();
}

/// Replaces what is written in the last box on the page, or in the one that
/// [box] finds: the box itself, or something in it, such as its name.
Future<void> writeIn(WidgetTester tester, String text, {Finder? box}) async {
  final boxes = find.byType(TextBoxField);
  final found = box == null
      ? boxes.last
      : find.descendant(of: box, matching: boxes, matchRoot: true);
  final field = found.evaluate().isNotEmpty
      ? found
      : find.ancestor(of: box!, matching: boxes);
  final typed = find.descendant(of: field, matching: find.byType(TextField));
  if (typed.evaluate().isNotEmpty) {
    await tester.enterText(typed, text);
    return;
  }
  final writing = tester.widget<TextBoxField>(field).controller!;
  writing.focusNode.requestFocus();
  await tester.pump();
  final rich = writing.rich;
  rich.replaceText(
    0,
    rich.document.length - 1,
    text,
    selection: TextSelection.collapsed(offset: text.length),
  );
  await tester.pump();
}

/// What is written in the box that [box] finds, or in the last one.
String writtenIn(WidgetTester tester, [Finder? box]) => tester
    .widget<TextBoxField>(box ?? find.byType(TextBoxField).last)
    .controller!
    .text;

/// A line of writing in a box that reads exactly [text].
Finder written(String text) => find.descendant(
  of: find.byType(TextBoxField),
  matching: find.text(text, findRichText: true),
);
