import 'package:flutter_test/flutter_test.dart';

import 'package:flutterlisp/engine/donjure/engine.dart';
import 'package:flutterlisp/engine/donjure/types.dart';

void main() {
  late DonjureEngine engine;

  setUp(() async {
    engine = DonjureEngine();
    await engine.ensureInitialized();
  });

  group('Phase 1: Reader — vectors', () {
    test('empty vector', () async {
      final result = await engine.eval('[]');
      expect(result, isA<DjVector>());
      expect((result as DjVector).length, equals(0));
    });

    test('vector with elements', () async {
      final result = await engine.eval('[1 2 3]');
      expect(result, isA<DjVector>());
      final v = result as DjVector;
      expect(v.length, equals(3));
      expect(v[0], equals(1));
      expect(v[1], equals(2));
      expect(v[2], equals(3));
    });

    test('nested vectors', () async {
      final result = await engine.eval('[1 [2 3] 4]');
      expect(result, isA<DjVector>());
      final v = result as DjVector;
      expect(v.length, equals(3));
      expect(v[1], isA<DjVector>());
      expect((v[1] as DjVector)[0], equals(2));
    });

    test('vector with mixed types', () async {
      final result = await engine.eval('[1 "hello" :foo]');
      expect(result, isA<DjVector>());
      final v = result as DjVector;
      expect(v[0], equals(1));
      expect(v[1], equals('hello'));
      expect(v[2], isA<DjKeyword>());
    });
  });

  group('Phase 1: Reader — maps', () {
    test('empty map', () async {
      final result = await engine.eval('{}');
      expect(result, isA<DjHashMap>());
      expect((result as DjHashMap).length, equals(0));
    });

    test('map with keyword keys', () async {
      final result = await engine.eval('{:a 1 :b 2}');
      expect(result, isA<DjHashMap>());
      final m = result as DjHashMap;
      expect(m.length, equals(2));
      expect(m.get(DjKeyword('a')), equals(1));
      expect(m.get(DjKeyword('b')), equals(2));
    });

    test('nested map', () async {
      final result = await engine.eval('{:x {:y 42}}');
      expect(result, isA<DjHashMap>());
      final m = result as DjHashMap;
      final inner = m.get(DjKeyword('x'));
      expect(inner, isA<DjHashMap>());
      expect((inner as DjHashMap).get(DjKeyword('y')), equals(42));
    });

    test('odd number of entries throws', () async {
      expect(
        () => engine.eval('{:a 1 :b}'),
        throwsA(anything),
      );
    });
  });

  group('Phase 1: Reader — sets', () {
    test('empty set', () async {
      final result = await engine.eval('#{}');
      expect(result, isA<DjHashSet>());
      expect((result as DjHashSet).length, equals(0));
    });

    test('set with elements', () async {
      final result = await engine.eval('#{1 2 3}');
      expect(result, isA<DjHashSet>());
      final s = result as DjHashSet;
      expect(s.length, equals(3));
      expect(s.contains(1), isTrue);
      expect(s.contains(2), isTrue);
      expect(s.contains(3), isTrue);
    });
  });

  group('Phase 1: Reader — keywords', () {
    test('simple keyword', () async {
      final result = await engine.eval(':foo');
      expect(result, isA<DjKeyword>());
      expect((result as DjKeyword).name, equals('foo'));
      expect(result.namespace, isNull);
    });

    test('namespaced keyword', () async {
      final result = await engine.eval(':ns/name');
      expect(result, isA<DjKeyword>());
      final kw = result as DjKeyword;
      expect(kw.namespace, equals('ns'));
      expect(kw.name, equals('name'));
    });

    test('keywords are interned', () async {
      final a = await engine.eval(':foo');
      final b = await engine.eval(':foo');
      expect(identical(a, b), isTrue);
    });

    test('keyword toString', () async {
      final result = await engine.eval(':hello');
      expect(result.toString(), equals(':hello'));
    });
  });

  group('Phase 1: Reader — deref shorthand', () {
    test('@expr expands to (deref expr)', () async {
      // We just test that the reader accepts @x without error.
      // Actual deref behavior is Phase 2.
      // For now, define deref so we can test the reader.
      engine.defineFunction('deref', (args) => 'derefed:${args[0]}');
      await engine.eval('(setq my-atom 42)');
      final result = await engine.eval('@my-atom');
      expect(result, equals('derefed:42'));
    });
  });

  group('Phase 1: Reader — anonymous function shorthand', () {
    test('#(+ % 1) is parsed as fn', () async {
      // #(+ % 1) should become (fn [%1] (+ %1 1))
      // We need + to work, which nukata has.
      final result = await engine.eval('(#(+ % 1) 5)');
      expect(result, equals(6));
    });

    test('#(+ %1 %2) with multiple args', () async {
      final result = await engine.eval('(#(+ %1 %2) 3 4)');
      expect(result, equals(7));
    });
  });

  group('Phase 1: Reader — form comment', () {
    test('#_ skips next form', () async {
      final result = await engine.eval('(+ 1 #_ 2 3)');
      expect(result, equals(4)); // 1 + 3, skipping 2
    });

    test('#_ with complex form', () async {
      final result = await engine.eval('(+ 1 #_ (this-would-error) 3)');
      expect(result, equals(4));
    });
  });

  group('Phase 1: Reader — regex literal', () {
    test('#"pattern" creates RegExp', () async {
      final result = await engine.eval(r'#"hello\d+"');
      expect(result, isA<RegExp>());
      expect((result as RegExp).hasMatch('hello123'), isTrue);
    });
  });
}
