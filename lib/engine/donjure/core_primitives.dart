// Donjure core primitives — Dart functions that need type dispatch.
//
// These are the ~40 functions that MUST be in Dart because they:
// - dispatch on DjVector/DjHashMap/DjHashSet/DjAtom/Cell types
// - need access to the evaluator (apply, eval)
// - operate on Dart-level types (number?, string?, etc.)
//
// Everything else (defn, when, cond :else, map, filter, reduce, etc.)
// is defined in Donjure .dnj prelude files.

import 'evaluator.dart';
import 'persistent_vector.dart' show TransientVector;
import 'persistent_hash_map.dart' show TransientHashMap;
import 'types.dart';

/// Registers all core primitives on the given interpreter.
void registerCorePrimitives(Interp interp) {
  final def = interp.def;

  // ── Type predicates ──────────────────────────────────────────────

  def("nil?", 1, (List a) => a[0] == null ? true : false);
  def("some?", 1, (List a) => a[0] != null ? true : false);
  def("true?", 1, (List a) => a[0] == true ? true : false);
  def("false?", 1, (List a) => a[0] == false ? true : false);
  def("boolean?", 1, (List a) => (a[0] == true || a[0] == false) ? true : false);
  def("number?", 1, (List a) => (a[0] is num) ? true : false);
  def("integer?", 1, (List a) => (a[0] is int) ? true : false);
  def("float?", 1, (List a) => (a[0] is double) ? true : false);
  def("string?", 1, (List a) => (a[0] is String) ? true : false);
  def("keyword?", 1, (List a) => (a[0] is DjKeyword) ? true : false);
  def("symbol?", 1, (List a) => (a[0] is Sym && a[0] is! Keyword) ? true : false);
  def("vector?", 1, (List a) => (a[0] is DjVector) ? true : false);
  def("map?", 1, (List a) => (a[0] is DjHashMap) ? true : false);
  def("set?", 1, (List a) => (a[0] is DjHashSet) ? true : false);
  def("list?", 1, (List a) => (a[0] is Cell || a[0] == null) ? true : false);
  def("coll?", 1, (List a) =>
      (a[0] is DjVector || a[0] is DjHashMap || a[0] is DjHashSet ||
       a[0] is Cell || a[0] == null) ? true : false);
  def("sequential?", 1, (List a) =>
      (a[0] is DjVector || a[0] is Cell || a[0] == null) ? true : false);
  def("associative?", 1, (List a) =>
      (a[0] is DjHashMap || a[0] is DjVector) ? true : false);
  def("fn?", 1, (List a) =>
      (a[0] is Closure || a[0] is BuiltInFunc || a[0] is MultiFn) ? true : false);
  def("atom?", 1, (List a) => (a[0] is DjAtom) ? true : false);

  // ── Collection operations ────────────────────────────────────────

  def("count", 1, (List a) {
    var x = a[0];
    if (x == null) return 0;
    if (x is DjVector) return x.length;
    if (x is DjHashMap) return x.length;
    if (x is DjHashSet) return x.length;
    if (x is String) return x.length;
    if (x is Cell) {
      int n = 0;
      for (Cell? c = x; c != null; c = cdrCell(c)) n++;
      return n;
    }
    throw EvalException("count not supported on", x);
  });

  def("empty?", 1, (List a) {
    var x = a[0];
    if (x == null) return true;
    if (x is DjVector) return x.isEmpty ? true : false;
    if (x is DjHashMap) return x.isEmpty ? true : false;
    if (x is DjHashSet) return x.isEmpty ? true : false;
    if (x is String) return x.isEmpty ? true : false;
    if (x is Cell) return false; // Cell is never empty
    throw EvalException("empty? not supported on", x);
  });

  def("conj", -2, (List a) {
    var coll = a[0];
    Cell? items = a[1];
    if (coll == null) {
      // conj onto nil creates a list
      Cell? result;
      for (Cell? j = items; j != null; j = cdrCell(j)) {
        result = Cell(j.car, result);
      }
      return result;
    }
    if (coll is DjVector) {
      var result = coll;
      for (Cell? j = items; j != null; j = cdrCell(j)) {
        result = result.conj(j.car);
      }
      return result;
    }
    if (coll is DjHashSet) {
      var result = coll;
      for (Cell? j = items; j != null; j = cdrCell(j)) {
        result = result.conj(j.car);
      }
      return result;
    }
    if (coll is DjHashMap) {
      // conj expects [key value] vectors
      var result = coll;
      for (Cell? j = items; j != null; j = cdrCell(j)) {
        var entry = j.car;
        if (entry is DjVector && entry.length == 2) {
          result = result.assoc(entry[0]!, entry[1]);
        } else {
          throw EvalException("conj on map expects [k v] pairs", entry);
        }
      }
      return result;
    }
    if (coll is Cell) {
      var result = coll as Cell?;
      for (Cell? j = items; j != null; j = cdrCell(j)) {
        result = Cell(j.car, result);
      }
      return result;
    }
    throw EvalException("conj not supported on", coll);
  });

  def("first", 1, (List a) {
    var x = a[0];
    if (x == null) return null;
    if (x is DjVector) return x.isEmpty ? null : x[0];
    if (x is Cell) return x.car;
    throw EvalException("first not supported on", x);
  });

  def("rest", 1, (List a) {
    var x = a[0];
    if (x == null) return null;
    if (x is DjVector) {
      if (x.length <= 1) return DjVector.empty();
      return x.subvec(1);
    }
    if (x is Cell) return x.cdr;
    throw EvalException("rest not supported on", x);
  });

  def("next", 1, (List a) {
    var x = a[0];
    if (x == null) return null;
    if (x is DjVector) {
      if (x.length <= 1) return null;
      return x.subvec(1);
    }
    if (x is Cell) return x.cdr;
    throw EvalException("next not supported on", x);
  });

  def("last", 1, (List a) {
    var x = a[0];
    if (x == null) return null;
    if (x is DjVector) return x.isEmpty ? null : x[x.length - 1];
    if (x is Cell) {
      Cell c = x;
      while (c.cdr is Cell) c = c.cdr as Cell;
      return c.car;
    }
    throw EvalException("last not supported on", x);
  });

  def("peek", 1, (List a) {
    var x = a[0];
    if (x == null) return null;
    if (x is DjVector) return x.peek();
    if (x is Cell) return x.car; // Lists peek at the head (Clojure semantics)
    throw EvalException("peek not supported on", x);
  });

  def("pop", 1, (List a) {
    var x = a[0];
    if (x is DjVector) return x.pop();
    throw EvalException("pop not supported on", x);
  });

  def("nth", 2, (List a) {
    var coll = a[0];
    int n = a[1] as int;
    if (coll is DjVector) {
      if (n < 0 || n >= coll.length) throw EvalException("index out of bounds", n);
      return coll[n];
    }
    if (coll is Cell || coll == null) {
      Cell? c = coll as Cell?;
      for (int i = 0; i < n && c != null; i++) c = cdrCell(c);
      if (c == null) throw EvalException("index out of bounds", n);
      return c.car;
    }
    throw EvalException("nth not supported on", coll);
  });

  // get — works on maps, vectors, sets
  def("get", -2, (List a) {
    var coll = a[0];
    // Rest args: key [default]
    Cell? rest = a[1];
    if (rest == null) throw EvalException("get requires key argument", coll);
    var key = rest.car;
    var defaultVal = rest.cdr is Cell ? (rest.cdr as Cell).car : null;
    if (coll == null) return defaultVal;
    if (coll is DjHashMap) return coll.get(key as Object, defaultVal);
    if (coll is DjVector) {
      int idx = key as int;
      if (idx < 0 || idx >= coll.length) return defaultVal;
      return coll[idx];
    }
    if (coll is DjHashSet) return coll.contains(key) ? key : defaultVal;
    throw EvalException("get not supported on", coll);
  });

  def("assoc", -2, (List a) {
    var coll = a[0];
    Cell? kvs = a[1];
    if (coll is DjHashMap) {
      var result = coll;
      while (kvs != null) {
        var key = kvs.car;
        kvs = cdrCell(kvs);
        if (kvs == null) throw EvalException("assoc requires even args", key);
        result = result.assoc(key as Object, kvs.car);
        kvs = cdrCell(kvs);
      }
      return result;
    }
    if (coll is DjVector) {
      var result = coll;
      while (kvs != null) {
        int idx = kvs.car as int;
        kvs = cdrCell(kvs);
        if (kvs == null) throw EvalException("assoc requires even args", idx);
        result = result.assoc(idx, kvs.car);
        kvs = cdrCell(kvs);
      }
      return result;
    }
    if (coll == null) {
      // assoc on nil creates a map
      var result = DjHashMap.empty();
      while (kvs != null) {
        var key = kvs.car;
        kvs = cdrCell(kvs);
        if (kvs == null) throw EvalException("assoc requires even args", key);
        result = result.assoc(key as Object, kvs.car);
        kvs = cdrCell(kvs);
      }
      return result;
    }
    throw EvalException("assoc not supported on", coll);
  });

  def("dissoc", -2, (List a) {
    var coll = a[0];
    Cell? keys = a[1];
    if (coll is DjHashMap) {
      var result = coll;
      for (Cell? j = keys; j != null; j = cdrCell(j)) {
        result = result.dissoc(j.car);
      }
      return result;
    }
    if (coll == null) return null;
    throw EvalException("dissoc not supported on", coll);
  });

  def("merge", -1, (List a) {
    Cell? maps = a[0];
    DjHashMap result = DjHashMap.empty();
    for (Cell? j = maps; j != null; j = cdrCell(j)) {
      var m = j.car;
      if (m == null) continue;
      if (m is! DjHashMap) throw EvalException("merge requires maps", m);
      result = result.merge(m);
    }
    return result;
  });

  def("keys", 1, (List a) {
    var m = a[0];
    if (m == null) return null;
    if (m is DjHashMap) return DjVector(m.keys.toList());
    throw EvalException("keys requires a map", m);
  });

  def("vals", 1, (List a) {
    var m = a[0];
    if (m == null) return null;
    if (m is DjHashMap) return DjVector(m.values.toList());
    throw EvalException("vals requires a map", m);
  });

  def("contains?", 2, (List a) {
    var coll = a[0];
    var key = a[1];
    if (coll == null) return false;
    if (coll is DjHashMap) return coll.containsKey(key) ? true : false;
    if (coll is DjHashSet) return coll.contains(key) ? true : false;
    if (coll is DjVector) {
      int idx = key as int;
      return (idx >= 0 && idx < coll.length) ? true : false;
    }
    throw EvalException("contains? not supported on", coll);
  });

  def("disj", -2, (List a) {
    var s = a[0];
    Cell? items = a[1];
    if (s is DjHashSet) {
      var result = s;
      for (Cell? j = items; j != null; j = cdrCell(j)) {
        result = result.disj(j.car);
      }
      return result;
    }
    if (s == null) return null;
    throw EvalException("disj requires a set", s);
  });

  def("select-keys", 2, (List a) {
    var m = a[0];
    var ks = a[1];
    if (m == null) return DjHashMap.empty();
    if (m is! DjHashMap) throw EvalException("select-keys requires map", m);
    var entries = <Object?, Object?>{};
    if (ks is DjVector) {
      for (int i = 0; i < ks.length; i++) {
        var k = ks[i];
        if (m.containsKey(k)) entries[k] = m.get(k);
      }
    }
    return DjHashMap(entries);
  });

  // ── Conversion ───────────────────────────────────────────────────

  def("vec", 1, (List a) {
    var x = a[0];
    if (x == null) return DjVector.empty();
    if (x is DjVector) return x;
    if (x is Cell) {
      List<Object?> items = [];
      for (Cell? c = x; c != null; c = cdrCell(c)) items.add(c.car);
      return DjVector(items);
    }
    if (x is DjHashSet) return DjVector(x.toSet().toList());
    throw EvalException("vec not supported on", x);
  });

  def("set", 1, (List a) {
    var x = a[0];
    if (x == null) return DjHashSet.empty();
    if (x is DjHashSet) return x;
    if (x is DjVector) return DjHashSet(Set.from(x.toList()));
    if (x is Cell) {
      Set<Object?> items = {};
      for (Cell? c = x; c != null; c = cdrCell(c)) items.add(c.car);
      return DjHashSet(items);
    }
    throw EvalException("set not supported on", x);
  });

  def("hash-map", -1, (List a) {
    Cell? pairs = a[0];
    var entries = <Object?, Object?>{};
    while (pairs != null) {
      var key = pairs.car;
      pairs = cdrCell(pairs);
      if (pairs == null) throw EvalException("hash-map requires even args", key);
      entries[key] = pairs.car;
      pairs = cdrCell(pairs);
    }
    return DjHashMap(entries);
  });

  def("hash-set", -1, (List a) {
    Cell? items = a[0];
    Set<Object?> s = {};
    for (Cell? j = items; j != null; j = cdrCell(j)) {
      s.add(j.car);
    }
    return DjHashSet(s);
  });

  def("vector", -1, (List a) {
    Cell? items = a[0];
    List<Object?> list = [];
    for (Cell? j = items; j != null; j = cdrCell(j)) {
      list.add(j.car);
    }
    return DjVector(list);
  });

  // ── String operations ────────────────────────────────────────────

  def("str", -1, (List a) {
    Cell? items = a[0];
    if (items == null) return "";
    var buf = StringBuffer();
    for (Cell? j = items; j != null; j = cdrCell(j)) {
      var v = j.car;
      if (v == null) {
        // nil prints as empty string in str
      } else if (v is String) {
        buf.write(v);
      } else if (v is DjKeyword) {
        buf.write(v.toString());
      } else {
        buf.write(str(v, false));
      }
    }
    return buf.toString();
  });

  def("pr-str", -1, (List a) {
    Cell? items = a[0];
    if (items == null) return "";
    var parts = <String>[];
    for (Cell? j = items; j != null; j = cdrCell(j)) {
      parts.add(str(j.car, true));
    }
    return parts.join(" ");
  });

  def("subs", -2, (List a) {
    String s = a[0] as String;
    Cell? rest = a[1];
    if (rest == null) throw EvalException("subs requires start index", s);
    int start = rest.car as int;
    int? end;
    if (rest.cdr is Cell) end = (rest.cdr as Cell).car as int;
    return s.substring(start, end);
  });

  def("name", 1, (List a) {
    var x = a[0];
    if (x is DjKeyword) return x.name;
    if (x is Sym) return x.name;
    if (x is String) return x;
    throw EvalException("name requires keyword, symbol, or string", x);
  });

  def("namespace", 1, (List a) {
    var x = a[0];
    if (x is DjKeyword) return x.namespace;
    return null;
  });

  def("keyword", 1, (List a) {
    var x = a[0];
    if (x is DjKeyword) return x;
    if (x is String) return DjKeyword(x);
    if (x is Sym) return DjKeyword(x.name);
    throw EvalException("keyword requires string or symbol", x);
  });

  def("symbol", 1, (List a) {
    var x = a[0];
    if (x is Sym) return x;
    if (x is String) return Sym(x);
    throw EvalException("symbol requires string", x);
  });

  // ── Atoms ────────────────────────────────────────────────────────

  // Override nukata's 'atom' which tests if something is not a cons cell
  interp.globals[Sym("atom")] = BuiltInFunc("atom", 1, (List a) {
    // In Donjure, (atom x) creates an atom. Use atom? to check type.
    return DjAtom(a[0]);
  });

  def("deref", 1, (List a) {
    var x = a[0];
    if (x is DjAtom) return x.value;
    throw EvalException("deref requires an atom", x);
  });

  def("reset!", 2, (List a) {
    var atom = a[0];
    if (atom is! DjAtom) throw EvalException("reset! requires an atom", atom);
    return atom.reset(a[1]);
  });

  def("swap!", -2, (List a) {
    var atom = a[0];
    if (atom is! DjAtom) throw EvalException("swap! requires an atom", atom);
    Cell? rest = a[1];
    if (rest == null) throw EvalException("swap! requires a function", atom);
    var fn = rest.car;
    // Build arg list: (current-val extra-args...)
    Cell? extraArgs = cdrCell(rest);
    Cell? argList = Cell(qqQuote(atom.value), null);
    if (extraArgs != null) {
      // Append extra args
      Cell? tail = argList;
      for (Cell? j = extraArgs; j != null; j = cdrCell(j)) {
        var next = Cell(qqQuote(j.car), null);
        tail!.cdr = next;
        tail = next;
      }
    }
    var newVal = interp.eval(Cell(fn, argList), null);
    return atom.reset(newVal);
  });

  def("compare-and-set!", 3, (List a) {
    var atom = a[0];
    if (atom is! DjAtom) throw EvalException("compare-and-set! requires atom", atom);
    return atom.compareAndSet(a[1], a[2]) ? true : false;
  });

  def("add-watch", 3, (List a) {
    var atom = a[0];
    if (atom is! DjAtom) throw EvalException("add-watch requires atom", atom);
    final fn = a[2];
    final dartFn = fn is Closure
        ? (Object key, Object? ref, Object? oldVal, Object? newVal) =>
            interp.eval(Cell(fn, Cell(key, Cell(ref, Cell(oldVal, Cell(newVal, null))))), null)
        : fn as Function;
    atom.addWatch(a[1] as Object, dartFn);
    return atom;
  });

  def("remove-watch", 2, (List a) {
    var atom = a[0];
    if (atom is! DjAtom) throw EvalException("remove-watch requires atom", atom);
    atom.removeWatch(a[1] as Object);
    return atom;
  });

  // ── Comparison & equality ────────────────────────────────────────

  def("=", -1, (List a) {
    Cell? items = a[0];
    if (items == null) return true;
    var first = items.car;
    for (Cell? j = cdrCell(items); j != null; j = cdrCell(j)) {
      if (!_djEquals(first, j.car)) return false;
    }
    return true;
  });

  def("not=", 2, (List a) => _djEquals(a[0], a[1]) ? false : true);

  def(">", 2, (List a) => (compare(a[0], a[1]) > 0) ? true : false);
  def(">=", 2, (List a) => (compare(a[0], a[1]) >= 0) ? true : false);
  def("<=", 2, (List a) => (compare(a[0], a[1]) <= 0) ? true : false);
  // Note: < is already defined in nukata as returning true/nil.
  // We override to return true/false for Clojure compatibility.
  interp.globals[Sym("<")] = BuiltInFunc("<", 2,
      (List a) => (compare(a[0], a[1]) < 0) ? true : false);

  def("max", -1, (List a) {
    Cell? items = a[0];
    if (items == null) throw EvalException("max requires at least one arg", "nil");
    var best = items.car;
    for (Cell? j = cdrCell(items); j != null; j = cdrCell(j)) {
      if (compare(j.car, best) > 0) best = j.car;
    }
    return best;
  });

  def("min", -1, (List a) {
    Cell? items = a[0];
    if (items == null) throw EvalException("min requires at least one arg", "nil");
    var best = items.car;
    for (Cell? j = cdrCell(items); j != null; j = cdrCell(j)) {
      if (compare(j.car, best) < 0) best = j.car;
    }
    return best;
  });

  // ── Math ─────────────────────────────────────────────────────────

  def("inc", 1, (List a) => add(a[0], 1));
  def("dec", 1, (List a) => subtract(a[0], 1));
  def("abs", 1, (List a) {
    var x = a[0];
    return (compare(x, 0) < 0) ? subtract(0, x) : x;
  });
  def("pos?", 1, (List a) => (compare(a[0], 0) > 0) ? true : false);
  def("neg?", 1, (List a) => (compare(a[0], 0) < 0) ? true : false);
  def("zero?", 1, (List a) => (compare(a[0], 0) == 0) ? true : false);
  def("even?", 1, (List a) => ((a[0] as int) % 2 == 0) ? true : false);
  def("odd?", 1, (List a) => ((a[0] as int) % 2 != 0) ? true : false);

  // ── Logic ────────────────────────────────────────────────────────

  def("not", 1, (List a) {
    var x = a[0];
    return (x == null || x == false) ? true : false;
  });

  def("identical?", 2, (List a) => identical(a[0], a[1]) ? true : false);

  // ── Identity / utility ──────────────────────────────────────────

  def("identity", 1, (List a) => a[0]);

  // ── Apply (polymorphic) ──────────────────────────────────────────

  // Override nukata's apply to handle Donjure collections as arg lists
  interp.globals[Sym("apply")] = BuiltInFunc("apply", -1, (List a) {
    Cell? items = a[0];
    if (items == null) throw EvalException("apply requires fn and args", "nil");
    var fn = items.car;
    items = cdrCell(items);
    if (items == null) throw EvalException("apply requires args", fn ?? "nil");

    // Collect all args except last, then spread last (which must be sequential)
    List<Object?> allArgs = [];
    while (items != null) {
      if (items.cdr == null) {
        // Last arg — spread it
        var lastArg = items.car;
        if (lastArg is DjVector) {
          for (int i = 0; i < lastArg.length; i++) allArgs.add(lastArg[i]);
        } else if (lastArg is Cell) {
          for (Cell? c = lastArg; c != null; c = cdrCell(c)) allArgs.add(c.car);
        } else if (lastArg == null) {
          // nil as last arg = no additional args
        } else {
          throw EvalException("apply last arg must be sequential", lastArg);
        }
      } else {
        allArgs.add(items.car);
      }
      items = cdrCell(items);
    }

    // Build Cell arg list and eval
    Cell? argList;
    for (int i = allArgs.length - 1; i >= 0; i--) {
      argList = Cell(qqQuote(allArgs[i]), argList);
    }
    return interp.eval(Cell(fn, argList), null);
  });

  // ── Printing ─────────────────────────────────────────────────────

  def("println", -1, (List a) {
    Cell? items = a[0];
    var buf = StringBuffer();
    bool first = true;
    for (Cell? j = items; j != null; j = cdrCell(j)) {
      if (!first) buf.write(' ');
      first = false;
      var v = j.car;
      if (v == null) {
        buf.write('nil');
      } else if (v is String) {
        buf.write(v);
      } else {
        buf.write(str(v, false));
      }
    }
    interp.cout.writeln(buf.toString());
    return null;
  });

  def("prn", -1, (List a) {
    Cell? items = a[0];
    var buf = StringBuffer();
    bool first = true;
    for (Cell? j = items; j != null; j = cdrCell(j)) {
      if (!first) buf.write(' ');
      first = false;
      buf.write(str(j.car, true));
    }
    interp.cout.writeln(buf.toString());
    return null;
  });

  // ── Seq operations (Dart-level for performance) ──────────────────

  def("range", -1, (List a) {
    Cell? args = a[0];
    int start, end, step;
    if (args == null) {
      throw EvalException("range requires at least one argument", "nil");
    }
    var first = args.car;
    var second = cdrCell(args);
    if (second == null) {
      // (range n) => 0..n-1
      start = 0; end = first as int; step = 1;
    } else {
      start = first as int; end = second.car as int;
      var third = cdrCell(second);
      step = third != null ? third.car as int : 1;
    }
    List<Object?> items = [];
    if (step > 0) {
      for (int i = start; i < end; i += step) items.add(i);
    } else if (step < 0) {
      for (int i = start; i > end; i += step) items.add(i);
    }
    return DjVector(items);
  });

  def("repeat", 2, (List a) {
    int n = a[0] as int;
    var val = a[1];
    return DjVector(List.filled(n, val));
  });

  def("reverse", 1, (List a) {
    var x = a[0];
    if (x == null) return null;
    if (x is DjVector) return DjVector(x.toList().reversed.toList());
    if (x is Cell) {
      Cell? result;
      for (Cell? c = x; c != null; c = cdrCell(c)) {
        result = Cell(c.car, result);
      }
      return result;
    }
    if (x is String) return String.fromCharCodes(x.codeUnits.reversed);
    throw EvalException("reverse not supported on", x);
  });

  def("concat", -1, (List a) {
    Cell? seqs = a[0];
    List<Object?> items = [];
    for (Cell? j = seqs; j != null; j = cdrCell(j)) {
      var seq = j.car;
      if (seq == null) continue;
      if (seq is DjVector) {
        for (int i = 0; i < seq.length; i++) items.add(seq[i]);
      } else if (seq is Cell) {
        for (Cell? c = seq; c != null; c = cdrCell(c)) items.add(c.car);
      } else {
        throw EvalException("concat requires sequences", seq);
      }
    }
    return DjVector(items);
  });

  def("into", 2, (List a) {
    var target = a[0];
    var source = a[1];
    if (source == null) return target ?? DjVector.empty();
    // Convert source to iterable
    List<Object?> items = [];
    if (source is DjVector) {
      items = source.toList();
    } else if (source is Cell) {
      for (Cell? c = source; c != null; c = cdrCell(c)) items.add(c.car);
    } else if (source is DjHashMap) {
      for (var e in source.entries) items.add(DjVector([e.key, e.value]));
    }

    if (target == null || target is DjVector) {
      // Use transient for O(n) bulk build instead of O(n log₃₂ n)
      final tv = (target as DjVector? ?? DjVector.empty()).asTransient();
      for (var item in items) tv.conj(item);
      return DjVector.fromTransient(tv);
    }
    if (target is DjHashMap) {
      final tm = target.asTransient();
      for (var item in items) {
        if (item is DjVector && item.length == 2) {
          tm.assoc(item[0], item[1]);
        }
      }
      return DjHashMap.fromTransient(tm);
    }
    if (target is DjHashSet) {
      var result = target;
      for (var item in items) result = result.conj(item);
      return result;
    }
    throw EvalException("into not supported on", target);
  });

  // ─── transient / persistent! ──────────────────────────────────────

  def("transient", 1, (List a) {
    final coll = a[0];
    if (coll is DjVector) return coll.asTransient();
    if (coll is DjHashMap) return coll.asTransient();
    throw EvalException("transient not supported on", coll);
  });

  def("persistent!", 1, (List a) {
    final coll = a[0];
    if (coll is TransientVector) return DjVector.fromTransient(coll);
    if (coll is TransientHashMap) return DjHashMap.fromTransient(coll);
    throw EvalException("persistent! not supported on", coll);
  });

  def("conj!", 2, (List a) {
    final coll = a[0];
    final val = a[1];
    if (coll is TransientVector) return coll.conj(val);
    if (coll is TransientHashMap) {
      if (val is DjVector && val.length == 2) {
        return coll.assoc(val[0], val[1]);
      }
      throw EvalException("conj! on transient map requires [k v]", val);
    }
    throw EvalException("conj! not supported on", coll);
  });

  def("assoc!", -1, (List a) {
    Cell? args = a[0];
    if (args == null) throw EvalException("assoc! requires at least 3 args", false);
    final coll = args.car;
    args = cdrCell(args);
    if (args == null || cdrCell(args) == null) {
      throw EvalException("assoc! requires key-value pairs", coll);
    }
    if (coll is TransientVector) {
      for (Cell? p = args; p != null; p = p.cdr is Cell ? cdrCell(p.cdr as Cell) : null) {
        final k = p.car;
        final vCell = cdrCell(p);
        if (vCell == null) throw EvalException("assoc! requires even key-value pairs", k);
        coll.assocN(k as int, vCell.car);
      }
      return coll;
    }
    if (coll is TransientHashMap) {
      for (Cell? p = args; p != null; p = p.cdr is Cell ? cdrCell(p.cdr as Cell) : null) {
        final k = p.car;
        final vCell = cdrCell(p);
        if (vCell == null) throw EvalException("assoc! requires even key-value pairs", k);
        coll.assoc(k, vCell.car);
      }
      return coll;
    }
    throw EvalException("assoc! not supported on", coll);
  });

  def("dissoc!", 2, (List a) {
    final coll = a[0];
    if (coll is TransientHashMap) return coll.without(a[1]);
    throw EvalException("dissoc! not supported on", coll);
  });

  def("repeatedly", 2, (List a) {
    int n = a[0] as int;
    var f = a[1];
    List<Object?> items = [];
    for (int i = 0; i < n; i++) {
      items.add(interp.eval(Cell(qqQuote(f), null), null));
    }
    return DjVector(items);
  });

  def("find", 2, (List a) {
    var m = a[0];
    var k = a[1];
    if (m == null) return null;
    if (m is DjHashMap) {
      if (!m.containsKey(k)) return null;
      return DjVector([k, m.get(k)]);
    }
    throw EvalException("find requires a map", m);
  });

  def("merge-with", -1, (List a) {
    Cell? args = a[0];
    if (args == null) return null;
    var f = args.car;
    var maps = cdrCell(args);
    DjHashMap result = DjHashMap.empty();
    for (Cell? j = maps; j != null; j = cdrCell(j)) {
      var m = j.car;
      if (m == null) continue;
      if (m is! DjHashMap) throw EvalException("merge-with requires maps", m);
      for (var e in m.entries) {
        if (result.containsKey(e.key)) {
          result = result.assoc(e.key,
            interp.eval(Cell(qqQuote(f), Cell(qqQuote(result.get(e.key)), Cell(qqQuote(e.value), null))), null));
        } else {
          result = result.assoc(e.key, e.value);
        }
      }
    }
    return result;
  });

  // ── Type coercion ────────────────────────────────────────────────

  def("int", 1, (List a) {
    var x = a[0];
    if (x is int) return x;
    if (x is double) return x.toInt();
    if (x is String) return int.parse(x);
    throw EvalException("cannot convert to int", x);
  });

  def("double", 1, (List a) {
    var x = a[0];
    if (x is double) return x;
    if (x is int) return x.toDouble();
    if (x is String) return double.parse(x);
    throw EvalException("cannot convert to double", x);
  });

  // ── Exceptions ───────────────────────────────────────────────────

  // ── Effects ──────────────────────────────────────────────────────
  // do-effects is now a Donjure macro in effects.dnj

  // ── Docs ─────────────────────────────────────────────────────────

  def("resolve", 1, (List a) {
    var sym = a[0];
    if (sym is Sym) {
      return interp.globals.containsKey(sym) ? interp.globals[sym] : null;
    }
    if (sym is DjKeyword) {
      var s = Sym(sym.name);
      return interp.globals.containsKey(s) ? interp.globals[s] : null;
    }
    return null;
  });

  def("fn-args", 1, (List a) {
    var f = a[0];
    if (f is Func) {
      int n = f.fixedArgs;
      List<Object?> args = [];
      for (int i = 0; i < n; i++) {
        args.add(DjKeyword("arg$i"));
      }
      if (f.hasRest) args.add(DjKeyword("&rest"));
      return DjVector(args);
    }
    return DjVector.empty();
  });

  def("syms-to-keywords", 1, (List a) {
    var v = a[0];
    if (v is DjVector) {
      List<Object?> result = [];
      for (int i = 0; i < v.length; i++) {
        var el = v[i];
        if (el is Sym) {
          result.add(DjKeyword(el.name));
        } else if (el is DjKeyword) {
          result.add(el);
        } else {
          result.add(el);
        }
      }
      return DjVector(result);
    }
    return DjVector.empty();
  });

  def("string-contains?", 2, (List a) {
    var s = a[0];
    var sub = a[1];
    if (s is String && sub is String) return s.contains(sub);
    return false;
  });

  def("throw", 1, (List a) {
    throw UserThrowException(a[0]);
  });

  // (eval expr) — evaluate a Donjure expression at runtime.
  def("eval", 1, (List a) => interp.eval(a[0], null));

  // ── Spec instrumentation ──────────────────────────────────────────

  /// (redef! 'sym value) — rebind a global symbol to a new value.
  /// Used by instrument/unstrument to swap function definitions.
  def("redef!", 2, (List a) {
    var sym = a[0];
    if (sym is Sym) {
      interp.globals[sym] = a[1];
      return a[1];
    }
    if (sym is DjKeyword) {
      interp.globals[Sym(sym.name)] = a[1];
      return a[1];
    }
    throw EvalException("redef! expects a symbol", a[0]);
  });

  // ── AST analysis for Structured Docs Level 2 ─────────────────────

  /// Special forms to exclude from :calls extraction.
  final specialForms = <String>{
    'quote', 'if', 'do', 'let', 'loop', 'fn', 'lambda', 'defn', 'defmacro',
    'cond', 'when', 'when-not', 'when-let', 'if-let', 'and', 'or',
    '->', '->>', 'as->', 'some->', 'def', 'setq', 'recur', 'cond%',
    'doseq', 'dotimes',
  };

  /// (extract-calls expr) — walk Cell tree, return vector of called function keywords.
  def("extract-calls", 1, (List a) {
    final calls = <String>{};
    _extractCalls(a[0], calls, specialForms);
    return DjVector(calls.map((n) => DjKeyword(n) as Object?).toList());
  });

  /// (extract-reads expr) — walk Cell tree, find (deref sym) patterns.
  def("extract-reads", 1, (List a) {
    final reads = <String>{};
    _extractReads(a[0], reads);
    return DjVector(reads.map((n) => DjKeyword(n) as Object?).toList());
  });

  /// (extract-effects expr) — walk Cell tree, find (effect :type ...) patterns.
  def("extract-effects", 1, (List a) {
    final effects = <String>{};
    _extractEffects(a[0], effects);
    return DjVector(effects.map((n) => DjKeyword(n) as Object?).toList());
  });
}

/// Deep equality for Donjure values.
bool _djEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return a == b;
  if (a is DjVector && b is DjVector) return a == b;
  if (a is DjHashMap && b is DjHashMap) return a == b;
  if (a is DjHashSet && b is DjHashSet) return a == b;
  return a == b;
}

/// Walk a Cell tree, collecting called function names (Sym at car position).
void _extractCalls(Object? expr, Set<String> calls, Set<String> specialForms) {
  if (expr is Cell) {
    final car = expr.car;
    if (car is Sym && !specialForms.contains(car.name)) {
      calls.add(car.name);
    }
    // Recurse into car (for nested forms) and cdr (rest of list)
    _extractCalls(car, calls, specialForms);
    _extractCalls(expr.cdr, calls, specialForms);
  } else if (expr is DjVector) {
    for (int i = 0; i < expr.length; i++) {
      _extractCalls(expr[i], calls, specialForms);
    }
  }
}

/// Walk a Cell tree, finding (deref sym) patterns → atom reads.
void _extractReads(Object? expr, Set<String> reads) {
  if (expr is Cell) {
    final car = expr.car;
    // Match (deref sym) pattern
    if (car is Sym && car.name == 'deref' && expr.cdr is Cell) {
      final arg = (expr.cdr as Cell).car;
      if (arg is Sym) reads.add(arg.name);
    }
    _extractReads(car, reads);
    _extractReads(expr.cdr, reads);
  } else if (expr is DjVector) {
    for (int i = 0; i < expr.length; i++) {
      _extractReads(expr[i], reads);
    }
  }
}

/// Walk a Cell tree, finding (effect :type ...) patterns → effect types.
void _extractEffects(Object? expr, Set<String> effects) {
  if (expr is Cell) {
    final car = expr.car;
    // Match (effect :type ...) pattern
    if (car is Sym && car.name == 'effect' && expr.cdr is Cell) {
      final arg = (expr.cdr as Cell).car;
      if (arg is DjKeyword) effects.add(arg.qualifiedName);
    }
    _extractEffects(car, effects);
    _extractEffects(expr.cdr, effects);
  } else if (expr is DjVector) {
    for (int i = 0; i < expr.length; i++) {
      _extractEffects(expr[i], effects);
    }
  }
}
