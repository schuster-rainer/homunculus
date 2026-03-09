// Donjure Reader — extracted from evaluator.dart (nukata origin).
// Reads Lisp/Donjure source text and produces s-expression data structures.
//
// Extended to support Clojure-style syntax:
//   [1 2 3]     → DjVector
//   {:a 1}      → DjHashMap
//   #{1 2}      → DjHashSet
//   :foo        → DjKeyword (interned, self-evaluating)
//   @expr       → (deref expr)
//   #(+ % 1)    → (fn [%1] (+ %1 1))
//   #_form      → skip next form
//   #"pattern"  → RegExp

import 'dart:async';

import 'evaluator.dart';
import 'types.dart';

// Sentinel symbols for bracket delimiters (not interned as normal Syms).
final Sym _leftBracketSym = Sym("[");
final Sym _rightBracketSym = Sym("]");
final Sym _leftBraceSym = Sym("{");
final Sym _rightBraceSym = Sym("}");
final Sym _atSym = Sym("@");
final Sym _hashUnderscoreSym = Sym("#_");
final Sym _hashParenSym = Sym("#(");
final Sym _hashSetSym = Sym("#{");

// Sym for deref expansion.
final Sym _derefSym = Sym("deref");

/// Reader of Lisp/Donjure expressions.
class DonjureReader {
  final StreamIterator<String> _rf;
  final String? _sourceFile;
  var _token;
  Iterator<String> _tokens = <String>[].iterator;
  int _lineNo = 0;
  bool _erred = false;

  DonjureReader(this._rf, {String? sourceFile}) : _sourceFile = sourceFile;

  /// Creates a SourceLoc for the current position, or null if no file set.
  SourceLoc? _loc() =>
      _sourceFile != null ? SourceLoc(_sourceFile, _lineNo) : null;

  /// Reads a Lisp expression; returns #EOF if the input runs out normally.
  Future<Object?> read() async {
    try {
      await _readToken();
      return await _parseExpression();
    } on FormatException catch (ex) {
      _erred = true;
      throw EvalException("syntax error",
          "${ex.message} -- $_lineNo: ${_rf.current}", false);
    }
  }

  Future<Object?> _parseExpression() async {
    // ── Standard Lisp ──
    if (_token == leftParenSym) {
      await _readToken();
      return await _parseListBody();
    } else if (_token == singleQuoteSym) {
      await _readToken();
      return Cell(quoteSym, Cell(await _parseExpression(), null), _loc());
    } else if (_token == backQuoteSym) {
      await _readToken();
      return Cell(quasiquoteSym, Cell(await _parseExpression(), null), _loc());
    } else if (_token == commaSym) {
      await _readToken();
      return Cell(unquoteSym, Cell(await _parseExpression(), null), _loc());
    } else if (_token == commaAtSym) {
      await _readToken();
      return Cell(unquoteSplicingSym, Cell(await _parseExpression(), null), _loc());
    }
    // ── Donjure extensions ──
    else if (_token == _leftBracketSym) {
      return await _parseVector();
    } else if (_token == _leftBraceSym) {
      return await _parseMap();
    } else if (_token == _hashSetSym) {
      return await _parseSet();
    } else if (_token == _atSym) {
      // @expr → (deref expr)
      await _readToken();
      return Cell(_derefSym, Cell(await _parseExpression(), null), _loc());
    } else if (_token == _hashParenSym) {
      return await _parseAnonFn();
    } else if (_token == _hashUnderscoreSym) {
      // #_ skips the next form
      await _readToken();
      await _parseExpression(); // read and discard
      await _readToken();
      return await _parseExpression();
    } else if (_token is RegExp) {
      return _token;
    } else if (dotSym == _token || rightParenSym == _token) {
      throw FormatException('unexpected "$_token"');
    } else if (_token == _rightBracketSym || _token == _rightBraceSym) {
      throw FormatException('unexpected "$_token"');
    } else {
      return _token;
    }
  }

  /// Parses `[e1 e2 ...]` into a DjVector.
  Future<DjVector> _parseVector() async {
    final items = <Object?>[];
    await _readToken();
    while (_token != _rightBracketSym) {
      if (_token == #EOF) throw FormatException("unexpected EOF in vector");
      items.add(await _parseExpression());
      await _readToken();
    }
    return DjVector(items);
  }

  /// Parses `{k1 v1 k2 v2 ...}` into a DjHashMap.
  Future<DjHashMap> _parseMap() async {
    final entries = <Object, Object?>{};
    await _readToken();
    while (_token != _rightBraceSym) {
      if (_token == #EOF) throw FormatException("unexpected EOF in map");
      final key = await _parseExpression();
      await _readToken();
      if (_token == _rightBraceSym || _token == #EOF) {
        throw FormatException("map literal must have even number of forms");
      }
      final value = await _parseExpression();
      entries[key as Object] = value;
      await _readToken();
    }
    return DjHashMap(entries);
  }

  /// Parses `#{e1 e2 ...}` into a DjHashSet.
  Future<DjHashSet> _parseSet() async {
    final items = <Object?>{};
    await _readToken();
    while (_token != _rightBraceSym) {
      if (_token == #EOF) throw FormatException("unexpected EOF in set");
      items.add(await _parseExpression());
      await _readToken();
    }
    return DjHashSet(items);
  }

  /// Parses `#(body)` into `(fn [%1 ...] body)`.
  ///
  /// `%` or `%1` → first arg, `%2` → second arg, etc.
  /// Finds the max %N used and generates the parameter list.
  Future<Object?> _parseAnonFn() async {
    // Read body as a normal list (we're at '#(' so parse like '(')
    await _readToken();
    final body = await _parseListBody();

    // Scan the body for %N references to determine arity.
    int maxArg = 0;
    _scanForPercent(body, (n) {
      if (n > maxArg) maxArg = n;
    });
    if (maxArg == 0) maxArg = 1; // bare `%` means at least 1 arg

    // Replace bare `%` with `%1` in the body so parameter binding works.
    final normalizedBody = _replacePercentSyms(body);

    // Build parameter list as a Cell list: (%1 %2 ... %N)
    Cell? params;
    for (int i = maxArg; i >= 1; i--) {
      params = Cell(Sym('%$i'), params, _loc());
    }

    // nukata uses (lambda (args) body...), so wrap body in a Cell.
    return Cell(lambdaSym, Cell(params, Cell(normalizedBody, null)), _loc());
  }

  /// Replaces bare `%` with `%1` in the s-expression tree.
  Object? _replacePercentSyms(Object? expr) {
    if (expr is Sym && expr.name == '%') {
      return Sym('%1');
    } else if (expr is Cell) {
      final newCar = _replacePercentSyms(expr.car);
      final newCdr = _replacePercentSyms(expr.cdr);
      if (identical(newCar, expr.car) && identical(newCdr, expr.cdr)) {
        return expr;
      }
      return Cell(newCar, newCdr, expr.loc);
    }
    return expr;
  }

  /// Scans an s-expression tree for `%` and `%N` symbols.
  void _scanForPercent(Object? expr, void Function(int) onFound) {
    if (expr is Sym) {
      final name = expr.name;
      if (name == '%') {
        onFound(1);
      } else if (name.startsWith('%')) {
        final n = int.tryParse(name.substring(1));
        if (n != null) onFound(n);
      }
    } else if (expr is Cell) {
      _scanForPercent(expr.car, onFound);
      _scanForPercent(expr.cdr, onFound);
    }
  }

  Future<Cell?> _parseListBody() async {
    if (_token == #EOF) {
      throw FormatException("unexpected EOF");
    } else if (_token == rightParenSym) {
      return null;
    } else {
      var e1 = await _parseExpression();
      await _readToken();
      var e2;
      if (_token == dotSym) {
        await _readToken();
        e2 = await _parseExpression();
        await _readToken();
        if (_token != rightParenSym)
          throw FormatException('")" expected: $_token');
      } else {
        e2 = await _parseListBody();
      }
      return Cell(e1, e2, _loc());
    }
  }

  /// Reads the next token and sets it to [_token].
  Future _readToken() async {
    while (!_tokens.moveNext() || _erred) {
      _erred = false;
      _lineNo++;
      if (!await _rf.moveNext()) {
        _token = #EOF;
        return;
      }
      _tokens = _tokenPat.allMatches(_rf.current)
          .map((Match m) => m[1])
          .where((s) => s != null)
          .cast<String>()
          .iterator;
    }
    _token = _tokens.current;

    // ── Donjure: #"pattern" regex literal ──
    if ((_token as String).startsWith('#"')) {
      String s = _token;
      int n = s.length - 1;
      if (n < 2 || s[n] != '"') {
        throw FormatException("bad regex literal: '$s'");
      }
      s = s.substring(2, n); // strip #" and "
      _token = RegExp(s);
      return;
    }

    // ── Donjure dispatch tokens ──
    if (_token == '#(') { _token = _hashParenSym; return; }
    if (_token == '#{') { _token = _hashSetSym; return; }
    if (_token == '#_') { _token = _hashUnderscoreSym; return; }
    if (_token == '#') { _token = Sym('#'); return; }

    // ── Standard string handling ──
    if (_token is String && (_token as String).isNotEmpty && _token[0] == '"') {
      String s = _token;
      int n = s.length - 1;
      if (n < 1 || s[n] != '"')
        throw FormatException("bad string: '$s'");
      s = s.substring(1, n);
      s = s.replaceAllMapped(_escapePat, (Match m) {
        String key = m[1]!;
        return _escapes[key] ?? "\\$key";
      });
      _token = s;
      return;
    }

    // ── Donjure bracket tokens ──
    if (_token == '[') { _token = _leftBracketSym; return; }
    if (_token == ']') { _token = _rightBracketSym; return; }
    if (_token == '{') { _token = _leftBraceSym; return; }
    if (_token == '}') { _token = _rightBraceSym; return; }
    if (_token == '@') { _token = _atSym; return; }

    // ── Numbers, nil, t, keywords, symbols ──
    var num = tryParse(_token);
    if (num != null) {
      _token = num;
    } else if (_token == "nil") {
      _token = null;
    } else if (_token == "t") {
      _token = true;
    } else if (_token == "false") {
      _token = false;
    } else if (_token == "true") {
      _token = true;
    } else if ((_token as String).startsWith(':')) {
      // Donjure keyword: :foo or :ns/name
      _token = DjKeyword((_token as String).substring(1));
    } else {
      _token = Sym(_token);
    }
  }

  /// Tokenizer regex — extended to recognize [] {} @ # as single chars.
  /// The original nukata pattern: \s+|;.*$|("(\\\.?|.)*?"|,@?|[^()'`~"; \t]+|.)
  /// We add [] {} @ # as special single-character tokens.
  static final _tokenPat = RegExp(
    r"""\s+|;.*$|(#"(?:\\.|[^"])*?"|"(?:\\.|.)*?"|,@?|#_|#\{|#\(|[\[\]{}@#]|[^()\[\]{}@#'`~"; \t]+|.)""",
  );

  static final _escapePat = RegExp(r'\\(.)');

  static final Map<String, String> _escapes = <String, String>{
    "\\": "\\",
    '"': '"',
    "n": "\n", "r": "\r", "f": "\f", "b": "\b", "t": "\t", "v": "\v"
  };
}
