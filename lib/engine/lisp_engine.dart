/// Abstract interface for the Lisp interpreter engine.
///
/// Implementations wrap a concrete Lisp interpreter (e.g. nukata/lisp-in-dart)
/// and expose a uniform API for eval, function definition, and environment
/// inspection.
abstract class LispEngine {
  /// Human-readable name of the engine (e.g. "nukata").
  String get name;

  /// Dialect-specific syntax fragment for the LLM system prompt.
  String get systemPromptFragment;

  /// Evaluates a Lisp source string and returns the result.
  Future<dynamic> eval(String source);

  /// Registers a named function callable from Lisp.
  void defineFunction(String name, dynamic Function(List<dynamic> args) fn);

  /// Defines a named value in the global environment.
  void define(String name, dynamic value);

  /// Returns a snapshot of the current global environment.
  Map<String, String> getEnvironment();

  /// Applies a Lisp function (closure/lambda) to a list of arguments.
  dynamic apply(dynamic function, List<dynamic> args);

  /// Resets the engine to its initial state.
  void reset();
}
