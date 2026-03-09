import 'package:flutter/widgets.dart';

import '../engine/donjure/engine.dart';
import '../engine/donjure/types.dart';
import '../engine/lisp_engine.dart';

/// Reactive state atoms for the Lisp engine.
///
/// Each atom is a [ValueNotifier] that can be watched from Lisp to build
/// reactive Flutter widgets. State survives hot reload (Dart VM preserves it).
///
/// On nukata: uses named string atoms (def!, deref, swap!, reset!, watch).
/// On Donjure: integrates with native DjAtom system — `watch` accepts a
/// DjAtom directly and builds a reactive widget from it.
class StateAtoms {
  final Map<String, ValueNotifier<dynamic>> _atoms = {};

  /// Map from DjAtom → ValueNotifier for Donjure integration.
  final Map<DjAtom, ValueNotifier<dynamic>> _djAtoms = {};

  void installInto(LispEngine engine) {
    if (engine is DonjureEngine) {
      _installDonjure(engine);
    } else {
      _installNukata(engine);
    }
  }

  /// Donjure: integrates with native DjAtom via addWatch.
  /// Usage: (def a (atom 0)) (watch a (fn [v] (text (str v))))
  /// DjAtom.addWatch fires on every reset!/swap!/compare-and-set!,
  /// so we don't need to override those — just bridge the notification.
  void _installDonjure(LispEngine engine) {
    engine.defineFunction('watch', (args) {
      final djAtom = args[0] as DjAtom;
      final builder = args[1];

      // Lazily wrap DjAtom in a ValueNotifier and hook into addWatch
      final notifier = _djAtoms.putIfAbsent(djAtom, () {
        final n = ValueNotifier<dynamic>(djAtom.value);
        // Bridge DjAtom changes → ValueNotifier → Flutter rebuild
        final watchKey = Object();
        djAtom.addWatch(watchKey, (key, atom, oldVal, newVal) {
          n.value = newVal;
        });
        return n;
      });

      // Sync current value in case atom was mutated before watch
      notifier.value = djAtom.value;

      return ValueListenableBuilder(
        valueListenable: notifier,
        builder: (context, value, _) =>
            engine.apply(builder, [value]) as Widget,
      );
    });
  }

  /// Nukata: string-named atoms (original behavior).
  void _installNukata(LispEngine engine) {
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
