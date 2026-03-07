import 'dart:io';

import '../engine/lisp_engine.dart';

/// Classification of Lisp expressions for auto-save purposes.
enum ExprKind {
  /// State definitions (def!, defun, setq). Always saved.
  definition,

  /// UI-producing expressions. Always saved.
  ui,

  /// Transient expressions (queries, side-effect-only). Skipped on save.
  expression,
}

/// Result of replaying a single expression.
class ReplayResult {
  final String source;
  final dynamic result;
  final Object? error;

  ReplayResult(this.source, this.result, this.error);

  bool get succeeded => error == null;
}

/// Manages session persistence via .lisp files.
///
/// Dehydrates the session before hot reload, rehydrates after. The boot
/// sequence replays prelude_user.lisp then current.lisp to restore state.
class SessionStore {
  final List<_RecordedExpr> _history = [];
  late Directory _baseDir;
  bool _initialized = false;

  /// Initializes with a base directory for storing .lisp files.
  /// In production, use getApplicationDocumentsDirectory() + '/flutterlisp'.
  Future<void> init(String basePath) async {
    _baseDir = Directory(basePath);
    await _baseDir.create(recursive: true);
    await Directory('${_baseDir.path}/saved').create(recursive: true);
    _initialized = true;
  }

  void _ensureInit() {
    if (!_initialized) throw StateError('SessionStore not initialized');
  }

  /// Records an expression in history for later save.
  void record(String source, {ExprKind kind = ExprKind.expression}) {
    _history.add(_RecordedExpr(source, kind));
  }

  /// Saves current session to current.lisp (called before reload).
  Future<void> autoSave() async {
    _ensureInit();
    final content = exportDefinitions();
    await File('${_baseDir.path}/current.lisp').writeAsString(content);
  }

  /// Saves the session under a named file.
  Future<String> saveAs(String name) async {
    _ensureInit();
    final path = '${_baseDir.path}/saved/$name.lisp';
    final content = exportDefinitions();
    await File(path).writeAsString(content);
    return path;
  }

  /// Lists all named saved sessions.
  Future<List<String>> listSaved() async {
    _ensureInit();
    final dir = Directory('${_baseDir.path}/saved');
    if (!await dir.exists()) return [];
    return dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.lisp'))
        .map((f) => f.uri.pathSegments.last.replaceAll('.lisp', ''))
        .toList();
  }

  /// Replays a .lisp file, evaluating each expression.
  Future<List<ReplayResult>> replay(String path, LispEngine engine) async {
    final file = File(path);
    if (!await file.exists()) return [];
    final content = await file.readAsString();
    return _replaySource(content, engine);
  }

  /// Full boot sequence: prelude_user.lisp → current.lisp.
  Future<List<ReplayResult>> boot(LispEngine engine) async {
    _ensureInit();
    final results = <ReplayResult>[];

    final preludePath = '${_baseDir.path}/prelude_user.lisp';
    if (await File(preludePath).exists()) {
      results.addAll(await replay(preludePath, engine));
    }

    final currentPath = '${_baseDir.path}/current.lisp';
    if (await File(currentPath).exists()) {
      results.addAll(await replay(currentPath, engine));
    }

    return results;
  }

  /// Exports only definitions and UI expressions (skips transient).
  String exportDefinitions() {
    final buffer = StringBuffer();
    for (final expr in _history) {
      if (expr.kind == ExprKind.expression) continue;
      buffer.writeln(expr.source);
    }
    return buffer.toString();
  }

  /// Appends to prelude_user.lisp (survives all sessions).
  Future<void> saveToPrelude(String source) async {
    _ensureInit();
    final file = File('${_baseDir.path}/prelude_user.lisp');
    await file.writeAsString('$source\n', mode: FileMode.append);
  }

  /// Clears in-memory history.
  void clearHistory() => _history.clear();

  Future<List<ReplayResult>> _replaySource(
      String content, LispEngine engine) async {
    final results = <ReplayResult>[];
    // Split on blank lines or evaluate as a whole.
    // For simplicity, eval the entire content as one source string.
    // The engine will parse and eval each top-level expression.
    try {
      final result = await engine.eval(content);
      results.add(ReplayResult(content, result, null));
    } catch (e) {
      results.add(ReplayResult(content, null, e));
    }
    return results;
  }
}

class _RecordedExpr {
  final String source;
  final ExprKind kind;
  _RecordedExpr(this.source, this.kind);
}
