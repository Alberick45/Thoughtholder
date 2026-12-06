// Python and Arduino C for Robot Missions.
// Typed text is never executed: two tiny hand-written parsers turn it into the
// same block tree the editor builds, or into an error with a line number.
import 'arena_engine.dart';

class LangError implements Exception {
  final int line; // 1-based
  final String message;
  LangError(this.line, this.message);
  @override
  String toString() => 'Line $line: $message';
}

enum Lang { python, c }

const _pyConds = {
  'front_clear': Cond.pathClear,
  'item_ahead': Cond.itemAhead,
  'bin_ahead': Cond.binAhead,
  'holding': Cond.holding,
  'at_goal': Cond.onFinish,
  'bin_matches': Cond.binMatches,
  'crate_ahead': Cond.crateAhead,
  'spot_empty': Cond.spotEmpty,
};

const _cConds = {
  'frontClear': Cond.pathClear,
  'itemAhead': Cond.itemAhead,
  'binAhead': Cond.binAhead,
  'holding': Cond.holding,
  'atGoal': Cond.onFinish,
  'binMatches': Cond.binMatches,
  'crateAhead': Cond.crateAhead,
  'spotEmpty': Cond.spotEmpty,
};

const _pyCommands = ['forward', 'turn_left', 'turn_right', 'pick', 'drop'];
const _cCommands = ['forward', 'turnLeft', 'turnRight', 'pick', 'drop'];

String conditionName(Cond c, Lang lang) {
  final map = lang == Lang.python ? _pyConds : _cConds;
  return map.entries.firstWhere((e) => e.value == c).key;
}

int _distance(String a, String b) {
  final dp = List.generate(a.length + 1, (i) => List<int>.filled(b.length + 1, 0));
  for (var i = 0; i <= a.length; i++) {
    dp[i][0] = i;
  }
  for (var j = 0; j <= b.length; j++) {
    dp[0][j] = j;
  }
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      dp[i][j] = [dp[i - 1][j] + 1, dp[i][j - 1] + 1, dp[i - 1][j - 1] + cost].reduce((x, y) => x < y ? x : y);
    }
  }
  return dp[a.length][b.length];
}

String _suggest(String word, Iterable<String> options) {
  String? best;
  var bestD = 3;
  for (final o in options) {
    final d = _distance(word.toLowerCase(), o.toLowerCase());
    if (d < bestD) {
      bestD = d;
      best = o;
    }
  }
  return best == null ? '' : ' Did you mean $best?';
}

/// Parses [source] into a program. Throws [LangError] with a line number.
List<Node> parseProgram(String source, Lang lang) {
  if (source.length > ArenaLimits.maxSourceChars) {
    throw LangError(1, 'The program is longer than ${ArenaLimits.maxSourceChars} characters.');
  }
  return lang == Lang.python ? _PyParser(source).parse() : _CParser(source).parse();
}

// ----------------------------------------------------------------- Python

class _PyLine {
  final int no;
  final int indent;
  final String text;
  _PyLine(this.no, this.indent, this.text);
}

class _PyParser {
  final List<_PyLine> lines = [];
  int pos = 0;

  _PyParser(String source) {
    final raw = source.split('\n');
    for (var i = 0; i < raw.length; i++) {
      var l = raw[i].replaceAll('\r', '');
      final hash = l.indexOf('#');
      if (hash >= 0) l = l.substring(0, hash);
      if (l.trim().isEmpty) continue;
      var indent = 0;
      for (final ch in l.split('')) {
        if (ch == ' ') {
          indent++;
        } else if (ch == '\t') {
          indent += 4;
        } else {
          break;
        }
      }
      lines.add(_PyLine(i + 1, indent, l.trim()));
    }
  }

  List<Node> parse() {
    final out = _clean(_block(lines.isEmpty ? 0 : lines.first.indent));
    if (pos < lines.length) throw LangError(lines[pos].no, 'Unexpected indentation.');
    return out;
  }

  List<Node> _block(int indent) {
    final out = <Node>[];
    while (pos < lines.length && lines[pos].indent == indent) {
      final l = lines[pos];
      if (l.text.startsWith('elif ') || l.text == 'else:' || l.text.startsWith('else:')) {
        throw LangError(l.no, '"${l.text.split(' ').first.replaceAll(':', '')}" needs an "if" before it.');
      }
      out.add(_statement(l, indent));
    }
    if (pos < lines.length && lines[pos].indent > indent) {
      throw LangError(lines[pos].no, 'Unexpected indentation.');
    }
    return out;
  }

  List<Node> _body(_PyLine head, int indent) {
    pos++;
    if (pos >= lines.length || lines[pos].indent <= indent) {
      throw LangError(head.no, 'Nothing is indented under "${head.text}". Add a step or write pass.');
    }
    final inner = lines[pos].indent;
    final body = _block(inner);
    return body;
  }

  Cond _cond(String text, int no, {required bool allowNot, required void Function(bool) setNeg}) {
    var t = text.trim();
    var neg = false;
    if (t.startsWith('not ')) {
      neg = true;
      t = t.substring(4).trim();
    }
    if (!t.endsWith('()')) throw LangError(no, 'Write a sensor like front_clear().');
    final name = t.substring(0, t.length - 2).trim();
    final c = _pyConds[name];
    if (c == null) throw LangError(no, 'Unknown sensor "$name".${_suggest(name, _pyConds.keys)}');
    setNeg(neg);
    return c;
  }

  Node _statement(_PyLine l, int indent) {
    final t = l.text;
    if (t == 'pass') {
      pos++;
      return Repeat(1); // placeholder removed below
    }
    if (t.startsWith('for ')) {
      final m = RegExp(r'^for\s+\w+\s+in\s+range\(\s*(\d+)\s*\)\s*:$').firstMatch(t);
      if (m == null) throw LangError(l.no, 'Write loops like: for _ in range(4):');
      final n = int.parse(m.group(1)!);
      if (n < 1 || n > ArenaLimits.maxRepeat) throw LangError(l.no, 'range() can be 1 to ${ArenaLimits.maxRepeat}.');
      return Repeat(n, _clean(_body(l, indent)));
    }
    if (t.startsWith('while ')) {
      if (!t.endsWith(':')) throw LangError(l.no, 'A while line must end with a colon.');
      var neg = false;
      final c = _cond(t.substring(6, t.length - 1), l.no, allowNot: true, setNeg: (v) => neg = v);
      // "while not sensor()" repeats until the sensor is true.
      return Until(c, negate: !neg, body: _clean(_body(l, indent)));
    }
    if (t.startsWith('if ')) {
      return _if(l, indent);
    }
    final m = RegExp(r'^(\w+)\(\s*(\d*)\s*\)$').firstMatch(t);
    if (m == null) throw LangError(l.no, 'I cannot read "$t". Try a command like forward(1).');
    final name = m.group(1)!;
    final arg = m.group(2)!;
    pos++;
    switch (name) {
      case 'forward':
        final n = arg.isEmpty ? 1 : int.parse(arg);
        if (n < 1 || n > ArenaLimits.maxForward) throw LangError(l.no, 'forward() takes 1 to ${ArenaLimits.maxForward}.');
        return Act(ActKind.forward, n);
      case 'turn_left':
        return Act(ActKind.left);
      case 'turn_right':
        return Act(ActKind.right);
      case 'pick':
        return Act(ActKind.pick);
      case 'drop':
        return Act(ActKind.drop);
    }
    throw LangError(l.no, 'Unknown command "$name".${_suggest(name, _pyCommands)}');
  }

  Node _if(_PyLine l, int indent) {
    final t = l.text;
    if (!t.endsWith(':')) throw LangError(l.no, 'An if line must end with a colon.');
    final head = t.startsWith('elif ') ? t.substring(5, t.length - 1) : t.substring(3, t.length - 1);
    var neg = false;
    final c = _cond(head, l.no, allowNot: true, setNeg: (v) => neg = v);
    final then = _clean(_body(l, indent));
    final node = If(c, negate: neg, then: then);
    if (pos < lines.length && lines[pos].indent == indent) {
      final nx = lines[pos];
      if (nx.text.startsWith('elif ')) {
        node.orElse.add(_if(nx, indent));
      } else if (nx.text == 'else:') {
        node.orElse.addAll(_clean(_body(nx, indent)));
      }
    }
    return node;
  }

  /// `pass` becomes an empty repeat marker; strip them.
  List<Node> _clean(List<Node> list) => [
        for (final n in list)
          if (!(n is Repeat && n.times == 1 && n.body.isEmpty)) n
      ];
}

// ------------------------------------------------------------------- C

class _Tok {
  final String t;
  final int line;
  _Tok(this.t, this.line);
}

class _CParser {
  final List<_Tok> toks = [];
  int p = 0;
  _CParser(String src) {
    var line = 1;
    var i = 0;
    while (i < src.length) {
      final ch = src[i];
      if (ch == '\n') {
        line++;
        i++;
      } else if (ch == ' ' || ch == '\t' || ch == '\r') {
        i++;
      } else if (src.startsWith('//', i)) {
        while (i < src.length && src[i] != '\n') {
          i++;
        }
      } else if (src.startsWith('/*', i)) {
        final end = src.indexOf('*/', i + 2);
        if (end < 0) throw LangError(line, 'A /* comment is never closed.');
        line += '\n'.allMatches(src.substring(i, end)).length;
        i = end + 2;
      } else if (RegExp(r'[A-Za-z_]').hasMatch(ch)) {
        var j = i;
        while (j < src.length && RegExp(r'[A-Za-z0-9_]').hasMatch(src[j])) {
          j++;
        }
        toks.add(_Tok(src.substring(i, j), line));
        i = j;
      } else if (RegExp(r'[0-9]').hasMatch(ch)) {
        var j = i;
        while (j < src.length && RegExp(r'[0-9]').hasMatch(src[j])) {
          j++;
        }
        toks.add(_Tok(src.substring(i, j), line));
        i = j;
      } else if (src.startsWith('++', i) || src.startsWith('<=', i)) {
        toks.add(_Tok(src.substring(i, i + 2), line));
        i += 2;
      } else if ('(){};<=!'.contains(ch)) {
        toks.add(_Tok(ch, line));
        i++;
      } else {
        throw LangError(line, 'I do not understand the character "$ch".');
      }
    }
  }

  bool get atEnd => p >= toks.length;
  _Tok get cur => toks[p];
  int get _line => atEnd ? (toks.isEmpty ? 1 : toks.last.line) : cur.line;

  bool _is(String s) => !atEnd && cur.t == s;

  void _expect(String s) {
    if (!_is(s)) throw LangError(_line, 'Expected "$s".');
    p++;
  }

  List<Node> parse() {
    // Optional boilerplate: setup() and loop() are ignored, mission() is the program.
    final hasFns = toks.any((t) => t.t == 'void');
    if (!hasFns) return _statements(untilBrace: false);
    List<Node> out = [];
    while (!atEnd) {
      _expect('void');
      final name = cur.t;
      p++;
      _expect('(');
      _expect(')');
      _expect('{');
      final body = _statements(untilBrace: true);
      _expect('}');
      if (name == 'mission') out = body;
    }
    return out;
  }

  List<Node> _statements({required bool untilBrace}) {
    final out = <Node>[];
    while (!atEnd && !(untilBrace && _is('}'))) {
      out.add(_statement());
    }
    return out;
  }

  List<Node> _blockBody() {
    _expect('{');
    final body = _statements(untilBrace: true);
    _expect('}');
    return body;
  }

  Cond _condition() {
    var neg = false;
    if (_is('!')) {
      neg = true;
      p++;
    }
    if (atEnd) throw LangError(_line, 'Expected a sensor.');
    final name = cur.t;
    final line = cur.line;
    final c = _cConds[name];
    if (c == null) throw LangError(line, 'Unknown sensor "$name".${_suggest(name, _cConds.keys)}');
    p++;
    _expect('(');
    _expect(')');
    _lastNeg = neg;
    return c;
  }

  bool _lastNeg = false;

  Node _statement() {
    final line = cur.line;
    final word = cur.t;
    if (word == 'for') {
      p++;
      _expect('(');
      if (_is('int')) p++;
      if (atEnd) throw LangError(line, 'Write loops like: for (int i = 0; i < 4; i++)');
      p++; // variable
      _expect('=');
      if (atEnd || cur.t != '0') throw LangError(line, 'Count from 0, like: for (int i = 0; i < 4; i++)');
      p++;
      _expect(';');
      p++; // variable
      var le = false;
      if (_is('<=')) {
        le = true;
        p++;
      } else {
        _expect('<');
      }
      if (atEnd || int.tryParse(cur.t) == null) throw LangError(line, 'Use a number, like: i < 4');
      var n = int.parse(cur.t);
      if (le) n++;
      p++;
      _expect(';');
      p++; // variable
      _expect('++');
      _expect(')');
      if (n < 1 || n > ArenaLimits.maxRepeat) throw LangError(line, 'A loop can run 1 to ${ArenaLimits.maxRepeat} times.');
      return Repeat(n, _blockBody());
    }
    if (word == 'while') {
      p++;
      _expect('(');
      final c = _condition();
      final neg = _lastNeg;
      _expect(')');
      return Until(c, negate: !neg, body: _blockBody());
    }
    if (word == 'if') {
      return _if();
    }
    p++;
    if (!_is('(')) throw LangError(line, 'Unknown command "$word".${_suggest(word, _cCommands)}');
    p++;
    var n = 1;
    if (!atEnd && int.tryParse(cur.t) != null) {
      n = int.parse(cur.t);
      p++;
    }
    _expect(')');
    if (!_is(';')) throw LangError(line, 'Every command ends with a semicolon ( ; ).');
    p++;
    switch (word) {
      case 'forward':
        if (n < 1 || n > ArenaLimits.maxForward) throw LangError(line, 'forward() takes 1 to ${ArenaLimits.maxForward}.');
        return Act(ActKind.forward, n);
      case 'turnLeft':
        return Act(ActKind.left);
      case 'turnRight':
        return Act(ActKind.right);
      case 'pick':
        return Act(ActKind.pick);
      case 'drop':
        return Act(ActKind.drop);
    }
    throw LangError(line, 'Unknown command "$word".${_suggest(word, _cCommands)}');
  }

  Node _if() {
    p++; // if
    _expect('(');
    final c = _condition();
    final neg = _lastNeg;
    _expect(')');
    final node = If(c, negate: neg, then: _blockBody());
    if (_is('else')) {
      p++;
      if (_is('if')) {
        node.orElse.add(_if());
      } else {
        node.orElse.addAll(_blockBody());
      }
    }
    return node;
  }
}

// ---------------------------------------------------------- blocks to text

/// Writes the block program as Python or Arduino C ("Start from my blocks").
String programToText(List<Node> program, Lang lang) {
  final b = StringBuffer();
  if (lang == Lang.c) b.writeln('void mission() {');
  void walk(List<Node> list, int depth) {
    final pad = '  ' * depth;
    if (list.isEmpty && lang == Lang.python) b.writeln('${pad}pass');
    for (final n in list) {
      switch (n) {
        case Act a:
          final name = switch (a.kind) {
            ActKind.forward => 'forward(${a.n})',
            ActKind.left => lang == Lang.python ? 'turn_left()' : 'turnLeft()',
            ActKind.right => lang == Lang.python ? 'turn_right()' : 'turnRight()',
            ActKind.pick => 'pick()',
            ActKind.drop => 'drop()',
          };
          b.writeln('$pad$name${lang == Lang.c ? ';' : ''}');
        case Repeat r:
          if (lang == Lang.python) {
            b.writeln('${pad}for _ in range(${r.times}):');
            walk(r.body, depth + 1);
          } else {
            b.writeln('${pad}for (int i = 0; i < ${r.times}; i++) {');
            walk(r.body, depth + 1);
            b.writeln('$pad}');
          }
        case Until u:
          // Until X  ==  while not X;  until not X  ==  while X.
          final name = conditionName(u.cond, lang);
          if (lang == Lang.python) {
            b.writeln('${pad}while ${u.negate ? '' : 'not '}$name():');
            walk(u.body, depth + 1);
          } else {
            b.writeln('${pad}while (${u.negate ? '' : '!'}$name()) {');
            walk(u.body, depth + 1);
            b.writeln('$pad}');
          }
        case If i:
          final name = conditionName(i.cond, lang);
          if (lang == Lang.python) {
            b.writeln('${pad}if ${i.negate ? 'not ' : ''}$name():');
            walk(i.then, depth + 1);
            if (i.orElse.isNotEmpty) {
              b.writeln('${pad}else:');
              walk(i.orElse, depth + 1);
            }
          } else {
            b.writeln('${pad}if (${i.negate ? '!' : ''}$name()) {');
            walk(i.then, depth + 1);
            if (i.orElse.isNotEmpty) {
              b.writeln('$pad} else {');
              walk(i.orElse, depth + 1);
            }
            b.writeln('$pad}');
          }
        default:
          break;
      }
    }
  }

  walk(program, lang == Lang.c ? 1 : 0);
  if (lang == Lang.c) b.writeln('}');
  return b.toString();
}
