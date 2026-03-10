// Nukata Lisp 2.00.0 in Dart 2.5 (H27.03.16/R01.11.02) by SUZUKI Hisao
// Vendored and adapted for Flutter (removed dart:io, migrated to null safety).

import "dart:async";

import 'ast.dart';
export 'ast.dart';

import 'coverage.dart';
import 'types.dart';

/// Sentinel value for nil in globals map (Map<Sym, Object> can't store null).
final Object _nilSentinel = Object();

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
    var gensymCounterSym = Sym("*gensym-counter*");
    globals[gensymCounterSym] = 1;
    def("gensym", -1, (List a) {
      int i = globals[gensymCounterSym] as int;
      globals[gensymCounterSym] = i + 1;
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
            if (fn is Sym) {
              fn = globals[fn];
              if (fn == null) throw EvalException("undefined", x.car);
            } else {
              fn = eval(fn, env);
            }

            if (fn is Closure) {
              env = fn.makeEnv(eval, arg, env);
              x = _evalProgN(fn.body, env);
            } else if (fn is MultiFn) {
              int argCount = (arg == null) ? 0 : arg.length;
              Closure selected = fn.resolve(argCount);
              env = selected.makeEnv(eval, arg, env);
              x = _evalProgN(selected.body, env);
            } else if (fn is Macro) {
              final origLoc = x.loc;
              x = fn.expandWith(eval, arg);
              if (origLoc != null && x is Cell && x.loc == null) {
                x.loc = origLoc;
              }
            } else if (fn is BuiltInFunc) {
              return fn.evalWith(eval, arg, env);
            } else if (fn is DjKeyword) {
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
          List<Object?> items = [];
          for (int i = 0; i < x.length; i++) {
            items.add(eval(x[i], env));
          }
          return DjVector(items);
        } else if (x is DjHashMap) {
          Map<Object, Object?> entries = {};
          for (var e in x.entries) {
            var k = eval(e.key, env);
            var v = eval(e.value, env);
            entries[k as Object] = v;
          }
          return DjHashMap(entries);
        } else if (x is DjHashSet) {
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
      j = cdrCell(j);
      if (j == null)
        return x; // The tail expression will be evaluated at the caller.
      eval(x, env);
    }
  }

  /// Evaluates a conditional expression and returns the selection unevaluated.
  _evalCond(Cell? j, Cell? env, [SourceLoc? formLoc]) {
    int clauseIdx = 0;
    for (; j != null; j = cdrCell(j!)) {
      var clause = j!.car;
      if (clause is Cell) {
        var result = eval(clause.car, env);
        bool taken = result != null && result != false; // Clojure truthiness
        final loc = clause.loc ?? formLoc;
        if (loc != null) {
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
    body = _expandMacros(body, 20);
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
        if (k is Sym) k = globals[k];
        if (k is Macro) {
          Cell? d = cdrCell(j);
          var z = k.expandWith(eval, d);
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
      Cell? argList = _djVectorToArgList(first);
      Cell? body = cdrCell(arg);
      Cell? compileArg = Cell(argList, body);
      return _compile(compileArg, env, Closure.make);
    } else if (first is Cell && first.car is DjVector) {
      return _compileMultiFn(arg, env);
    } else {
      return _compile(arg, env, Closure.make);
    }
  }

  /// Converts [x y & rest] DjVector to Cell arglist (x y &rest rest).
  static Cell? _djVectorToArgList(DjVector vec) {
    List<Object?> items = [];
    for (int i = 0; i < vec.length; i++) {
      var item = vec[i];
      if (item is Sym && item.name == '&') {
        items.add(restSym);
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
  _evalLet(Cell? arg, Cell? env) {
    if (arg == null) throw EvalException("let requires bindings", "null");
    var bindings = arg.car;

    if (bindings is DjVector) {
      if (bindings.length % 2 != 0) {
        throw EvalException(
          "let requires even number of binding forms",
          bindings,
        );
      }
      return _evalLetVec(bindings, cdrCell(arg), env);
    } else if (bindings is Cell) {
      return _evalLetPairs(bindings, cdrCell(arg), env);
    } else if (bindings == null) {
      return _evalLetVec(DjVector.empty(), cdrCell(arg), env);
    } else {
      throw EvalException("let requires vector or list bindings", bindings);
    }
  }

  /// Evaluates let with DjVector bindings [x 1 y (+ x 1)].
  _evalLetVec(DjVector bindings, Cell? body, Cell? env) {
    int pairCount = bindings.length ~/ 2;
    if (pairCount == 0) {
      return _evalProgN(body, env);
    }

    dynamic inner = Cell(doSym, body);
    for (int i = pairCount - 1; i >= 0; i--) {
      var sym = bindings[i * 2];
      if (sym is Arg) sym = sym.symbol;
      if (sym is! Sym) {
        throw EvalException("let binding name must be symbol", sym ?? "nil");
      }
      final val = bindings[i * 2 + 1];
      final fnForm = Cell(fnSym, Cell(DjVector([sym]), Cell(inner, null)));
      inner = Cell(fnForm, Cell(val, null));
    }

    return eval(inner, env);
  }

  /// nukata-style let: (let ((x 1) (y 2)) body)
  _evalLetPairs(Cell bindings, Cell? body, Cell? env) {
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

    for (int i = 0; i < pairCount; i++) {
      hadPrevious.add(globals.containsKey(syms[i]));
      saved.add(globals.containsKey(syms[i]) ? globals[syms[i]] : null);
    }

    try {
      for (int i = 0; i < pairCount; i++) {
        globals[syms[i]] = eval(initExprs[i], env) ?? _nilSentinel;
      }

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
  _evalTry(Cell? arg, Cell? env) {
    if (arg == null) throw EvalException("try requires a body", "try");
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
        );
      }
      return result;
    } on EvalException catch (ex) {
      if (arg.loc != null) {
        DnjCoverage.hitBranch(
          arg.loc!.file,
          arg.loc!.line,
          0,
          true,
        );
      }
      final errorVal = (ex is UserThrowException) ? ex.thrownValue : ex.message;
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
    int offset = 0;
    bool hasRest = false;
    for (; arg != null; arg = cdrCell(arg)) {
      var j = arg.car;
      if (hasRest) throw EvalException("2nd rest", j);
      if (j == restSym) {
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

//----------------------------------------------------------------------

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
  await run(interp.eval, ss);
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
