import 'text_box.dart';

/// What a piece of code is, which decides its colour.
enum CodeKind {
  keyword,
  type,

  /// Words that stand for a value, such as `true`, `null` or `None`.
  literal,
  number,
  string,
  comment,

  /// A variable in a shell, PowerShell, Batch or Make script.
  variable,

  /// A preprocessor line (`#include`), a decorator or an annotation.
  directive,

  /// A tag in HTML or XML, and a heading or list marker in Markdown.
  tag,
  attribute,
  heading,

  /// Bold or italic text, or a link, in Markdown.
  emphasis,
}

/// A piece of code to colour: the characters from [start] up to [end].
final class CodeSpan {
  const CodeSpan(this.start, this.end, this.kind);

  final int start;
  final int end;
  final CodeKind kind;

  @override
  bool operator ==(Object other) =>
      other is CodeSpan &&
      other.start == start &&
      other.end == end &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(start, end, kind);

  @override
  String toString() => 'CodeSpan($start, $end, ${kind.name})';
}

/// Finds the keywords, strings, comments and other pieces of [text] written
/// in [language], in order and without overlaps (PN-EDT-024).
///
/// It is a simple colourer, not a compiler: it knows each language's words
/// and how its strings and comments are written, which is enough for notes.
List<CodeSpan> highlightCode(String text, CodeLanguage language) =>
    switch (language) {
      CodeLanguage.html || CodeLanguage.xml => _markup(text),
      CodeLanguage.markdown => _markdown(text),
      _ => _Scanner(text, _rules[language]!).run(),
    };

/// How one programming language is written.
final class _Rules {
  const _Rules({
    this.keywords = const {},
    this.types = const {},
    this.literals = const {},
    this.lineComments = const [],
    this.blockComments = const [],
    this.quotes = '"\'',
    this.escape = r'\',
    this.doubledQuotes = false,
    this.tripleQuotes = false,
    this.ignoreCase = false,
    this.hashAfterSpace = false,
    this.preprocessor = false,
    this.decorators = false,
    this.transpose = false,
    this.variables = _Variables.none,
    this.dashOperators = const {},
    this.bracketTypes = false,
    this.lineStartComments = const [],
    this.labels = false,
    this.targets = false,
  });

  final Set<String> keywords;
  final Set<String> types;
  final Set<String> literals;
  final List<String> lineComments;
  final List<(String, String)> blockComments;

  /// The characters that start and end a string.
  final String quotes;

  /// The character that lets a quote appear inside a string, or null.
  final String? escape;

  /// Whether a quote is written twice to appear inside a string.
  final bool doubledQuotes;

  /// Whether `"""` and `'''` start strings over several lines (Python).
  final bool tripleQuotes;

  /// Whether keywords are the same in capitals (PowerShell, Batch).
  final bool ignoreCase;

  /// Whether `#` starts a comment only at the start of a word (shells).
  final bool hashAfterSpace;

  /// Whether a line starting with `#` is a preprocessor line (C family).
  final bool preprocessor;

  /// Whether `@name` is a decorator or annotation.
  final bool decorators;

  /// Whether `'` after a name or bracket means transpose (MATLAB).
  final bool transpose;

  final _Variables variables;

  /// Operators written as a dash and a word, such as `-eq` (PowerShell).
  final Set<String> dashOperators;

  /// Whether `[int]` names a type (PowerShell).
  final bool bracketTypes;

  /// Words that make the rest of a line a comment when they start it (Batch).
  final List<String> lineStartComments;

  /// Whether `:name` at the start of a line is a label (Batch).
  final bool labels;

  /// Whether `name:` at the start of a line is a target (Make).
  final bool targets;
}

enum _Variables { none, shell, make, powershell, batch }

final _number = RegExp(
  r'(0[xX][0-9a-fA-F_]+|0[bB][01_]+|(\d[\d_]*\.?[\d_]*|\.\d[\d_]*)([eE][+-]?\d+)?)[a-zA-Z]*',
);
final _word = RegExp(r'[A-Za-z_][A-Za-z0-9_]*');
final _bracketType = RegExp(r'\[[A-Za-z_][\w.]*(\[\])?\]');
final _target = RegExp(r'[^\s:#=]+(\s+[^\s:#=]+)*\s*:(?!=)');

bool _isWordChar(String c) =>
    c.codeUnitAt(0) == 0x5F || // _
    (c.compareTo('0') >= 0 && c.compareTo('9') <= 0) ||
    (c.compareTo('A') >= 0 && c.compareTo('Z') <= 0) ||
    (c.compareTo('a') >= 0 && c.compareTo('z') <= 0);

bool _isSpace(String c) => c == ' ' || c == '\t' || c == '\r';

final class _Scanner {
  _Scanner(this.text, this.rules);

  final String text;
  final _Rules rules;
  final spans = <CodeSpan>[];
  var _i = 0;

  int get _n => text.length;

  String? _at(int i) => i >= 0 && i < _n ? text[i] : null;

  int _endOfLine(int from) {
    final end = text.indexOf('\n', from);
    return end < 0 ? _n : end;
  }

  void _add(int start, int end, CodeKind kind) {
    if (end > start) spans.add(CodeSpan(start, end, kind));
    _i = end;
  }

  List<CodeSpan> run() {
    var lineStart = true;
    var column0 = true;
    while (_i < _n) {
      final c = text[_i];
      if (c == '\n') {
        lineStart = true;
        column0 = true;
        _i++;
        continue;
      }
      if (_isSpace(c)) {
        column0 = false;
        _i++;
        continue;
      }
      final atLineStart = lineStart;
      final atColumn0 = column0;
      lineStart = false;
      column0 = false;
      if (atLineStart && _lineStart(atColumn0)) continue;
      if (_comment()) continue;
      if (_string()) continue;
      if (_variable()) continue;
      if (_special()) continue;
      if (_numberOrWord()) continue;
      _i++;
    }
    return spans;
  }

  bool _lineStart(bool atColumn0) {
    final c = text[_i];
    if (rules.lineStartComments.isNotEmpty) {
      var j = _i;
      if (text[j] == '@') j++;
      final rest = text.substring(j, _endOfLine(j)).toLowerCase();
      for (final word in rules.lineStartComments) {
        if (rest.startsWith(word) &&
            (word == '::' ||
                rest.length == word.length ||
                !_isWordChar(rest[word.length]))) {
          _add(_i, _endOfLine(_i), CodeKind.comment);
          return true;
        }
      }
    }
    if (rules.preprocessor && c == '#') {
      _add(_i, _endOfLine(_i), CodeKind.directive);
      return true;
    }
    if (rules.labels && c == ':' && _at(_i + 1) != ':') {
      final word = _word.matchAsPrefix(text, _i + 1);
      if (word != null) {
        _add(_i, word.end, CodeKind.type);
        return true;
      }
    }
    if (rules.targets && atColumn0) {
      final target = _target.matchAsPrefix(text, _i);
      if (target != null) {
        _add(_i, target.end - 1, CodeKind.type);
        return true;
      }
    }
    return false;
  }

  bool _comment() {
    for (final (open, close) in rules.blockComments) {
      if (text.startsWith(open, _i)) {
        final end = text.indexOf(close, _i + open.length);
        _add(_i, end < 0 ? _n : end + close.length, CodeKind.comment);
        return true;
      }
    }
    for (final start in rules.lineComments) {
      if (!text.startsWith(start, _i)) continue;
      if (start == '#' && rules.hashAfterSpace) {
        final before = _at(_i - 1);
        if (before != null && !_isSpace(before) && before != ';') continue;
      }
      _add(_i, _endOfLine(_i), CodeKind.comment);
      return true;
    }
    return false;
  }

  bool _string() {
    final c = text[_i];
    if (rules.tripleQuotes && (c == '"' || c == "'")) {
      final three = c * 3;
      if (text.startsWith(three, _i)) {
        final end = text.indexOf(three, _i + 3);
        _add(_i, end < 0 ? _n : end + 3, CodeKind.string);
        return true;
      }
    }
    if (!rules.quotes.contains(c)) return false;
    if (rules.transpose && c == "'") {
      final before = _at(_i - 1);
      if (before != null &&
          (_isWordChar(before) || ')]}\'.'.contains(before))) {
        return false;
      }
    }
    var j = _i + 1;
    while (j < _n && text[j] != '\n') {
      if (text[j] == rules.escape) {
        j += 2;
        continue;
      }
      if (text[j] == c) {
        if (rules.doubledQuotes && _at(j + 1) == c) {
          j += 2;
          continue;
        }
        j++;
        break;
      }
      j++;
    }
    _add(_i, j > _n ? _n : j, CodeKind.string);
    return true;
  }

  bool _variable() {
    final c = text[_i];
    switch (rules.variables) {
      case _Variables.none:
        return false;
      case _Variables.shell:
        if (c != r'$') return false;
        final next = _at(_i + 1);
        if (next == '{') return _until('}', CodeKind.variable);
        if (next != null && _isWordChar(next)) {
          final end = next.contains(RegExp('[0-9]'))
              ? _i + 2
              : _word.matchAsPrefix(text, _i + 1)!.end;
          _add(_i, end, CodeKind.variable);
          return true;
        }
        if (next != null && '@*#?\$!-'.contains(next)) {
          _add(_i, _i + 2, CodeKind.variable);
          return true;
        }
        return false;
      case _Variables.make:
        if (c != r'$') return false;
        final next = _at(_i + 1);
        if (next == '(' || next == '{') return _nested(next!);
        if (next != null && next != '\n') {
          _add(_i, _i + 2, CodeKind.variable);
          return true;
        }
        return false;
      case _Variables.powershell:
        if (c != r'$') return false;
        final next = _at(_i + 1);
        if (next == '{') return _until('}', CodeKind.variable);
        final name = RegExp(r'[\w:]+').matchAsPrefix(text, _i + 1);
        if (name == null) return false;
        final lower = name[0]!.toLowerCase();
        _add(
          _i,
          name.end,
          lower == 'true' || lower == 'false' || lower == 'null'
              ? CodeKind.literal
              : CodeKind.variable,
        );
        return true;
      case _Variables.batch:
        if (c == '%') {
          final next = _at(_i + 1);
          if (next == '%') {
            final name = _word.matchAsPrefix(text, _i + 2);
            if (name == null) return false;
            _add(_i, _i + 3, CodeKind.variable);
            return true;
          }
          if (next != null && RegExp('[0-9*~]').hasMatch(next)) {
            final end = RegExp(r'%~?[a-z]*[0-9*]').matchAsPrefix(text, _i);
            _add(_i, end?.end ?? _i + 2, CodeKind.variable);
            return true;
          }
          final close = RegExp(r'%[^%\s\n]+%').matchAsPrefix(text, _i);
          if (close != null) {
            _add(_i, close.end, CodeKind.variable);
            return true;
          }
          return false;
        }
        if (c == '!') {
          final close = RegExp(r'![\w.:~-]+!').matchAsPrefix(text, _i);
          if (close != null) {
            _add(_i, close.end, CodeKind.variable);
            return true;
          }
        }
        return false;
    }
  }

  /// Colours from here to the first [close], on the same line.
  bool _until(String close, CodeKind kind) {
    final end = text.indexOf(close, _i);
    final line = _endOfLine(_i);
    _add(_i, end < 0 || end > line ? line : end + 1, kind);
    return true;
  }

  /// Colours a Make variable such as `$(dir $(SRC))`.
  bool _nested(String open) {
    final close = open == '(' ? ')' : '}';
    var depth = 0;
    var j = _i + 1;
    final line = _endOfLine(_i);
    for (; j < line; j++) {
      if (text[j] == open) depth++;
      if (text[j] == close && --depth == 0) {
        j++;
        break;
      }
    }
    _add(_i, j, CodeKind.variable);
    return true;
  }

  bool _special() {
    final c = text[_i];
    if (rules.decorators && c == '@') {
      final name = RegExp(r'@[A-Za-z_][\w.]*').matchAsPrefix(text, _i);
      if (name != null) {
        _add(_i, name.end, CodeKind.directive);
        return true;
      }
    }
    if (rules.dashOperators.isNotEmpty && c == '-') {
      final before = _at(_i - 1);
      final word = _word.matchAsPrefix(text, _i + 1);
      if ((before == null || !_isWordChar(before)) &&
          word != null &&
          rules.dashOperators.contains(word[0]!.toLowerCase())) {
        _add(_i, word.end, CodeKind.keyword);
        return true;
      }
    }
    if (rules.bracketTypes && c == '[') {
      final type = _bracketType.matchAsPrefix(text, _i);
      if (type != null) {
        _add(_i, type.end, CodeKind.type);
        return true;
      }
    }
    return false;
  }

  bool _numberOrWord() {
    final c = text[_i];
    final before = _at(_i - 1);
    final startsWord = before == null || !_isWordChar(before);
    final isDigit = c.compareTo('0') >= 0 && c.compareTo('9') <= 0;
    if (startsWord &&
        (isDigit ||
            (c == '.' && RegExp('[0-9]').hasMatch(_at(_i + 1) ?? '')))) {
      _add(_i, _number.matchAsPrefix(text, _i)!.end, CodeKind.number);
      return true;
    }
    final word = startsWord ? _word.matchAsPrefix(text, _i) : null;
    if (word == null) return false;
    final key = rules.ignoreCase ? word[0]!.toLowerCase() : word[0]!;
    final kind = rules.keywords.contains(key)
        ? CodeKind.keyword
        : rules.types.contains(key)
        ? CodeKind.type
        : rules.literals.contains(key)
        ? CodeKind.literal
        : null;
    if (kind != null) {
      _add(_i, word.end, kind);
    } else {
      _i = word.end;
    }
    return true;
  }
}

/// Colours HTML and XML: tags, attributes, their values, comments and
/// entities such as `&amp;`.
List<CodeSpan> _markup(String text) {
  final spans = <CodeSpan>[];
  final n = text.length;
  final name = RegExp(r'[A-Za-z_][\w:.-]*');
  final entity = RegExp(r'&(#\d+|#x[0-9a-fA-F]+|\w+);');
  var i = 0;
  void add(int start, int end, CodeKind kind) {
    if (end > start) spans.add(CodeSpan(start, end, kind));
    i = end;
  }

  int closing(String close, int from) {
    final end = text.indexOf(close, from);
    return end < 0 ? n : end + close.length;
  }

  while (i < n) {
    if (text.startsWith('<!--', i)) {
      add(i, closing('-->', i + 4), CodeKind.comment);
    } else if (text.startsWith('<![CDATA[', i)) {
      add(i, closing(']]>', i + 9), CodeKind.string);
    } else if (text[i] == '<' &&
        RegExp(r'[/?!A-Za-z_]').hasMatch(i + 1 < n ? text[i + 1] : ' ')) {
      var j = i + 1;
      if ('/?!'.contains(text[j])) j++;
      add(i, name.matchAsPrefix(text, j)?.end ?? j, CodeKind.tag);
      // Inside the tag: attributes and their values, up to the end.
      while (i < n) {
        final c = text[i];
        if (c == '>') {
          add(i, i + 1, CodeKind.tag);
          break;
        }
        if ((c == '/' || c == '?') && i + 1 < n && text[i + 1] == '>') {
          add(i, i + 2, CodeKind.tag);
          break;
        }
        if (c == '"' || c == "'") {
          add(i, closing(c, i + 1), CodeKind.string);
        } else if (name.matchAsPrefix(text, i) case final attribute?) {
          add(i, attribute.end, CodeKind.attribute);
        } else if (c == '<') {
          break;
        } else {
          i++;
        }
      }
    } else if (entity.matchAsPrefix(text, i) case final match?) {
      add(i, match.end, CodeKind.literal);
    } else {
      i++;
    }
  }
  return spans;
}

final _fence = RegExp(r' {0,3}(```|~~~)');
final _heading = RegExp(r' {0,3}#{1,6}(?=\s|$)');
final _quote = RegExp(r' {0,3}>');
final _listMarker = RegExp(r'\s*([-*+]|\d+[.)])(?=\s)');
final _inline = RegExp(
  r'(`[^`\n]+`)|(\*\*[^*\n]+\*\*|__[^_\n]+__)|(\*[^*\s][^*\n]*\*|_[^_\s][^_\n]*_)|(\[[^\]\n]*\]\([^)\n]*\))',
);

/// Colours Markdown: headings, quotes, list markers, code, bold, italic and
/// links.
List<CodeSpan> _markdown(String text) {
  final spans = <CodeSpan>[];
  var inFence = false;
  var start = 0;
  while (start <= text.length) {
    final newline = text.indexOf('\n', start);
    final end = newline < 0 ? text.length : newline;
    void whole(CodeKind kind) {
      if (end > start) spans.add(CodeSpan(start, end, kind));
    }

    if (_fence.matchAsPrefix(text, start) != null) {
      whole(CodeKind.string);
      inFence = !inFence;
    } else if (inFence) {
      whole(CodeKind.string);
    } else if (_heading.matchAsPrefix(text, start) != null) {
      whole(CodeKind.heading);
    } else if (_quote.matchAsPrefix(text, start) != null) {
      whole(CodeKind.comment);
    } else {
      var from = start;
      if (_listMarker.matchAsPrefix(text, start) case final marker?) {
        final first = marker.start + marker[0]!.indexOf(marker[1]!);
        spans.add(CodeSpan(first, marker.end, CodeKind.tag));
        from = marker.end;
      }
      for (final match in _inline.allMatches(text.substring(from, end))) {
        final kind = match[1] != null
            ? CodeKind.string
            : match[4] != null
            ? CodeKind.attribute
            : CodeKind.emphasis;
        spans.add(CodeSpan(from + match.start, from + match.end, kind));
      }
    }
    if (newline < 0) break;
    start = newline + 1;
  }
  return spans;
}

const _cTypes = {
  'char', 'double', 'float', 'int', 'long', 'short', 'signed', 'unsigned', //
  'void', '_Bool', 'bool', 'size_t', 'int8_t', 'int16_t', 'int32_t',
  'int64_t', 'uint8_t', 'uint16_t', 'uint32_t', 'uint64_t', 'FILE',
};

const _cKeywords = {
  'auto', 'break', 'case', 'const', 'continue', 'default', 'do', 'else', //
  'enum', 'extern', 'for', 'goto', 'if', 'inline', 'register', 'restrict',
  'return', 'sizeof', 'static', 'struct', 'switch', 'typedef', 'union',
  'volatile', 'while',
};

const _shellKeywords = {
  'if', 'then', 'else', 'elif', 'fi', 'case', 'esac', 'for', 'select', //
  'while', 'until', 'do', 'done', 'in', 'function', 'time', 'return',
  'break', 'continue', 'exit', 'export', 'local', 'readonly', 'declare',
  'typeset', 'unset', 'shift', 'source', 'alias', 'set', 'trap', 'eval',
  'exec',
};

const _shell = _Rules(
  keywords: _shellKeywords,
  literals: {'true', 'false'},
  lineComments: ['#'],
  hashAfterSpace: true,
  variables: _Variables.shell,
);

final _rules = <CodeLanguage, _Rules>{
  CodeLanguage.c: const _Rules(
    keywords: _cKeywords,
    types: _cTypes,
    literals: {'NULL', 'true', 'false'},
    lineComments: ['//'],
    blockComments: [('/*', '*/')],
    preprocessor: true,
  ),
  CodeLanguage.cpp: const _Rules(
    keywords: {
      ..._cKeywords,
      'alignas', 'alignof', 'and', 'asm', 'catch', 'class', 'concept', //
      'consteval', 'constexpr', 'constinit', 'const_cast', 'co_await',
      'co_return', 'co_yield', 'decltype', 'delete', 'dynamic_cast',
      'explicit', 'export', 'final', 'friend', 'mutable', 'namespace', 'new',
      'noexcept', 'not', 'operator', 'or', 'override', 'private', 'protected',
      'public', 'reinterpret_cast', 'requires', 'static_assert',
      'static_cast', 'template', 'this', 'thread_local', 'throw', 'try',
      'typeid', 'typename', 'using', 'virtual', 'xor',
    },
    types: {
      ..._cTypes,
      'wchar_t', 'char8_t', 'char16_t', 'char32_t', 'string', 'vector', //
      'map', 'std',
    },
    literals: {'NULL', 'nullptr', 'true', 'false'},
    lineComments: ['//'],
    blockComments: [('/*', '*/')],
    preprocessor: true,
  ),
  CodeLanguage.csharp: const _Rules(
    keywords: {
      'abstract', 'as', 'async', 'await', 'base', 'break', 'case', 'catch', //
      'checked', 'class', 'const', 'continue', 'default', 'delegate', 'do',
      'else', 'enum', 'event', 'explicit', 'extern', 'finally', 'fixed',
      'for', 'foreach', 'get', 'goto', 'if', 'implicit', 'in', 'init',
      'interface', 'internal', 'is', 'lock', 'nameof', 'namespace', 'new',
      'operator', 'out', 'override', 'params', 'partial', 'private',
      'protected', 'public', 'readonly', 'record', 'ref', 'return', 'sealed',
      'set', 'sizeof', 'stackalloc', 'static', 'struct', 'switch', 'this',
      'throw', 'try', 'typeof', 'unchecked', 'unsafe', 'using', 'var',
      'virtual', 'volatile', 'when', 'where', 'while', 'with', 'yield',
    },
    types: {
      'bool', 'byte', 'char', 'decimal', 'double', 'dynamic', 'float', 'int', //
      'long', 'nint', 'nuint', 'object', 'sbyte', 'short', 'string', 'uint',
      'ulong', 'ushort', 'void', 'String', 'List', 'Task',
    },
    literals: {'true', 'false', 'null'},
    lineComments: ['//'],
    blockComments: [('/*', '*/')],
    preprocessor: true,
  ),
  CodeLanguage.java: const _Rules(
    keywords: {
      'abstract', 'assert', 'break', 'case', 'catch', 'class', 'const', //
      'continue', 'default', 'do', 'else', 'enum', 'extends', 'final',
      'finally', 'for', 'goto', 'if', 'implements', 'import', 'instanceof',
      'interface', 'native', 'new', 'package', 'permits', 'private',
      'protected', 'public', 'record', 'return', 'sealed', 'static',
      'strictfp', 'super', 'switch', 'synchronized', 'this', 'throw',
      'throws', 'transient', 'try', 'var', 'volatile', 'while', 'yield',
    },
    types: {
      'boolean', 'byte', 'char', 'double', 'float', 'int', 'long', 'short', //
      'void', 'String', 'Object', 'Integer', 'List', 'Map',
    },
    literals: {'true', 'false', 'null'},
    lineComments: ['//'],
    blockComments: [('/*', '*/')],
    decorators: true,
  ),
  CodeLanguage.python: const _Rules(
    keywords: {
      'and', 'as', 'assert', 'async', 'await', 'break', 'case', 'class', //
      'continue', 'def', 'del', 'elif', 'else', 'except', 'finally', 'for',
      'from', 'global', 'if', 'import', 'in', 'is', 'lambda', 'match',
      'nonlocal', 'not', 'or', 'pass', 'raise', 'return', 'try', 'while',
      'with', 'yield',
    },
    types: {
      'int', 'float', 'complex', 'str', 'bool', 'bytes', 'list', 'dict', //
      'set', 'frozenset', 'tuple', 'object', 'type', 'self', 'cls',
    },
    literals: {'True', 'False', 'None'},
    lineComments: ['#'],
    tripleQuotes: true,
    decorators: true,
  ),
  CodeLanguage.matlab: const _Rules(
    keywords: {
      'break', 'case', 'catch', 'classdef', 'continue', 'else', 'elseif', //
      'end', 'enumeration', 'events', 'for', 'function', 'global', 'if',
      'methods', 'otherwise', 'parfor', 'persistent', 'properties', 'return',
      'spmd', 'switch', 'try', 'while',
    },
    literals: {'true', 'false', 'pi', 'Inf', 'NaN', 'eps'},
    lineComments: ['%'],
    blockComments: [('%{', '%}')],
    escape: null,
    doubledQuotes: true,
    transpose: true,
  ),
  CodeLanguage.bash: _shell,
  CodeLanguage.shell: _shell,
  CodeLanguage.powershell: const _Rules(
    keywords: {
      'begin', 'break', 'catch', 'class', 'continue', 'data', 'do', //
      'dynamicparam', 'else', 'elseif', 'end', 'enum', 'exit', 'filter',
      'finally', 'for', 'foreach', 'from', 'function', 'if', 'in', 'param',
      'process', 'return', 'switch', 'throw', 'trap', 'try', 'until',
      'using', 'while',
    },
    ignoreCase: true,
    lineComments: ['#'],
    blockComments: [('<#', '#>')],
    hashAfterSpace: true,
    escape: '`',
    doubledQuotes: true,
    variables: _Variables.powershell,
    bracketTypes: true,
    dashOperators: {
      'eq', 'ne', 'gt', 'ge', 'lt', 'le', 'like', 'notlike', 'match', //
      'notmatch', 'contains', 'notcontains', 'in', 'notin', 'replace',
      'split', 'join', 'and', 'or', 'not', 'xor', 'is', 'isnot', 'as', 'f',
      'band', 'bor', 'bxor', 'bnot', 'ceq', 'cne', 'ieq', 'ine',
    },
  ),
  CodeLanguage.batch: const _Rules(
    keywords: {
      'if', 'else', 'for', 'in', 'do', 'goto', 'call', 'set', 'setlocal', //
      'endlocal', 'echo', 'exit', 'not', 'exist', 'defined', 'errorlevel',
      'equ', 'neq', 'lss', 'leq', 'gtr', 'geq', 'shift', 'pause', 'start',
      'cd', 'pushd', 'popd', 'choice', 'title', 'cls', 'copy', 'del', 'move',
      'mkdir', 'md', 'rmdir', 'rd', 'type', 'off', 'on',
    },
    ignoreCase: true,
    quotes: '"',
    escape: '^',
    variables: _Variables.batch,
    lineStartComments: ['rem', '::'],
    labels: true,
  ),
  CodeLanguage.make: const _Rules(
    keywords: {
      'include', 'sinclude', 'define', 'endef', 'ifeq', 'ifneq', 'ifdef', //
      'ifndef', 'else', 'endif', 'export', 'unexport', 'override', 'vpath',
    },
    lineComments: ['#'],
    variables: _Variables.make,
    targets: true,
  ),
};
