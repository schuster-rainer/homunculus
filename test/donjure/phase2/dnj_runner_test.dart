// Donjure Phase 2 — .dnj test runner
//
// Loads the Donjure test framework and all .dnj test files,
// runs them through the engine, and reports results as Dart test assertions.
//
// Features:
// - Only prints errors (not passing tests)
// - Stops on first error within a file for fast feedback

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/engine.dart';
import 'package:flutterlisp/engine/donjure/types.dart';

void main() {
  late DonjureEngine engine;

  /// Loads and evaluates a .dnj file.
  Future<void> loadDnj(String path) async {
    final file = File(path);
    if (!file.existsSync()) {
      fail('File not found: $path');
    }
    final source = file.readAsStringSync();
    await engine.eval(source);
  }

  /// Resolves a path relative to the project root.
  String projectPath(String relative) {
    var dir = Directory.current;
    while (!File('${dir.path}/pubspec.yaml').existsSync()) {
      final parent = dir.parent;
      if (parent.path == dir.path) {
        return '${Directory.current.path}/$relative';
      }
      dir = parent;
    }
    return '${dir.path}/$relative';
  }

  group('Donjure .dnj test suite', () {
    setUp(() async {
      engine = DonjureEngine();
      await engine.ensureInitialized();

      // Load test framework
      await loadDnj(projectPath('lib/engine/donjure/prelude/test.dnj'));
    });

    final testsDir = Directory(projectPath('test/donjure/phase2/tests'));
    final testFiles = testsDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.dnj'))
        .map((f) => f.uri.pathSegments.last)
        .toList()
      ..sort();

    for (final file in testFiles) {
      test(file, () async {
        // Reset test state for each file
        await engine.eval('(reset! *tests* [])');
        await engine.eval('(reset! *results* {:pass 0 :fail 0 :errors []})');

        // Load test file — catch eval errors for better reporting
        try {
          await loadDnj(projectPath('test/donjure/phase2/tests/$file'));
        } catch (e) {
          fail('$file failed to load: $e');
        }

        // Run all tests
        dynamic result;
        try {
          result = await engine.eval('(run-all-tests)');
        } catch (e) {
          fail('$file run-all-tests failed: $e');
        }

        // Extract results
        expect(result, isA<DjHashMap>(),
            reason: '$file: run-all-tests returned ${result.runtimeType}');
        final resultMap = result as DjHashMap;
        final pass = resultMap.get(DjKeyword('pass'));
        final failCount = resultMap.get(DjKeyword('fail'));
        final errors = resultMap.get(DjKeyword('errors'));

        // Only print on failure — show the specific errors
        if (failCount is int && failCount > 0) {
          // ignore: avoid_print
          print('\n  ERRORS in $file ($pass passed, $failCount failed):');
          if (errors is DjVector) {
            for (int i = 0; i < errors.length; i++) {
              // ignore: avoid_print
              print('    ${errors[i]}');
            }
          }
        }

        // Assert no failures
        expect(failCount, 0, reason: '$file had $failCount failures');
        expect(pass, greaterThan(0), reason: '$file had no passing tests');
      });
    }
  });
}
