# Null-Safety Migration: nukata/lisp-in-dart

Vendored from https://github.com/nukata/lisp-in-dart (commit at HEAD as of 2026-03-07).

Original file: single `lisp.dart` (~1400 lines, Dart 2.5, pre-null-safety).

## Removed: `dart:io` dependency

The original uses `dart:io` for:
- `stdout` (default for `Interp.cout`) → replaced with `StringBuffer()`
- `stdin` (REPL input in `run()`) → removed interactive REPL path
- `File` (loading scripts from disk in `main()`) → removed `main()`
- `exit()` (built-in Lisp function + process exit) → removed both

The `run()` function now requires a non-null `Stream<String>` input.
The `main()` entry point is deleted entirely.

## Null-Safety Migration

The original code uses `null` pervasively for Lisp's `nil`. In Dart 3 null safety,
every type that can hold `nil` must be declared nullable.

### Pattern 1: `Cell` → `Cell?` in signatures

Lisp lists are `Cell` linked lists terminated by `null` (nil). Nearly every
function that takes or returns a `Cell` needs `Cell?`.

Affected signatures:
- `Cell? mapcar(Cell? j, fn(x))` — returns null for nil input
- `foldl(x, Cell? j, fn(y, z))` — iterates until j is null
- `Cell? cdrCell(Cell x)` — cdr can be nil
- `Func.makeFrame(Cell? arg)` — argument list can be nil
- `Func.evalFrame(List frame, Interp interp, Cell? env)` — env can be null
- `DefinedFunc` subclasses: `body` is `Cell?`, `env` is `Cell?`
- `FuncFactory` typedef: `Cell? body, Cell? env`
- `Interp.eval(x, Cell? env)` — top-level eval always passes null env
- `_evalProgN(Cell? j, Cell? env)`
- `_evalCond(Cell? j, Cell? env)`
- `_evalSetQ(Cell? j, Cell? env)`
- `_compile(Cell? arg, Cell? env, FuncFactory make)`
- `_expandMacros(j, int count)` — j can be Cell or null
- `_compileInners(j)` — same
- `_scanForArgs(j, ...)` — same
- `Reader._parseListBody()` → `Future<Cell?>`
- `str(x, ...)` — x is `Object?`
- `_strListBody(Cell x, int? count, Set<Cell>? printed)`

### Pattern 2: `List()` constructor removed in Dart 3

- `List(arity)` → `List.filled(arity, null)`
- `List<String>()` → `<String>[]`

### Pattern 3: Nullable map lookups / regex matches

- `globals[gensymCounterSym]` returns `Object?`, needs cast to `int`
- `RegExp.allMatches()` match groups return `String?`, need null filtering
- `Iterator<String?>` from regex matches needs proper typing

### Pattern 4: Factory constructor return types

- `factory Keyword(String name) => Sym(name, true);` — returns `Sym`, needs cast to `Keyword`
- Fixed with: `factory Keyword(String name) => Sym(name, true) as Keyword;`

### Pattern 5: Optional parameters need explicit defaults

- `str(x, [bool quoteString=true, int count, Set<Cell> printed])`
  → `str(x, [bool quoteString=true, int? count, Set<Cell>? printed])`

## Not Changed

- Core interpreter logic, evaluation semantics, macro expansion — all preserved
- `prelude` string (Lisp standard library) — unchanged
- `Sym` interning, `Cell` structure, `Arg` indexing — unchanged
- All arithmetic functions (`add`, `subtract`, etc.) — unchanged
- Quasi-quotation expansion — unchanged
