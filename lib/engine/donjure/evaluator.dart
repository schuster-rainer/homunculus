// Nukata Lisp 2.00.0 in Dart 2.5 (H27.03.16/R01.11.02) by SUZUKI Hisao
// Vendored and adapted for Flutter (removed dart:io, migrated to null safety).

import "dart:async";
import "dart:convert";

import 'coverage.dart';
import 'types.dart';

const intBits = 63; // 53 for dart2js

/// Sentinel value for nil in globals map (Map<Sym, Object> can't store null).
final Object _nilSentinel = Object();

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

//----------------------------------------------------------------------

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

/// Expression keyword
class Keyword extends Sym {
  Keyword.internal(String name) : super.internal(name);
  factory Keyword(String name) => Sym(name, true) as Keyword;
}

final Sym backQuoteSym = Sym("`");
final Sym commaAtSym = Sym(",@");
final Sym commaSym = Sym(",");
final Sym dotSym = Sym(".");
final Sym leftParenSym = Sym("(");
final Sym rightParenSym = Sym(")");
final Sym singleQuoteSym = Sym("'");

final Sym appendSym = Sym("append");
final Sym consSym = Sym("cons");
final Sym listSym = Sym("list");
final Sym restSym = Sym("&rest");
final Sym unquoteSym = Sym("unquote");
final Sym unquoteSplicingSym = Sym("unquote-splicing");

//----------------------------------------------------------------------

/// Common base class of Lisp functions
abstract class Func {
  /// Number of arguments, made negative if the function has &rest
  final int carity;

  int get arity => (carity < 0) ? -carity : carity;
  bool get hasRest => (carity < 0);
  int get fixedArgs => (carity < 0) ? -carity - 1 : carity; // # of fixed args.

  Func(this.carity);

  /// Makes a frame for local variables from a list of actual arguments.
  List makeFrame(Cell? arg) {
    List frame = List.filled(arity, null);
    int n = fixedArgs;
    int i;
    for (i = 0; i < n && arg != null; i++) {
      // Sets the list of fixed args.
      frame[i] = arg.car;
      arg = cdrCell(arg);
    }
    if (i != n || (arg != null && !hasRest))
      throw EvalException("arity not matched", this);
    if (hasRest) frame[n] = arg;
    return frame;
  }

  /// Evaluates each expression in a frame.
  void evalFrame(List frame, Interp interp, Cell? env) {
    int n = fixedArgs;
    for (int i = 0; i < n; i++) frame[i] = interp.eval(frame[i], env);
    if (hasRest && frame[n] is Cell) {
      Cell? z;
      Cell? y;
      for (Cell? j = frame[n]; j != null; j = cdrCell(j)) {
        var e = interp.eval(j.car, env);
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
  expandWith(Interp interp, Cell? arg) {
    List frame = makeFrame(arg);
    Cell? env = Cell(frame, null);
    var x = null;
    for (Cell? j = body; j != null; j = cdrCell(j)) x = interp.eval(j.car, env);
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

/// Compiled lambda expresssion (Closure with environment)
class Closure extends DefinedFunc {
  /// The environment of the closure
  final Cell? env;

  Closure(int carity, Cell body, this.env) : super(carity, body);
  Closure.from(Lambda x, Cell? env) : this(x.carity, x.body, env);
  @override
  String toString() => "#<closure:$carity:${str(env)}:${str(body)}>";

  /// Makes an environment to evaluate the body from a list of actual args.
  Cell makeEnv(Interp interp, Cell? arg, Cell? interpEnv) {
    List frame = makeFrame(arg);
    evalFrame(frame, interp, interpEnv);
    return Cell(frame, env); // Prepends the frame to the closure's env.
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
  evalWith(Interp interp, Cell? arg, Cell? interpEnv) {
    List frame = makeFrame(arg);
    evalFrame(frame, interp, interpEnv);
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

//----------------------------------------------------------------------

/// Core of the interpreter
class Interp {
  /// Table of the global values of symbols
  final Map<Sym, Object> globals = {};

  /// Standard output of the interpreter
  StringSink cout = StringBuffer();

  /// Sets built-in functions etc. as the global values of symbols.
  Interp() {
    def("car", 1, (List a) => (a[0] as Cell?)?.car);
    def("cdr", 1, (List a) => (a[0] as Cell?)?.cdr);
    def("cons", 2, (List a) => Cell(a[0], a[1]));
    def("atom", 1, (List a) => (a[0] is Cell) ? null : true);
    def("eq", 2, (List a) => identical(a[0], a[1]) ? true : null);

    def("list", -1, (List a) => a[0]);
    def("rplaca", 2, (List a) {
      a[0].car = a[1];
      return a[1];
    });
    def("rplacd", 2, (List a) {
      a[0].cdr = a[1];
      return a[1];
    });
    def("length", 1, (List a) => (a[0] == null) ? 0 : a[0].length);
    def("stringp", 1, (List a) => (a[0] is String) ? true : null);
    def("numberp", 1, (List a) => isNumber(a[0]) ? true : null);
    def("eql", 2, (List a) {
      var x = a[0];
      var y = a[1];
      return (x == y)
          ? true
          : (isNumber(x) && isNumber(y) && compare(x, y) == 0)
          ? true
          : null;
    });
    def("<", 2, (List a) => (compare(a[0], a[1]) < 0) ? true : null);
    def("%", 2, (List a) => remainder(a[0], a[1]));
    def("mod", 2, (List a) {
      var x = a[0];
      var y = a[1];
      var q = remainder(x, y);
      return (compare(multiply(x, y), 0) < 0) ? add(q, y) : q;
    });

    def("+", -1, (List a) => foldl(0, a[0], (i, j) => add(i, j)));
    def("*", -1, (List a) => foldl(1, a[0], (i, j) => multiply(i, j)));
    def("-", -2, (List a) {
      var x = a[0];
      Cell? y = a[1];
      return (y == null) ? -x : foldl(x, y, (i, j) => subtract(i, j));
    });
    def(
      "/",
      -3,
      (List a) =>
          foldl(divide(a[0], a[1]), a[2] as Cell?, (i, j) => divide(i, j)),
    );

    def("truncate", -2, (List a) {
      var x = a[0];
      Cell? y = a[1];
      return (y == null)
          ? quotient(x, 1)
          : (y.cdr == null)
          ? quotient(x, y.car)
          : throw "one or two arguments expected";
    });

    def("prin1", 1, (List a) {
      cout.write(str(a[0], true));
      return a[0];
    });
    def("princ", 1, (List a) {
      cout.write(str(a[0], false));
      return a[0];
    });
    def("terpri", 0, (List a) {
      cout.writeln();
      return true;
    });

    // (gensym) → G__1__auto, (gensym "coll") → coll__2__auto
    // Returns uninterned Sym.internal — unique by object identity.
    // Used in macros (doseq, dotimes, some->) for hygiene: each expansion
    // gets fresh symbols that cannot collide with user variables or with
    // symbols from other expansions of the same macro.
    var gensymCounterSym = Sym("*gensym-counter*");
    globals[gensymCounterSym] = 1;
    def("gensym", -1, (List a) {
      int i = globals[gensymCounterSym] as int;
      globals[gensymCounterSym] = i + 1;
      // Variadic: a[0] is the Cell list of all args, not a direct value.
      Cell? args = a[0] as Cell?;
      final prefix = (args != null && args.car is String)
          ? args.car as String
          : "G";
      return Sym.internal("${prefix}__${i}__auto");
    });

    def("make-symbol", 1, (List a) => new Sym.internal(a[0]));
    def("intern", 1, (List a) => Sym(a[0]));
    def("symbol-name", 1, (List a) => (a[0] as Sym).name);

    def("apply", 2, (List a) => eval(Cell(a[0], mapcar(a[1], qqQuote)), null));

    def(
      "dump",
      0,
      (List a) => globals.keys.fold<Object?>(null, (x, y) => Cell(y, x)),
    );
    globals[Sym("*version*")] = Cell(
      2.000,
      Cell("Dart", Cell("Nukata Lisp", null)),
    );
    // named after Tōkai-dō Mikawa-koku Nukata-gun (東海道 三河国 額田郡)

    // Clojure-style literal bindings
    globals[Sym("true")] = true;
    globals[Sym("false")] = false;
    // nil is represented as Dart null — eval of Sym("nil") returns null via void variable
  }

  /// Defines a built-in function by giving a name, an arity, and a body.
  void def(String name, int carity, BuiltInFuncBody body) {
    globals[Sym(name)] = BuiltInFunc(name, carity, body);
  }

  /// Evaluates a Lisp expression in an environment.
  eval(x, Cell? env) {
    try {
      for (;;) {
        if (x is Cell && x.loc != null) {
          DnjCoverage.hitLine(x.loc!.file, x.loc!.line);
        }
        if (x is Arg) {
          return x.getValue(env);
        } else if (x is Sym) {
          // Keywords (symbols starting with ':') are self-evaluating.
          if (x.name.startsWith(':')) return x;
          if (globals.containsKey(x)) {
            final v = globals[x];
            return identical(v, _nilSentinel) ? null : v;
          }
          if (x.name == "nil") return null;
          throw EvalException("void variable", x);
        } else if (x is Cell) {
          var fn = x.car;
          Cell? arg = cdrCell(x);
          if (fn is Keyword) {
            if (fn == quoteSym) {
              if (arg != null && arg.cdr == null) return arg.car;
              throw EvalException("bad quote", x);
            } else if (fn == prognSym) {
              x = _evalProgN(arg, env);
            } else if (fn == condSym) {
              x = _evalCond(arg, env, x.loc);
            } else if (fn == setqSym) {
              return _evalSetQ(arg, env);
            } else if (fn == lambdaSym) {
              return _compile(arg, env, Closure.make);
            } else if (fn == macroSym) {
              if (env != null) throw EvalException("nested macro", x);
              return _compile(arg, null, Macro.make);
            } else if (fn == quasiquoteSym) {
              if (arg != null && arg.cdr == null)
                x = qqExpand(arg.car);
              else
                throw EvalException("bad quasiquote", x);
            } else if (fn == defSym) {
              return _evalDef(arg, env);
            } else if (fn == doSym) {
              x = _evalProgN(arg, env);
            } else if (fn == fnSym) {
              return _evalFn(arg, env);
            } else if (fn == letSym) {
              // IMPORTANT: must use `return`, not `x = ...` (tail-call style).
              // _evalLetVec/_evalLetPairs build nested lambdas and call
              // eval(inner, env), returning a fully evaluated value.
              // Using `x = ...` would re-evaluate that value in the for(;;)
              // loop, causing e.g. a data Cell (let ...) returned from a
              // macro's quasiquote to be executed as code.
              return _evalLet(arg, env);
            } else if (fn == loopSym) {
              return _evalLoop(arg, env);
            } else if (fn == recurSym) {
              return _evalRecur(arg, env);
            } else if (fn == trySym) {
              return _evalTry(arg, env);
            } else {
              throw EvalException("bad keyword", fn);
            }
          } else {
            // Application of a function
            // Expands fn = eval(fn, env) here on Sym for speed.
            if (fn is Sym) {
              fn = globals[fn];
              if (fn == null) throw EvalException("undefined", x.car);
            } else {
              fn = eval(fn, env);
            }

            if (fn is Closure) {
              env = fn.makeEnv(this, arg, env);
              x = _evalProgN(fn.body, env);
            } else if (fn is MultiFn) {
              int argCount = (arg == null) ? 0 : arg.length;
              Closure selected = fn.resolve(argCount);
              env = selected.makeEnv(this, arg, env);
              x = _evalProgN(selected.body, env);
            } else if (fn is Macro) {
              final origLoc = x.loc;
              x = fn.expandWith(this, arg);
              // Propagate source location through macro expansion
              if (origLoc != null && x is Cell && x.loc == null) {
                x.loc = origLoc;
              }
            } else if (fn is BuiltInFunc) {
              return fn.evalWith(this, arg, env);
            } else if (fn is DjKeyword) {
              // (:key map) => map lookup, (:key map default) => with default
              var mapVal = eval(arg!.car, env);
              Cell? rest = cdrCell(arg);
              var defaultVal = (rest != null) ? eval(rest.car, env) : null;
              if (mapVal is DjHashMap) return mapVal.get(fn, defaultVal);
              if (mapVal is DjHashSet)
                return mapVal.contains(fn) ? fn : defaultVal;
              return defaultVal;
            } else if (fn is DjHashMap) {
              var key = eval(arg!.car, env);
              Cell? rest = cdrCell(arg);
              var defaultVal = (rest != null) ? eval(rest.car, env) : null;
              return fn.get(key as Object, defaultVal);
            } else if (fn is DjVector) {
              var idx = eval(arg!.car, env);
              return fn[idx as int];
            } else {
              throw EvalException("not applicable", fn);
            }
          }
        } else if (x is Lambda) {
          return new Closure.from(x, env);
        } else if (x is DjVector) {
          // Evaluate each element: [a b c] → [eval(a) eval(b) eval(c)]
          List<Object?> items = [];
          for (int i = 0; i < x.length; i++) {
            items.add(eval(x[i], env));
          }
          return DjVector(items);
        } else if (x is DjHashMap) {
          // Evaluate each key and value
          Map<Object, Object?> entries = {};
          for (var e in x.entries) {
            var k = eval(e.key, env);
            var v = eval(e.value, env);
            entries[k as Object] = v;
          }
          return DjHashMap(entries);
        } else if (x is DjHashSet) {
          // Evaluate each element
          Set<Object?> items = {};
          for (var elem in x.toSet()) {
            items.add(eval(elem, env));
          }
          return DjHashSet(items);
        } else {
          return x; // numbers, strings, null, DjKeyword etc.
        }
      }
    } on EvalException catch (ex) {
      if (ex.trace.length < 10) ex.trace.add(str(x));
      throw ex;
    }
  }

  /// (progn E1 E2.. En) => Evaluates E1, E2, .. except for En and returns it.
  _evalProgN(Cell? j, Cell? env) {
    if (j == null) return null;
    for (;;) {
      var x = j!.car;
      j = cdrCell(j!);
      if (j == null)
        return x; // The tail expression will be evaluated at the caller.
      eval(x, env);
    }
  }

  /// Evaluates a conditional expression and returns the selection unevaluated.
  /// [formLoc] is the source location of the enclosing cond/if form (fallback).
  _evalCond(Cell? j, Cell? env, [SourceLoc? formLoc]) {
    int clauseIdx = 0;
    for (; j != null; j = cdrCell(j!)) {
      var clause = j!.car;
      if (clause is Cell) {
        var result = eval(clause.car, env);
        bool taken = result != null && result != false; // Clojure truthiness
        final loc = clause.loc ?? formLoc;
        if (loc != null) {
          // Skip recording for literal `true` else clauses — their false
          // branch is structurally unreachable (true is always truthy).
          if (clause.car != true) {
            DnjCoverage.hitBranch(loc.file, loc.line, clauseIdx, taken);
          }
        }
        clauseIdx++;
        if (taken) {
          Cell? body = cdrCell(clause);
          if (body == null)
            return qqQuote(result);
          else
            return _evalProgN(body, env);
        }
      } else if (clause != null) {
        throw EvalException("cond test expected", clause);
      }
    }
    return null; // No clause holds.
  }

  /// (setq V1 E1 ..) => Evaluates Ei and assigns it to Vi; returns the last.
  _evalSetQ(Cell? j, Cell? env) {
    var result = null;
    for (; j != null; j = cdrCell(j!)) {
      var lval = j!.car;
      j = cdrCell(j!);
      if (j == null) throw EvalException("right value expected", lval);
      result = eval(j.car, env);
      if (lval is Arg)
        lval.setValue(result, env);
      else if (lval is Sym && lval is! Keyword)
        globals[lval] = result;
      else if (lval is Keyword) {
      } // Skip — special form takes precedence over prelude macro
      else
        throw NotVariableException(lval);
    }
    return result;
  }

  /// Compiles a Lisp list (macro ...) or (lambda ...).
  DefinedFunc _compile(Cell? arg, Cell? env, FuncFactory make) {
    if (arg == null) throw EvalException("arglist and body expected", "null");
    Map<Sym, Arg> table = {};
    bool hasRest = _makeArgTable(arg.car, table);
    int arity = table.length;
    var body = cdrCell(arg);
    body = _scanForArgs(body, table);
    body = _expandMacros(body, 20); // Expands ms statically up to 20 nestings.
    body = _compileInners(body);
    return make((hasRest) ? -arity : arity, body, env);
  }

  /// Expands macros and quasi-quotations in an expression.
  _expandMacros(j, int count) {
    if (count > 0 && j is Cell) {
      var k = j.car;
      if (k == quoteSym ||
          k == lambdaSym ||
          k == macroSym ||
          k == fnSym ||
          k == letSym ||
          k == loopSym) {
        return j;
      } else if (k == quasiquoteSym) {
        Cell? d = cdrCell(j);
        if (d != null && d.cdr == null) {
          var z = qqExpand(d.car);
          return _expandMacros(z, count);
        }
        throw EvalException("bad quasiquote", j);
      } else {
        if (k is Sym) k = globals[k]; // null if k does not have a value
        if (k is Macro) {
          Cell? d = cdrCell(j);
          var z = k.expandWith(this, d);
          // Propagate source location through macro expansion
          if (j.loc != null && z is Cell && z.loc == null) {
            z.loc = j.loc;
          }
          return _expandMacros(z, count - 1);
        } else {
          return mapcar(j, (x) => _expandMacros(x, count));
        }
      }
    } else {
      return j;
    }
  }

  /// Replaces inner lambda-expressions with Lambda instances.
  _compileInners(j) {
    if (j is Cell) {
      var k = j.car;
      if (k == quoteSym || k == fnSym || k == letSym || k == loopSym) {
        return j;
      } else if (k == lambdaSym) {
        Cell? d = cdrCell(j);
        return _compile(d, null, Lambda.make);
      } else if (k == macroSym) {
        throw EvalException("nested macro", j);
      } else {
        return mapcar(j, (x) => _compileInners(x));
      }
    } else {
      return j;
    }
  }

  // ── Donjure special forms ────────────────────────────────────────

  /// (def name value) — binds value in globals, returns value.
  _evalDef(Cell? arg, Cell? env) {
    if (arg == null) throw EvalException("def requires name and value", "null");
    var sym = arg.car;
    if (sym is! Sym) throw EvalException("def requires a symbol name", sym);
    Cell? rest = cdrCell(arg);
    if (rest == null) throw EvalException("def requires a value", sym);
    var value = eval(rest.car, env);
    globals[sym] = value;
    return value;
  }

  /// (fn [x y] body) or (fn ([x] body1) ([x y] body2)) — Clojure-style fn.
  _evalFn(Cell? arg, Cell? env) {
    if (arg == null) throw EvalException("fn requires args", "null");
    var first = arg.car;

    if (first is DjVector) {
      // Single-arity: (fn [x y] body...)
      Cell? argList = _djVectorToArgList(first);
      Cell? body = cdrCell(arg);
      Cell? compileArg = Cell(argList, body);
      return _compile(compileArg, env, Closure.make);
    } else if (first is Cell && first.car is DjVector) {
      // Multi-arity: (fn ([x] body1) ([x y] body2))
      return _compileMultiFn(arg, env);
    } else {
      // Fall through to old-style lambda arglist
      return _compile(arg, env, Closure.make);
    }
  }

  /// Converts [x y & rest] DjVector to Cell arglist (x y &rest rest).
  static Cell? _djVectorToArgList(DjVector vec) {
    List<Object?> items = [];
    for (int i = 0; i < vec.length; i++) {
      var item = vec[i];
      if (item is Sym && item.name == '&') {
        items.add(restSym); // nukata's &rest symbol
      } else {
        items.add(item);
      }
    }
    Cell? result;
    for (int i = items.length - 1; i >= 0; i--) {
      result = Cell(items[i], result);
    }
    return result;
  }

  /// Compiles multi-arity fn into a MultiFn.
  MultiFn _compileMultiFn(Cell clauses, Cell? env) {
    MultiFn mf = MultiFn(null);
    for (Cell? j = clauses; j != null; j = cdrCell(j)) {
      Cell clause = j.car as Cell;
      DjVector argVec = clause.car as DjVector;
      Cell? argList = _djVectorToArgList(argVec);
      Cell? body = cdrCell(clause);
      Cell? compileArg = Cell(argList, body);
      Closure closure = _compile(compileArg, env, Closure.make) as Closure;
      mf.addArity(closure);
    }
    return mf;
  }

  /// (let [x 1 y 2] body) or (let ((x 1) (y 2)) body)
  /// Dispatches to _evalLetVec (DjVector) or _evalLetPairs (Cell).
  /// Both implementations transform bindings into nested lambda
  /// applications and return a fully evaluated result — NOT an
  /// unevaluated tail expression like _evalProgN.
  _evalLet(Cell? arg, Cell? env) {
    if (arg == null) throw EvalException("let requires bindings", "null");
    var bindings = arg.car;

    if (bindings is DjVector) {
      // Clojure-style: (let [x 1 y (+ x 1)] body)
      if (bindings.length % 2 != 0) {
        throw EvalException(
          "let requires even number of binding forms",
          bindings,
        );
      }
      return _evalLetVec(bindings, cdrCell(arg), env);
    } else if (bindings is Cell) {
      // nukata-style: (let ((x 1) (y 2)) body)
      // Each binding is (name expr) or just name (bound to nil)
      return _evalLetPairs(bindings, cdrCell(arg), env);
    } else if (bindings == null) {
      // (let () body) — no bindings
      return _evalLetVec(DjVector.empty(), cdrCell(arg), env);
    } else {
      throw EvalException("let requires vector or list bindings", bindings);
    }
  }

  /// Evaluates let with DjVector bindings [x 1 y (+ x 1)].
  /// Transforms into nested lambda applications:
  ///   ((fn [x] ((fn [y] (do body)) (+ x 1))) 1)
  /// This gives proper lexical scoping — each binding can see previous
  /// bindings, and closures capture let-bound variables correctly.
  ///
  /// Returns a fully evaluated value (via eval(inner, env)), NOT an
  /// unevaluated tail expression. The caller must use `return`, not
  /// `x = ...`, to avoid double-evaluation of the result.
  _evalLetVec(DjVector bindings, Cell? body, Cell? env) {
    int pairCount = bindings.length ~/ 2;
    if (pairCount == 0) {
      return _evalProgN(body, env);
    }

    // Build nested lambdas from inside out
    // Innermost: (fn [lastSym] body...)
    // Each layer wraps: ((fn [sym] inner) val)
    dynamic inner = Cell(doSym, body); // (do body...)
    for (int i = pairCount - 1; i >= 0; i--) {
      var sym = bindings[i * 2];
      // Handle Arg-compiled binding names from macro expansion inside lambdas
      // (e.g., as-> with forms: _scanForArgs replaces the binding name before
      // the macro expands to let)
      if (sym is Arg) sym = sym.symbol;
      if (sym is! Sym) {
        throw EvalException("let binding name must be symbol", sym ?? "nil");
      }
      final val = bindings[i * 2 + 1];
      // Build (fn [sym] inner)
      final fnForm = Cell(fnSym, Cell(DjVector([sym]), Cell(inner, null)));
      // Build ((fn [sym] inner) val)
      inner = Cell(fnForm, Cell(val, null));
    }

    return eval(inner, env);
  }

  /// nukata-style let: (let ((x 1) (y 2)) body)
  /// Transforms into nested lambda applications like _evalLetVec.
  /// Returns a fully evaluated value — same contract as _evalLetVec.
  _evalLetPairs(Cell bindings, Cell? body, Cell? env) {
    // Collect binding pairs
    List<Sym> syms = [];
    List<dynamic> vals = [];
    for (Cell? j = bindings; j != null; j = cdrCell(j)) {
      var pair = j.car;
      if (pair is Cell) {
        syms.add(pair.car as Sym);
        vals.add((pair.cdr is Cell) ? (pair.cdr as Cell).car : null);
      } else if (pair is Sym) {
        syms.add(pair);
        vals.add(null);
      } else {
        throw EvalException("bad let binding", pair);
      }
    }

    if (syms.isEmpty) {
      return _evalProgN(body, env);
    }

    // Build nested lambdas from inside out
    dynamic inner = Cell(doSym, body);
    for (int i = syms.length - 1; i >= 0; i--) {
      final fnForm = Cell(fnSym, Cell(DjVector([syms[i]]), Cell(inner, null)));
      inner = Cell(fnForm, Cell(vals[i], null));
    }

    return eval(inner, env);
  }

  /// (loop [x 0 y 1] body) — loop with recur for tail recursion.
  _evalLoop(Cell? arg, Cell? env) {
    if (arg == null) throw EvalException("loop requires bindings", "null");
    Cell? bodyForms = cdrCell(arg);

    // Accept both DjVector [x 1 y 2] and Cell ((x 1) (y 2)) bindings
    List<Sym> syms = [];
    List<Object?> initExprs = [];

    if (arg.car is DjVector) {
      DjVector bindVec = arg.car as DjVector;
      if (bindVec.length % 2 != 0) {
        throw EvalException(
          "loop requires even number of binding forms",
          bindVec,
        );
      }
      for (int i = 0; i < bindVec.length; i += 2) {
        syms.add(bindVec[i] as Sym);
        initExprs.add(bindVec[i + 1]);
      }
    } else if (arg.car is Cell) {
      for (Cell? pair = arg.car as Cell?; pair != null; pair = cdrCell(pair)) {
        Cell binding = pair.car as Cell;
        syms.add(binding.car as Sym);
        initExprs.add(binding.cdr is Cell ? (binding.cdr as Cell).car : null);
      }
    } else if (arg.car == null) {
      // (loop () body) — no bindings
    } else {
      throw EvalException("loop requires vector or list bindings", arg.car);
    }

    int pairCount = syms.length;
    List<Object?> saved = [];
    List<bool> hadPrevious = [];

    // Save previous globals
    for (int i = 0; i < pairCount; i++) {
      hadPrevious.add(globals.containsKey(syms[i]));
      saved.add(globals.containsKey(syms[i]) ? globals[syms[i]] : null);
    }

    try {
      // Set initial values
      for (int i = 0; i < pairCount; i++) {
        globals[syms[i]] = eval(initExprs[i], env) ?? _nilSentinel;
      }

      // Execute loop
      for (;;) {
        try {
          Object? result;
          for (Cell? j = bodyForms; j != null; j = cdrCell(j)) {
            result = eval(j.car, env);
          }
          return result;
        } on RecurSignal catch (signal) {
          if (signal.args.length != pairCount) {
            throw EvalException(
              "recur arity mismatch: expected $pairCount, got ${signal.args.length}",
              signal.args,
            );
          }
          for (int i = 0; i < pairCount; i++) {
            globals[syms[i]] = signal.args[i] ?? _nilSentinel;
          }
        }
      }
    } finally {
      // Restore previous globals
      for (int i = syms.length - 1; i >= 0; i--) {
        if (hadPrevious[i]) {
          globals[syms[i]] = saved[i] ?? _nilSentinel;
        } else {
          globals.remove(syms[i]);
        }
      }
    }
  }

  /// (recur val1 val2 ...) — throws RecurSignal to rebind loop vars.
  _evalRecur(Cell? arg, Cell? env) {
    List<Object?> values = [];
    for (Cell? j = arg; j != null; j = cdrCell(j)) {
      values.add(eval(j.car, env));
    }
    throw RecurSignal(values);
  }

  /// (try body (catch e handler))
  /// Evaluates body; if it throws, binds the error to e and evaluates handler.
  _evalTry(Cell? arg, Cell? env) {
    if (arg == null) throw EvalException("try requires a body", "try");
    // Separate body forms from catch clause.
    // Body = all forms that are not (catch ...).
    Cell? bodyForms;
    Cell? bodyTail;
    Cell? catchClause;
    for (Cell? j = arg; j != null; j = cdrCell(j)) {
      if (j.car is Cell) {
        Cell clause = j.car as Cell;
        if (clause.car is Sym && (clause.car as Sym).name == 'catch') {
          catchClause = clause;
          continue;
        }
      }
      final node = Cell(j.car, null);
      if (bodyTail == null) {
        bodyForms = node;
        bodyTail = node;
      } else {
        bodyTail.cdr = node;
        bodyTail = node;
      }
    }
    if (catchClause == null) {
      return eval(_evalProgN(bodyForms, env), env);
    }
    // Parse (catch e handler-body...)
    Cell? catchArgs = cdrCell(catchClause);
    if (catchArgs == null)
      throw EvalException("catch requires a binding", catchClause);
    final errSym = catchArgs.car;
    if (errSym is! Sym)
      throw EvalException("catch binding must be a symbol", errSym);
    final handlerBody = cdrCell(catchArgs);
    try {
      final result = eval(_evalProgN(bodyForms, env), env);
      if (arg.loc != null) {
        DnjCoverage.hitBranch(
          arg.loc!.file,
          arg.loc!.line,
          0,
          false,
        ); // no exception
      }
      return result;
    } on EvalException catch (ex) {
      if (arg.loc != null) {
        DnjCoverage.hitBranch(
          arg.loc!.file,
          arg.loc!.line,
          0,
          true,
        ); // exception caught
      }
      // For user throw: bind original value. For system errors: bind message string.
      final errorVal = (ex is UserThrowException) ? ex.thrownValue : ex.message;
      // Build ((fn [e] handler-body...) error-val) to get proper Arg binding
      final fnForm = Cell(
        fnSym,
        Cell(DjVector([errSym]), Cell(Cell(doSym, handlerBody), null)),
      );
      final application = Cell(fnForm, Cell(qqQuote(errorVal), null));
      return eval(application, env);
    }
  }
}

//----------------------------------------------------------------------

/// Makes an argument-table; returns true if there is a rest argument.
bool _makeArgTable(arg, Map<Sym, Arg> table) {
  if (arg == null) {
    return false;
  } else if (arg is Cell) {
    int offset = 0; // offset value within the call-frame
    bool hasRest = false;
    for (; arg != null; arg = cdrCell(arg)) {
      var j = arg.car;
      if (hasRest) throw EvalException("2nd rest", j);
      if (j == restSym) {
        // &rest var
        arg = cdrCell(arg);
        if (arg == null) throw NotVariableException(arg);
        j = arg.car;
        if (j == restSym) throw NotVariableException(j);
        hasRest = true;
      }
      Sym sym = (j is Sym)
          ? j
          : (j is Arg)
          ? j.symbol
          : throw NotVariableException(j);
      if (table.containsKey(sym))
        throw EvalException("duplicated argument name", sym);
      table[sym] = Arg(0, offset, sym);
      offset++;
    }
    return hasRest;
  } else {
    throw EvalException("arglist expected", arg);
  }
}

/// Scans [j] for formal arguments in [table] and replaces them with Args.
/// And scans [j] for free Args not in [table] and promotes their levels.
_scanForArgs(j, Map<Sym, Arg> table) {
  if (j is Sym) {
    return table[j] ?? j;
  } else if (j is Arg) {
    return table[j.symbol] ?? Arg(j.level + 1, j.offset, j.symbol);
  } else if (j is Cell) {
    if (j.car == quoteSym) {
      return j;
    } else if (j.car == quasiquoteSym) {
      return Cell(quasiquoteSym, _scanForQQ(j.cdr, table, 0));
    } else {
      return mapcar(j, (x) => _scanForArgs(x, table));
    }
  } else if (j is DjVector) {
    // Recurse into vector elements to compile Arg references
    bool changed = false;
    List<Object?> items = [];
    for (int i = 0; i < j.length; i++) {
      var orig = j[i];
      var scanned = _scanForArgs(orig, table);
      items.add(scanned);
      if (!identical(scanned, orig)) changed = true;
    }
    return changed ? DjVector(items) : j;
  } else if (j is DjHashMap) {
    // Recurse into map keys and values
    bool changed = false;
    Map<Object, Object?> entries = {};
    for (var e in j.entries) {
      var k = _scanForArgs(e.key, table);
      var v = _scanForArgs(e.value, table);
      entries[k as Object] = v;
      if (!identical(k, e.key) || !identical(v, e.value)) changed = true;
    }
    return changed ? DjHashMap(entries) : j;
  } else if (j is DjHashSet) {
    // Recurse into set elements
    bool changed = false;
    Set<Object?> items = {};
    for (var elem in j.toSet()) {
      var scanned = _scanForArgs(elem, table);
      items.add(scanned);
      if (!identical(scanned, elem)) changed = true;
    }
    return changed ? DjHashSet(items) : j;
  } else {
    return j;
  }
}

/// Scans for quasi-quotes.
/// And does [_scanForArgs] them depending on the nesting level.
_scanForQQ(j, Map<Sym, Arg> table, int level) {
  if (j is Cell) {
    var k = j.car;
    if (k == quasiquoteSym) {
      return Cell(k, _scanForQQ(j.cdr, table, level + 1));
    } else if (k == unquoteSym || k == unquoteSplicingSym) {
      var d = (level == 0)
          ? _scanForArgs(j.cdr, table)
          : _scanForQQ(j.cdr, table, level - 1);
      if (identical(d, j.cdr)) return j;
      return Cell(k, d);
    } else {
      return mapcar(j, (x) => _scanForQQ(x, table, level));
    }
  } else if (j is DjVector) {
    bool changed = false;
    List<Object?> items = [];
    for (int i = 0; i < j.length; i++) {
      var orig = j[i];
      var scanned = _scanForQQ(orig, table, level);
      items.add(scanned);
      if (!identical(scanned, orig)) changed = true;
    }
    return changed ? DjVector(items) : j;
  } else {
    return j;
  }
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

//----------------------------------------------------------------------
// Quasi-Quotation

/// Expands [x] of any quasi-quotation `x into the equivalent S-expression.
qqExpand(x) {
  return _qqExpand0(x, 0); // Begins with the nesting level 0.
}

final Sym vecSym = Sym("vec");

_qqExpand0(x, int level) {
  if (x is Cell) {
    if (x.car == unquoteSym) {
      // ,a
      if (level == 0) return x.cdr.car; // ,a => a
    }
    Cell t = _qqExpand1(x, level);
    if (t.car is Cell && t.cdr == null) {
      Cell k = t.car;
      if (k.car == listSym || k.car == consSym) return k;
    }
    return Cell(appendSym, t);
  } else if (x is DjVector) {
    // DjVector in quasiquote: elements may contain ,unquote and ,@splice.
    // Strategy: convert to a virtual Cell list, expand with _qqExpand1
    // (reusing the existing Cell expansion logic), then wrap in (vec ...).
    // Example: `[a ,b ,@c d] => (vec (append (list 'a) (list b) c (list 'd)))
    // If no unquotes, quote the vector as-is to avoid unnecessary wrapping.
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
      return qqQuote(x); // No unquotes, quote the vector as-is
    }
    // Build a Cell list from vector elements and expand it
    Cell? virtualList;
    for (int i = x.length - 1; i >= 0; i--) {
      virtualList = Cell(x[i], virtualList);
    }
    if (virtualList == null) return qqQuote(x);
    Cell t = _qqExpand1(virtualList, level);
    // Simplify: if result is (list ...), wrap as (vec (list ...))
    // Otherwise wrap as (vec (append ...))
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
    return Cell(vecSym, Cell(inner, null)); // (vec inner)
  } else {
    return qqQuote(x);
  }
}

/// Quotes [x] so that the result evaluates to [x].
/// Handles Donjure types (DjVector, DjHashMap, etc.) that would otherwise
/// be re-evaluated by eval (which processes their elements).
qqQuote(x) =>
    (x is Sym ||
        x is Cell ||
        x is DjVector ||
        x is DjHashMap ||
        x is DjHashSet ||
        x is DjAtom)
    ? Cell(quoteSym, Cell(x, null))
    : x;

// Expands [x] of `x so that the result can be used as an argument of append.
// Example 1: (,a b) => h=(list a) t=((list 'b)) => ((list a 'b))
// Example 2: (,a ,@(cons 2 3)) => h=(list a) t=((cons 2 3))
//                              => ((cons a (cons 2 3)))
Cell _qqExpand1(x, int level) {
  if (x is Cell) {
    if (x.car == unquoteSym) {
      // ,a
      if (level == 0) return x.cdr; // ,a => (a)
      level--;
    } else if (x.car == quasiquoteSym) {
      // `a
      level++;
    }
    var h = _qqExpand2(x.car, level);
    Cell t = _qqExpand1(x.cdr, level); // != null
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

// (1 2), (3 4) => (1 2 3 4)
_qqConcat(x, Object y) => (x is! Cell) ? y : Cell(x.car, _qqConcat(x.cdr, y));

// (1 2 3), "a" => (cons 1 (cons 2 (cons 3 "a")))
_qqConsCons(x, Object y) => (x is! Cell)
    ? y
    : Cell(consSym, Cell(x.car, Cell(_qqConsCons(x.cdr, y), null)));

// Expands [y] = x.car of `x so that result can be used as an arg of append.
// Example: ,a => (list a); ,@(foo 1 2) => (foo 1 2); b => (list 'b)
_qqExpand2(y, int level) {
  if (y is Cell) {
    if (y.car == unquoteSym) {
      // ,a
      if (level == 0) return Cell(listSym, y.cdr); // ,a => (list a)
      level--;
    } else if (y.car == unquoteSplicingSym) {
      // ,@a
      if (level == 0) return y.cdr.car; // ,@a => a
      level--;
    } else if (y.car == quasiquoteSym) {
      // `a
      level++;
    }
  }
  return Cell(listSym, Cell(_qqExpand0(y, level), null));
}

//----------------------------------------------------------------------

/// Reader of Lisp expressions
class Reader {
  final StreamIterator<String> _rf;
  var _token;
  Iterator<String> _tokens = <String>[].iterator;
  int _lineNo = 0;
  bool _erred = false;

  /// Constructs a Reader which will read Lisp expressions from a given arg.
  Reader(this._rf);

  /// Reads a Lisp expression; returns #EOF if the input runs out normally.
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
      throw EvalException(
        "syntax error",
        "${ex.message} -- $_lineNo: $line",
        false,
      );
    }
  }

  Future<Object?> _parseExpression() async {
    if (_token == leftParenSym) {
      // (a b c)
      await _readToken();
      return await _parseListBody();
    } else if (_token == singleQuoteSym) {
      // 'a => (quote a)
      await _readToken();
      return Cell(quoteSym, Cell(await _parseExpression(), null));
    } else if (_token == backQuoteSym) {
      // `a => (quasiquote a)
      await _readToken();
      return Cell(quasiquoteSym, Cell(await _parseExpression(), null));
    } else if (_token == commaSym) {
      // ,a => (unquote a)
      await _readToken();
      return Cell(unquoteSym, Cell(await _parseExpression(), null));
    } else if (_token == commaAtSym) {
      // ,@a => (unquote-splicing a)
      await _readToken();
      return Cell(unquoteSplicingSym, Cell(await _parseExpression(), null));
    } else if (_token == dotSym || _token == rightParenSym) {
      throw FormatException('unexpected "$_token"');
    } else {
      return _token;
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
        // (a . b)
        await _readToken();
        e2 = await _parseExpression();
        await _readToken();
        if (_token != rightParenSym)
          throw FormatException('")" expected: $_token');
      } else {
        e2 = await _parseListBody();
      }
      return Cell(e1, e2);
    }
  }

  /// Reads the next token and sets it to [_token].
  Future _readToken() async {
    while (!_tokens.moveNext() || _erred) {
      // line ends or erred last time
      _erred = false;
      _lineNo++;
      if (!await _rf.moveNext()) {
        _token = #EOF;
        return;
      }
      _tokens = _tokenPat
          .allMatches(_rf.current)
          .map((Match m) => m[1])
          .where((s) => s != null)
          .cast<String>()
          .iterator;
    }
    _token = _tokens.current;
    if (_token[0] == '"') {
      String s = _token;
      int n = s.length - 1;
      if (n < 1 || s[n] != '"') throw FormatException("bad string: '$s'");
      s = s.substring(1, n);
      s = s.replaceAllMapped(_escapePat, (Match m) {
        String key = m[1]!;
        return _escapes[key] ?? "\\$key";
      });
      _token = s;
      return;
    }
    var n = tryParse(_token);
    if (n != null) {
      _token = n;
    } else if (_token == "nil") {
      _token = null;
    } else if (_token == "t") {
      _token = true;
    } else if (_token == "true") {
      _token = true;
    } else if (_token == "false") {
      _token = false;
    } else {
      _token = Sym(_token);
    }
  }

  /// Regular expression to split a line into Lisp tokens
  static final _tokenPat = RegExp(
    '\\s+|;.*\$|("(\\\\.?|.)*?"|,@?|[^()\'`~"; \t]+|.)',
  );

  /// Regular expression to take an escape sequence out of a string
  static final _escapePat = RegExp(r'\\(.)');

  /// Mapping from a character of escape sequence to its string value
  static final Map<String, String> _escapes = <String, String>{
    "\\": "\\",
    '"': '"',
    "n": "\n",
    "r": "\r",
    "f": "\f",
    "b": "\b",
    "t": "\t",
    "v": "\v",
  };
}

//----------------------------------------------------------------------

/// Mapping from a quote symbol to its string representation
final Map<Sym, String> _quotes = <Sym, String>{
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
  var count = _count ?? 4; // threshold of ellipsis for circular lists
  var s = <String>[];
  var y;
  for (y = x; y is Cell; y = y.cdr) {
    if (printed.add(y)) {
      count = 4;
    } else {
      count--;
      if (count < 0) {
        s.add("..."); //  an ellipsis for a circular list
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

//----------------------------------------------------------------------

/// Runs Lisp expressions from a stream of source lines.
Future run(Interp interp, Stream<String> input) async {
  input = input.transform(const LineSplitter());
  var lines = StreamIterator(input);
  var reader = Reader(lines);
  for (;;) {
    var sExp = await reader.read();
    if (sExp == #EOF) return;
    interp.eval(sExp, null);
  }
}

// Keywords
final Sym condSym = Keyword("cond");
final Sym lambdaSym = Keyword("lambda");
final Sym macroSym = Keyword("macro");
final Sym prognSym = Keyword("progn");
final Sym quasiquoteSym = Keyword("quasiquote");
final Sym quoteSym = Keyword("quote");
final Sym setqSym = Keyword("setq");

// Donjure Keywords
final Sym defSym = Keyword("def");
final Sym doSym = Keyword("do");
final Sym fnSym = Keyword("fn");
final Sym letSym = Keyword("let");
final Sym loopSym = Keyword("loop");
final Sym recurSym = Keyword("recur");
final Sym trySym = Keyword("try");
final Sym catchSym = Sym("catch");

/// Makes a Lisp interpreter initialized with [prelude].
Future<Interp> makeInterp() async {
  // Dart initializes static variables lazily.  Therefore, all keywords are
  // referred explicitly here so that they are initialized as keywords
  // before any occurrences of symbols of their names.
  [
    condSym,
    lambdaSym,
    macroSym,
    prognSym,
    quasiquoteSym,
    quoteSym,
    setqSym,
    defSym,
    doSym,
    fnSym,
    letSym,
    loopSym,
    recurSym,
    trySym,
  ];

  var interp = Interp();
  Future<String> fs = new Future.value(prelude);
  Stream<String> ss = new Stream.fromFuture(fs);
  await run(interp, ss);
  return interp;
}

/// Lisp initialization script
const String prelude = """
(setq defmacro
      (macro (name args &rest body)
             `(progn (setq ,name (macro ,args ,@body))
                     ',name)))

(defmacro defun (name args &rest body)
  `(progn (setq ,name (lambda ,args ,@body))
          ',name))

(defun caar (x) (car (car x)))
(defun cadr (x) (car (cdr x)))
(defun cdar (x) (cdr (car x)))
(defun cddr (x) (cdr (cdr x)))
(defun caaar (x) (car (car (car x))))
(defun caadr (x) (car (car (cdr x))))
(defun cadar (x) (car (cdr (car x))))
(defun caddr (x) (car (cdr (cdr x))))
(defun cdaar (x) (cdr (car (car x))))
(defun cdadr (x) (cdr (car (cdr x))))
(defun cddar (x) (cdr (cdr (car x))))
(defun cdddr (x) (cdr (cdr (cdr x))))
(defun not (x) (eq x nil))
(defun consp (x) (not (atom x)))
(defun print (x) (prin1 x) (terpri) x)
(defun identity (x) x)

(setq
 = eql
 rem %
 null not
 setcar rplaca
 setcdr rplacd)

(defun > (x y) (< y x))
(defun >= (x y) (not (< x y)))
(defun <= (x y) (not (< y x)))
(defun /= (x y) (not (= x y)))

(defun equal (x y)
  (cond ((atom x) (eql x y))
        ((atom y) nil)
        ((equal (car x) (car y)) (equal (cdr x) (cdr y)))))

(defmacro if (test then &rest else)
  `(cond (,test ,then)
         ,@(cond (else `((t ,@else))))))

(defmacro when (test &rest body)
  `(cond (,test ,@body)))

(defmacro let (args &rest body)
  ((lambda (vars vals)
     (defun vars (x)
       (cond (x (cons (if (atom (car x))
                          (car x)
                        (caar x))
                      (vars (cdr x))))))
     (defun vals (x)
       (cond (x (cons (if (atom (car x))
                          nil
                        (cadar x))
                      (vals (cdr x))))))
     `((lambda ,(vars args) ,@body) ,@(vals args)))
   nil nil))

(defmacro letrec (args &rest body)      ; (letrec ((v e) ...) body...)
  (let (vars setqs)
    (defun vars (x)
      (cond (x (cons (caar x)
                     (vars (cdr x))))))
    (defun sets (x)
      (cond (x (cons `(setq ,(caar x) ,(cadar x))
                     (sets (cdr x))))))
    `(let ,(vars args) ,@(sets args) ,@body)))

(defun _append (x y)
  (if (null x)
      y
    (cons (car x) (_append (cdr x) y))))
(defmacro append (x &rest y)
  (if (null y)
      x
    `(_append ,x (append ,@y))))

(defmacro and (x &rest y)
  (if (null y)
      x
    `(cond (,x (and ,@y)))))

(defun mapcar (f x)
  (and x (cons (f (car x)) (mapcar f (cdr x)))))

(defmacro or (x &rest y)
  (if (null y)
      x
    `(cond (,x)
           ((or ,@y)))))

(defun listp (x)
  (or (null x) (consp x)))    ; NB (listp (lambda (x) (+ x 1))) => nil

(defun memq (key x)
  (cond ((null x) nil)
        ((eq key (car x)) x)
        (t (memq key (cdr x)))))

(defun member (key x)
  (cond ((null x) nil)
        ((equal key (car x)) x)
        (t (member key (cdr x)))))

(defun assq (key alist)
  (cond (alist (let ((e (car alist)))
                 (if (and (consp e) (eq key (car e)))
                     e
                   (assq key (cdr alist)))))))

(defun assoc (key alist)
  (cond (alist (let ((e (car alist)))
                 (if (and (consp e) (equal key (car e)))
                     e
                   (assoc key (cdr alist)))))))

(defun _nreverse (x prev)
  (let ((next (cdr x)))
    (setcdr x prev)
    (if (null next)
        x
      (_nreverse next x))))
(defun nreverse (list)            ; (nreverse '(a b c d)) => (d c b a)
  (cond (list (_nreverse list nil))))

(defun last (list)
  (if (atom (cdr list))
      list
    (last (cdr list))))

(defun nconc (&rest lists)
  (if (null (cdr lists))
      (car lists)
    (if (null (car lists))
        (apply nconc (cdr lists))
      (setcdr (last (car lists))
              (apply nconc (cdr lists)))
      (car lists))))

(defmacro while (test &rest body)
  (let ((loop (gensym)))
    `(letrec ((,loop (lambda () (cond (,test ,@body (,loop))))))
       (,loop))))

(defmacro dolist (spec &rest body) ; (dolist (name list [result]) body...)
  (let ((name (car spec))
        (list (gensym)))
    `(let (,name
           (,list ,(cadr spec)))
       (while ,list
         (setq ,name (car ,list))
         ,@body
         (setq ,list (cdr ,list)))
       ,@(if (cddr spec)
             `((setq ,name nil)
               ,(caddr spec))))))

(defmacro dotimes (spec &rest body) ; (dotimes (name count [result]) body...)
  (let ((name (car spec))
        (count (gensym)))
    `(let ((,name 0)
           (,count ,(cadr spec)))
       (while (< ,name ,count)
         ,@body
         (setq ,name (+ ,name 1)))
       ,@(if (cddr spec)
             `(,(caddr spec))))))
""";

/*
  Copyright (c) 2015, 2016 OKI Software Co., Ltd.
  Copyright (c) 2018, 2019 SUZUKI Hisao

  Permission is hereby granted, free of charge, to any person obtaining a
  copy of this software and associated documentation files (the "Software"),
  to deal in the Software without restriction, including without limitation
  the rights to use, copy, modify, merge, publish, distribute, sublicense,
  and/or sell copies of the Software, and to permit persons to whom the
  Software is furnished to do so, subject to the following conditions:

  The above copyright notice and this permission notice shall be included in
  all copies or substantial portions of the Software.

  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.  IN NO EVENT SHALL
  THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
  FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
  DEALINGS IN THE SOFTWARE.
*/
