import 'package:flutter/widgets.dart';

import '../engine/lisp_engine.dart';

/// Reactive state atoms for the Lisp engine.
///
/// Each atom is a [ValueNotifier] that can be watched from Lisp to build
/// reactive Flutter widgets. State survives hot reload (Dart VM preserves it).
class StateAtoms {
  final Map<String, ValueNotifier<dynamic>> _atoms = {};

  void installInto(LispEngine engine) {
    engine.defineFunction('def!', (args) {
      final name = args[0] as String;
      final value = args.length > 1 ? args[1] : null;
      _atoms[name] = ValueNotifier(value);
      return value;
    });

    engine.defineFunction('deref', (args) {
      final name = args[0] as String;
      final atom = _atoms[name];
      if (atom == null) throw StateError('Unknown atom: $name');
      return atom.value;
    });

    engine.defineFunction('swap!', (args) {
      final name = args[0] as String;
      final fn = args[1];
      final atom = _atoms[name];
      if (atom == null) throw StateError('Unknown atom: $name');
      atom.value = engine.apply(fn, [atom.value]);
      return atom.value;
    });

    engine.defineFunction('reset!', (args) {
      final name = args[0] as String;
      final atom = _atoms[name];
      if (atom == null) throw StateError('Unknown atom: $name');
      atom.value = args[1];
      return args[1];
    });

    engine.defineFunction('watch', (args) {
      final name = args[0] as String;
      final builder = args[1];
      final atom = _atoms[name];
      if (atom == null) throw StateError('Unknown atom: $name');
      return ValueListenableBuilder(
        valueListenable: atom,
        builder: (context, value, _) =>
            engine.apply(builder, [value]) as Widget,
      );
    });
  }

  /// Returns a snapshot of all atom values for serialization.
  Map<String, dynamic> snapshot() =>
      _atoms.map((k, v) => MapEntry(k, v.value));

  /// Returns the ValueNotifier for a given atom name, if it exists.
  ValueNotifier<dynamic>? getAtom(String name) => _atoms[name];

  /// Clears all atoms.
  void clear() => _atoms.clear();
}
