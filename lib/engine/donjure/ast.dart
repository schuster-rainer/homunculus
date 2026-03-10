// Shared AST types for the Donjure engine.
// Extracted from evaluator.dart to break circular dependencies.
// evaluator.dart re-exports this file for backward compatibility.

import "dart:async";
import "dart:convert";

import 'types.dart';

// ══════════════════════════════════════════════════════════════════════
// Arithmetic
// ══════════════════════════════════════════════════════════════════════

const intBits = 63; // 53 for dart2js

/// Converts [a] into an int if possible.
normalize(BigInt a) => (a.bitLength <= intBits) ? a.toInt() : a;

/// Is [a] a number?
bool isNumber(a) => a is num || a is BigInt;

/// Calculates [a] + [b].
add(a, b) {
  if (a is int) {
    if (b is int) {
      if (a.bitLength < intBits && b.bitLength < intBits) {
        return a + b;
      } else {
        return normalize(BigInt.from(a) + BigInt.from(b));
      }
    } else if (b is double) {
      return a + b;
    } else if (b is BigInt) {
      return normalize(BigInt.from(a) + b);
    }
  } else if (a is double) {
    if (b is num) {
      return a + b;
    } else if (b is BigInt) {
      return a + b.toDouble();
    }
  } else if (a is BigInt) {
    if (b is int) {
      return normalize(a + BigInt.from(b));
    } else if (b is double) {
      return a.toDouble() + b;
    } else if (b is BigInt) {
      return normalize(a + b);
    }
  }
  throw ArgumentError("$a, $b");
}

/// Calculates [a] - [b].
subtract(a, b) {
  if (a is int) {
    if (b is int) {
      if (a.bitLength < intBits && b.bitLength < intBits) {
        return a - b;
      } else {
        return normalize(BigInt.from(a) - BigInt.from(b));
      }
    } else if (b is double) {
      return a - b;
    } else if (b is BigInt) {
      return normalize(BigInt.from(a) - b);
    }
  } else if (a is double) {
    if (b is num) {
      return a - b;
    } else if (b is BigInt) {
      return a - b.toDouble();
    }
  } else if (a is BigInt) {
    if (b is int) {
      return normalize(a - BigInt.from(b));
    } else if (b is double) {
      return a.toDouble() - b;
    } else if (b is BigInt) {
      return normalize(a - b);
    }
  }
  throw ArgumentError("$a, $b");
}

/// Compares [a] and [b].
/// Returns -1, 0 or 1 as [a] is less than, equal to, or greater than [b].
num compare(a, b) {
  if (a is int) {
    if (b is int) {
      if (a.bitLength < intBits && b.bitLength < intBits) {
        return (a - b).sign;
      } else {
        return (BigInt.from(a) - BigInt.from(b)).sign;
      }
    } else if (b is double) {
      return (a - b).sign;
    } else if (b is BigInt) {
      return (BigInt.from(a) - b).sign;
    }
  } else if (a is double) {
    if (b is num) {
      return (a - b).sign;
    } else if (b is BigInt) {
      return (a - b.toDouble()).sign;
    }
  } else if (a is BigInt) {
    if (b is int) {
      return (a - BigInt.from(b)).sign;
    } else if (b is double) {
      return (a.toDouble() - b).sign;
    } else if (b is BigInt) {
      return (a - b).sign;
    }
  }
  throw ArgumentError("$a, $b");
}

/// Calculates [a] * [b].
multiply(a, b) {
  if (a is int) {
    if (b is int) {
      if (a.bitLength + b.bitLength < intBits) {
        return a * b;
      } else {
        return normalize(BigInt.from(a) * BigInt.from(b));
      }
    } else if (b is double) {
      return a * b;
    } else if (b is BigInt) {
      return BigInt.from(a) * b;
    }
  } else if (a is double) {
    if (b is num) {
      return a * b;
    } else if (b is BigInt) {
      return a * b.toDouble();
    }
  } else if (a is BigInt) {
    if (b is int) {
      return a * BigInt.from(b);
    } else if (b is double) {
      return a.toDouble() * b;
    } else if (b is BigInt) {
      return a * b;
    }
  }
  throw ArgumentError("$a, $b");
}

/// Calculates [a] / [b] (rounded quotient).
double divide(a, b) {
  if (a is int) {
    if (b is num) {
      return a / b;
    } else if (b is BigInt) {
      return BigInt.from(a) / b;
    }
  } else if (a is double) {
    if (b is num) {
      return a / b;
    } else if (b is BigInt) {
      return a / b.toDouble();
    }
  } else if (a is BigInt) {
    if (b is int) {
      return a / BigInt.from(b);
    } else if (b is double) {
      return a.toDouble() / b;
    } else if (b is BigInt) {
      return a / b;
    }
  }
  throw ArgumentError("$a, $b");
}

/// Calculates the quotient of [a] and [b].
quotient(a, b) {
  if (a is int) {
    if (b is num) {
      return a ~/ b;
    } else if (b is BigInt) {
      return normalize(BigInt.from(a) ~/ b);
    }
  } else if (a is double) {
    if (b is num) {
      return a ~/ b;
    } else if (b is BigInt) {
      return a ~/ b.toDouble();
    }
  } else if (a is BigInt) {
    if (b is int) {
      return normalize(a ~/ BigInt.from(b));
    } else if (b is double) {
      return a.toDouble() ~/ b;
    } else if (b is BigInt) {
      return normalize(a ~/ b);
    }
  }
  throw ArgumentError("$a, $b");
}

/// Calculates the remainder of the quotient of [a] and [b].
remainder(a, b) {
  if (a is int) {
    if (b is num) {
      return a.remainder(b);
    } else if (b is BigInt) {
      return normalize(BigInt.from(a).remainder(b));
    }
  } else if (a is double) {
    if (b is num) {
      return a.remainder(b);
    } else if (b is BigInt) {
      return a.remainder(b.toDouble());
    }
  } else if (a is BigInt) {
    if (b is int) {
      return normalize(a.remainder(BigInt.from(b)));
    } else if (b is double) {
      return a.toDouble().remainder(b);
    } else if (b is BigInt) {
      return normalize(a.remainder(b));
    }
  }
  throw ArgumentError("$a, $b");
}

/// Tries to parse a string as an int, a BigInt or a double.
/// Returns null if [s] was not parsed successfully.
tryParse(String s) {
  var r = BigInt.tryParse(s);
  return (r == null) ? double.tryParse(s) : normalize(r);
}

// ══════════════════════════════════════════════════════════════════════
// Core types
// ══════════════════════════════════════════════════════════════════════

/// Source location for .dnj coverage tracking.
class SourceLoc {
  final String file;
  final int line;
  const SourceLoc(this.file, this.line);
  @override
  String toString() => '$file:$line';
}

/// Cons cell
class Cell {
  var car;
  var cdr;
  SourceLoc? loc;

  Cell(this.car, this.cdr, [this.loc]);
  @override
  String toString() => "($car . $cdr)";

  /// Length as a list
  int get length => foldl(0, this, (i, e) => i + 1);
}

/// mapcar((a b c), fn) => (fn(a) fn(b) fn(c))
Cell? mapcar(Cell? j, fn(x)) {
  if (j == null) return null;
  var a = fn(j.car);
  var d = j.cdr;
  if (d is Cell) d = mapcar(d, fn);
  if (identical(j.car, a) && identical(j.cdr, d)) return j;
  return Cell(a, d, j.loc);
}

/// foldl(x, (a b c), fn) => fn(fn(fn(x, a), b), c)
foldl(x, Cell? j, fn(y, z)) {
  while (j != null) {
    x = fn(x, j.car);
    j = j.cdr;
  }
  return x;
}

/// Gets cdr of list [x] as a Cell or null.
Cell? cdrCell(Cell x) {
  var k = x.cdr;
  if (k is Cell)
    return k;
  else if (k == null)
    return null;
  else
    throw EvalException("proper list expected", x);
}

/// Lisp symbol
class Sym {
  final String name;

  /// Constructs a symbol that is not interned.
  Sym.internal(this.name);

  @override
  String toString() => name;
  @override
  int get hashCode => name.hashCode; // Key to Speed for Dart

  /// The table of interned symbols
  static final Map<String, Sym> table = {};

  /// Constructs an interned symbol.
  /// Constructs a [Keyword] if [isKeyword] holds.
  factory Sym(String name, [bool isKeyword = false]) {
    var result = table[name];
    assert(result == null || !isKeyword);
    if (result == null) {
      result = isKeyword ? new Keyword.internal(name) : new Sym.internal(name);
      table[name] = result;
    }
    return result;
  }

  /// Is it interned?
  bool get isInterned => identical(this, table[name]);
}

/// Expression keyword (special form marker — will be removed in Phase 2)
class Keyword extends Sym {
  Keyword.internal(String name) : super.internal(name);
  factory Keyword(String name) => Sym(name, true) as Keyword;
}

// ══════════════════════════════════════════════════════════════════════
// Sentinel symbols
// ══════════════════════════════════════════════════════════════════════

// Reader symbols
final Sym backQuoteSym = Sym("`");
final Sym commaAtSym = Sym(",@");
final Sym commaSym = Sym(",");
final Sym dotSym = Sym(".");
final Sym leftParenSym = Sym("(");
final Sym rightParenSym = Sym(")");
final Sym singleQuoteSym = Sym("'");

// Quasiquote symbols
final Sym appendSym = Sym("append");
final Sym consSym = Sym("cons");
final Sym listSym = Sym("list");
final Sym restSym = Sym("&rest");
final Sym unquoteSym = Sym("unquote");
final Sym unquoteSplicingSym = Sym("unquote-splicing");

// Special form keywords (nukata heritage)
final Sym condSym = Keyword("cond");
final Sym lambdaSym = Keyword("lambda");
final Sym macroSym = Keyword("macro");
final Sym prognSym = Keyword("progn");
final Sym quasiquoteSym = Keyword("quasiquote");
final Sym quoteSym = Keyword("quote");
final Sym setqSym = Keyword("setq");

// Donjure special form keywords
final Sym defSym = Keyword("def");
final Sym doSym = Keyword("do");
final Sym fnSym = Keyword("fn");
final Sym letSym = Keyword("let");
final Sym loopSym = Keyword("loop");
final Sym recurSym = Keyword("recur");
final Sym trySym = Keyword("try");
final Sym catchSym = Sym("catch");

// Quasiquote vector support
final Sym vecSym = Sym("vec");

// ══════════════════════════════════════════════════════════════════════
// Function hierarchy
// ══════════════════════════════════════════════════════════════════════

/// Forward reference to Interp — needed by Func.evalFrame and friends.
/// Set by evaluator.dart when Interp is defined.
typedef InterpEval = dynamic Function(dynamic x, Cell? env);

/// Common base class of Lisp functions
abstract class Func {
  /// Number of arguments, made negative if the function has &rest
  final int carity;

  int get arity => (carity < 0) ? -carity : carity;
  bool get hasRest => (carity < 0);
  int get fixedArgs => (carity < 0) ? -carity - 1 : carity;

  Func(this.carity);

  /// Makes a frame for local variables from a list of actual arguments.
  List makeFrame(Cell? arg) {
    List frame = List.filled(arity, null);
    int n = fixedArgs;
    int i;
    for (i = 0; i < n && arg != null; i++) {
      frame[i] = arg.car;
      arg = cdrCell(arg);
    }
    if (i != n || (arg != null && !hasRest))
      throw EvalException("arity not matched", this);
    if (hasRest) frame[n] = arg;
    return frame;
  }

  /// Evaluates each expression in a frame.
  /// Takes an eval function to avoid circular dependency on Interp.
  void evalFrame(List frame, InterpEval eval, Cell? env) {
    int n = fixedArgs;
    for (int i = 0; i < n; i++) frame[i] = eval(frame[i], env);
    if (hasRest && frame[n] is Cell) {
      Cell? z;
      Cell? y;
      for (Cell? j = frame[n]; j != null; j = cdrCell(j)) {
        var e = eval(j.car, env);
        Cell x = Cell(e, null);
        if (z == null)
          z = x;
        else
          y!.cdr = x;
        y = x;
      }
      frame[n] = z;
    }
  }
}

/// Common base class of functions which are defined with Lisp expressions
abstract class DefinedFunc extends Func {
  /// Lisp list as the function body
  final Cell body;

  DefinedFunc(int carity, this.body) : super(carity);
}

/// Common function type which represents any factory method of DefinedFunc
typedef DefinedFunc FuncFactory(int cariy, Cell? body, Cell? env);

/// Compiled macro expression
class Macro extends DefinedFunc {
  Macro(int carity, Cell body) : super(carity, body);
  @override
  String toString() => "#<macro:$carity:${str(body)}>";

  /// Expands the macro with a list of actual arguments.
  expandWith(InterpEval eval, Cell? arg) {
    List frame = makeFrame(arg);
    Cell? env = Cell(frame, null);
    var x = null;
    for (Cell? j = body; j != null; j = cdrCell(j)) x = eval(j.car, env);
    return x;
  }

  static DefinedFunc make(int carity, Cell? body, Cell? env) {
    assert(env == null);
    return Macro(carity, body!);
  }
}

/// Compiled lambda expression (Within another function)
class Lambda extends DefinedFunc {
  Lambda(int carity, Cell body) : super(carity, body);
  @override
  String toString() => "#<lambda:$carity:${str(body)}>";

  static DefinedFunc make(int carity, Cell? body, Cell? env) {
    assert(env == null);
    return Lambda(carity, body!);
  }
}

/// Compiled lambda expression (Closure with environment)
class Closure extends DefinedFunc {
  /// The environment of the closure
  final Cell? env;

  Closure(int carity, Cell body, this.env) : super(carity, body);
  Closure.from(Lambda x, Cell? env) : this(x.carity, x.body, env);
  @override
  String toString() => "#<closure:$carity:${str(env)}:${str(body)}>";

  /// Makes an environment to evaluate the body from a list of actual args.
  Cell makeEnv(InterpEval eval, Cell? arg, Cell? interpEnv) {
    List frame = makeFrame(arg);
    evalFrame(frame, eval, interpEnv);
    return Cell(frame, env);
  }

  static DefinedFunc make(int carity, Cell? body, Cell? env) =>
      Closure(carity, body!, env);
}

/// Function type which represents any built-in function body
typedef BuiltInFuncBody(List frame);

/// Built-in function
class BuiltInFunc extends Func {
  final String name;
  final BuiltInFuncBody body;

  BuiltInFunc(this.name, int carity, this.body) : super(carity);
  @override
  String toString() => "#<$name:$carity>";

  /// Invokes the built-in function with a list of actual arguments.
  evalWith(InterpEval eval, Cell? arg, Cell? interpEnv) {
    List frame = makeFrame(arg);
    evalFrame(frame, eval, interpEnv);
    try {
      return body(frame);
    } on EvalException {
      rethrow;
    } on RecurSignal {
      rethrow;
    } catch (ex) {
      throw EvalException("$ex -- $name", frame);
    }
  }
}

/// Bound variable in a compiled lambda/macro expression
class Arg {
  final int level;
  final int offset;
  final Sym symbol;

  Arg(this.level, this.offset, this.symbol);
  @override
  String toString() => "#$level:$offset:$symbol";

  /// Sets a value [x] to the location corresponding to the variable in [env].
  void setValue(x, Cell? env) {
    for (int i = 0; i < level; i++) env = env!.cdr;
    env!.car[offset] = x;
  }

  /// Gets a value from the location corresponding to the variable in [env].
  getValue(Cell? env) {
    for (int i = 0; i < level; i++) env = env!.cdr;
    return env!.car[offset];
  }
}

// ══════════════════════════════════════════════════════════════════════
// Exceptions
// ══════════════════════════════════════════════════════════════════════

/// Exception in evaluation
class EvalException implements Exception {
  final String message;
  final List<String> trace = [];

  EvalException(String msg, Object x, [bool quoteString = true])
    : message = msg + ": " + str(x, quoteString);

  @override
  String toString() {
    var s = "EvalException: $message";
    for (String line in trace) s += "\n\t$line";
    return s;
  }
}

/// Exception which indicates an absence of a variable
class NotVariableException extends EvalException {
  NotVariableException(x) : super("variable expected", x);
}

/// Exception thrown by user (throw expr) — preserves original value for catch.
class UserThrowException extends EvalException {
  final Object? thrownValue;
  UserThrowException(this.thrownValue) : super("throw", thrownValue ?? "nil");
}

// ══════════════════════════════════════════════════════════════════════
// String representation
// ══════════════════════════════════════════════════════════════════════

final Map<Object, String> _quotes = {
  quoteSym: "'",
  quasiquoteSym: "`",
  unquoteSym: ",",
  unquoteSplicingSym: ",@",
};

/// Makes a string representation of a Lisp expression
String str(x, [bool quoteString = true, int? count, Set<Cell>? printed]) {
  if (x == null) {
    return "nil";
  } else if (x == true) {
    return "t";
  } else if (x is Cell) {
    if (_quotes.containsKey(x.car) && x.cdr is Cell) {
      if (x.cdr.cdr == null)
        return _quotes[x.car]! + str(x.cdr.car, true, count, printed);
    }
    return "(" + _strListBody(x, count, printed) + ")";
  } else if (x is String) {
    if (!quoteString) return x;
    var bf = StringBuffer('"');
    for (int ch in x.runes)
      switch (ch) {
        case 0x08:
          bf.write(r"\b");
          break;
        case 0x09:
          bf.write(r"\t");
          break;
        case 0x0A:
          bf.write(r"\n");
          break;
        case 0x0B:
          bf.write(r"\v");
          break;
        case 0x0C:
          bf.write(r"\f");
          break;
        case 0x0D:
          bf.write(r"\r");
          break;
        case 0x22:
          bf.write(r'\"');
          break;
        case 0x5C:
          bf.write(r"\\");
          break;
        default:
          bf.writeCharCode(ch);
          break;
      }
    bf.write('"');
    return bf.toString();
  } else if (x is List) {
    var s = x.map((e) => str(e, true, count, printed)).join(", ");
    return "[$s]";
  } else if (x is Sym) {
    if (x.isInterned) return x.name;
    return "#:$x";
  } else {
    return "$x";
  }
}

/// Makes a string representation of a list omitting its "(" and ")".
String _strListBody(Cell x, int? _count, Set<Cell>? _printed) {
  var printed = _printed ?? Set<Cell>();
  var count = _count ?? 4;
  var s = <String>[];
  var y;
  for (y = x; y is Cell; y = y.cdr) {
    if (printed.add(y)) {
      count = 4;
    } else {
      count--;
      if (count < 0) {
        s.add("...");
        return s.join(" ");
      }
    }
    s.add(str(y.car, true, count, printed));
  }
  if (y != null) {
    s.add(".");
    s.add(str(y, true, count, printed));
  }
  for (y = x; y is Cell; y = y.cdr) printed.remove(y);
  return s.join(" ");
}

// ══════════════════════════════════════════════════════════════════════
// Quasiquote expansion
// ══════════════════════════════════════════════════════════════════════

/// Expands [x] of any quasi-quotation `x into the equivalent S-expression.
qqExpand(x) {
  return _qqExpand0(x, 0);
}

_qqExpand0(x, int level) {
  if (x is Cell) {
    if (x.car == unquoteSym) {
      if (level == 0) return x.cdr.car;
    }
    Cell t = _qqExpand1(x, level);
    if (t.car is Cell && t.cdr == null) {
      Cell k = t.car;
      if (k.car == listSym || k.car == consSym) return k;
    }
    return Cell(appendSym, t);
  } else if (x is DjVector) {
    bool hasUnquote = false;
    for (int i = 0; i < x.length; i++) {
      var elem = x[i];
      if (elem is Cell &&
          (elem.car == unquoteSym || elem.car == unquoteSplicingSym)) {
        hasUnquote = true;
        break;
      }
    }
    if (!hasUnquote) {
      return qqQuote(x);
    }
    Cell? virtualList;
    for (int i = x.length - 1; i >= 0; i--) {
      virtualList = Cell(x[i], virtualList);
    }
    if (virtualList == null) return qqQuote(x);
    Cell t = _qqExpand1(virtualList, level);
    Object? inner;
    if (t.car is Cell && t.cdr == null) {
      Cell k = t.car;
      if (k.car == listSym || k.car == consSym) {
        inner = k;
      } else {
        inner = Cell(appendSym, t);
      }
    } else {
      inner = Cell(appendSym, t);
    }
    return Cell(vecSym, Cell(inner, null));
  } else {
    return qqQuote(x);
  }
}

/// Quotes [x] so that the result evaluates to [x].
qqQuote(x) =>
    (x is Sym ||
        x is Cell ||
        x is DjVector ||
        x is DjHashMap ||
        x is DjHashSet ||
        x is DjAtom)
    ? Cell(quoteSym, Cell(x, null))
    : x;

Cell _qqExpand1(x, int level) {
  if (x is Cell) {
    if (x.car == unquoteSym) {
      if (level == 0) return x.cdr;
      level--;
    } else if (x.car == quasiquoteSym) {
      level++;
    }
    var h = _qqExpand2(x.car, level);
    Cell t = _qqExpand1(x.cdr, level);
    if (t.car == null && t.cdr == null) {
      return Cell(h, null);
    } else if (h is Cell) {
      if (h.car == listSym) {
        if (t.car is Cell) {
          Cell tcar = t.car;
          if (tcar.car == listSym) {
            var hh = _qqConcat(h, tcar.cdr);
            return Cell(hh, t.cdr);
          }
        }
        if (h.cdr is Cell) {
          var hh = _qqConsCons(h.cdr, t.car);
          return Cell(hh, t.cdr);
        }
      }
    }
    return Cell(h, t);
  } else {
    return Cell(qqQuote(x), null);
  }
}

_qqConcat(x, Object y) => (x is! Cell) ? y : Cell(x.car, _qqConcat(x.cdr, y));

_qqConsCons(x, Object y) => (x is! Cell)
    ? y
    : Cell(consSym, Cell(x.car, Cell(_qqConsCons(x.cdr, y), null)));

_qqExpand2(y, int level) {
  if (y is Cell) {
    if (y.car == unquoteSym) {
      if (level == 0) return Cell(listSym, y.cdr);
      level--;
    } else if (y.car == unquoteSplicingSym) {
      if (level == 0) return y.cdr.car;
      level--;
    } else if (y.car == quasiquoteSym) {
      level++;
    }
  }
  return Cell(listSym, Cell(_qqExpand0(y, level), null));
}

// ══════════════════════════════════════════════════════════════════════
// Reader (legacy, from nukata)
// ══════════════════════════════════════════════════════════════════════

/// Reader of Lisp expressions
class Reader {
  final StreamIterator<String> _rf;
  var _token;
  Iterator<String> _tokens = <String>[].iterator;
  int _lineNo = 0;
  bool _erred = false;

  Reader(this._rf);

  Future<Object?> read() async {
    try {
      await _readToken();
      return await _parseExpression();
    } on FormatException catch (ex) {
      _erred = true;
      String line;
      try {
        line = _rf.current;
      } catch (_) {
        line = '<EOF>';
      }
      throw FormatException("syntax error", "$ex -- $line at $_lineNo");
    }
  }

  Future<Object?> _parseExpression() async {
    if (_token == leftParenSym) {
      await _readToken();
      return await _parseListBody();
    } else if (_token == singleQuoteSym) {
      await _readToken();
      return Cell(quoteSym, Cell(await _parseExpression(), null));
    } else if (_token == backQuoteSym) {
      await _readToken();
      return Cell(quasiquoteSym, Cell(await _parseExpression(), null));
    } else if (_token == commaSym) {
      await _readToken();
      return Cell(unquoteSym, Cell(await _parseExpression(), null));
    } else if (_token == commaAtSym) {
      await _readToken();
      return Cell(unquoteSplicingSym, Cell(await _parseExpression(), null));
    } else if (_token == dotSym || _token == rightParenSym) {
      throw FormatException("unexpected $_token at $_lineNo");
    } else {
      return _token; // includes #EOF, null (nil), numbers, strings, Syms
    }
  }

  Future<Object?> _parseListBody() async {
    if (_token == #EOF) {
      throw FormatException("unexpected EOF");
    } else if (_token == rightParenSym) {
      return null;
    } else {
      var e1 = await _parseExpression();
      await _readToken();
      Object? e2;
      if (_token == dotSym) {
        await _readToken();
        e2 = await _parseExpression();
        await _readToken();
        if (_token != rightParenSym)
          throw FormatException(
              '")" expected: $_token at $_lineNo');
      } else {
        e2 = await _parseListBody();
      }
      return Cell(e1, e2);
    }
  }

  static final _tokenPat = RegExp(
      r"""\s+|;.*$|("(\\\.?|.)*?"|,@?|[^()'`~"; \t]+|.)""",
      multiLine: true,
  );

  Future<void> _readToken() async {
    for (;;) {
      while (_tokens.moveNext()) {
        _token = _tokens.current;
        if (_token is String) {
          if ((_token as String).startsWith(";")) {
            continue;
          } else if ((_token as String).startsWith('"')) {
            String s = _token;
            int n = s.length - 1;
            if (n < 1 || s[n] != '"') throw FormatException("bad string: $s");
            var sb = StringBuffer();
            bool escape = false;
            for (int i = 1; i < n; i++) {
              var ch = s[i];
              if (escape) {
                escape = false;
                switch (ch) {
                  case '\\': sb.write('\\'); break;
                  case 'n': sb.write('\n'); break;
                  case 'r': sb.write('\r'); break;
                  case 't': sb.write('\t'); break;
                  case '"': sb.write('"'); break;
                  default: sb.write(ch); break;
                }
              } else if (ch == '\\') {
                escape = true;
              } else {
                sb.write(ch);
              }
            }
            _token = sb.toString();
            return;
          }
          _token = tryParse(_token);
          if (_token != null) return;
          _token = _tokens.current;
          if (_token is String && (_token as String).isNotEmpty) {
            var s = _token as String;
            if (s == "t" || s == "#t" || s == "true") {
              _token = true;
            } else if (s == "#f" || s == "false") {
              _token = false;
            } else if (s == "nil") {
              _token = null;
            } else {
              _token = Sym(s);
            }
            return;
          }
        }
      }
      if (!await _rf.moveNext()) {
        _token = #EOF;
        return;
      }
      _lineNo++;
      _tokens = _tokenPat.allMatches(_rf.current)
          .map((Match m) => m[1])
          .where((String? s) => s != null)
          .cast<String>()
          .iterator;
    }
  }
}

// ══════════════════════════════════════════════════════════════════════
// Runner
// ══════════════════════════════════════════════════════════════════════

/// Runs Lisp expressions from a stream of source lines.
/// Takes an eval function to avoid depending on Interp.
Future run(InterpEval eval, Stream<String> input) async {
  input = input.transform(const LineSplitter());
  var lines = StreamIterator(input);
  var reader = Reader(lines);
  for (;;) {
    var sExp = await reader.read();
    if (sExp == #EOF) return;
    eval(sExp, null);
  }
}
