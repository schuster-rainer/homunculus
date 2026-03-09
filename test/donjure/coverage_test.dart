// Donjure .dnj branch coverage verification gate.
//
// Runs all .dnj tests with coverage instrumentation, then VERIFIES that every
// reachable branch path has been exercised. Exports LCOV for visualization.
//
// This test FAILS if any testable branch is uncovered — it's the CI gatekeeper
// for .dnj prelude coverage.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/coverage.dart';
import 'package:flutterlisp/engine/donjure/engine.dart';
import 'package:flutterlisp/engine/donjure/types.dart';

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

void main() {
  late DonjureEngine engine;

  setUpAll(() async {
    // Enable coverage collection
    DnjCoverage.enabled = true;
    DnjCoverage.reset();

    // Initialize engine (loads all prelude .dnj files WITH coverage tracking)
    engine = DonjureEngine();
    await engine.ensureInitialized();

    // Load test framework
    final testFramework =
        File(projectPath('lib/engine/donjure/prelude/test.dnj'));
    await engine.eval(testFramework.readAsStringSync());

    // Discover and run all .dnj test files
    final testsDir = Directory(projectPath('test/donjure/phase2/tests'));
    final testFiles = testsDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.dnj'))
        .map((f) => f.uri.pathSegments.last)
        .toList()
      ..sort();

    for (final file in testFiles) {
      await engine.eval('(reset! *tests* [])');
      await engine.eval('(reset! *results* {:pass 0 :fail 0 :errors []})');
      try {
        await engine.eval(
            File(projectPath('test/donjure/phase2/tests/$file'))
                .readAsStringSync());
        await engine.eval('(run-all-tests)');
      } catch (e) {
        // ignore: avoid_print
        print('Coverage run: $file failed: $e');
      }
    }

    DnjCoverage.enabled = false;
  });

  test('all .dnj tests pass', () async {
    // Re-run to get pass/fail counts
    DnjCoverage.enabled = true;
    final freshEngine = DonjureEngine();
    await freshEngine.ensureInitialized();
    final tf = File(projectPath('lib/engine/donjure/prelude/test.dnj'));
    await freshEngine.eval(tf.readAsStringSync());
    DnjCoverage.enabled = false;

    final testsDir = Directory(projectPath('test/donjure/phase2/tests'));
    final testFiles = testsDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.dnj'))
        .map((f) => f.uri.pathSegments.last)
        .toList()
      ..sort();

    int totalPass = 0;
    int totalFail = 0;
    final failures = <String>[];

    for (final file in testFiles) {
      await freshEngine.eval('(reset! *tests* [])');
      await freshEngine
          .eval('(reset! *results* {:pass 0 :fail 0 :errors []})');
      try {
        await freshEngine.eval(
            File(projectPath('test/donjure/phase2/tests/$file'))
                .readAsStringSync());
        final result = await freshEngine.eval('(run-all-tests)');
        if (result is DjHashMap) {
          final pass = (result.get(DjKeyword('pass')) as int?) ?? 0;
          final fail = (result.get(DjKeyword('fail')) as int?) ?? 0;
          totalPass += pass;
          totalFail += fail;
          if (fail > 0) failures.add('$file: $fail failures');
        }
      } catch (e) {
        totalFail++;
        failures.add('$file: $e');
      }
    }

    // ignore: avoid_print
    print('\n.dnj tests: $totalPass passed, $totalFail failed');
    expect(failures, isEmpty, reason: 'All .dnj tests must pass:\n${failures.join('\n')}');
  });

  test('coverage data collected', () {
    expect(DnjCoverage.lineHits, isNotEmpty,
        reason: 'Should have line coverage data');
    expect(DnjCoverage.branchHits, isNotEmpty,
        reason: 'Should have branch coverage data');
    expect(DnjCoverage.lineHits.keys, contains('core.dnj'));
  });

  test('100% line coverage for all prelude files', () {
    final files = DnjCoverage.lineHits.keys.toList()..sort();
    final failures = <String>[];

    for (final file in files) {
      final lines = DnjCoverage.lineHits[file]!;
      final unhit = lines.entries.where((e) => e.value == 0).toList();
      if (unhit.isNotEmpty) {
        failures.add('$file: ${unhit.length} lines with 0 hits '
            '(lines: ${unhit.map((e) => e.key).join(', ')})');
      }
    }

    expect(failures, isEmpty,
        reason: '100% line coverage required:\n${failures.join('\n')}');
  });

  test('100% reachable branch coverage for all prelude files', () {
    final files = DnjCoverage.branchHits.keys.toList()..sort();
    // Known untestable branches — structural limitations, not coverage gaps.
    // Each entry: 'file:line:clauseIdx:path' where path is 'true' or 'false'.
    // Currently empty — all branches are testable.
    const knownUntestable = <String>{};

    final uncovered = <String>[];
    int totalPaths = 0;
    int coveredPaths = 0;
    int skippedPaths = 0;

    for (final file in files) {
      final branches = DnjCoverage.branchHits[file]!;
      for (final entry in branches.entries) {
        final key = entry.key;
        final line = key.split(':')[0];
        final clauseIdx = key.split(':')[1];
        final trueHits = entry.value[true] ?? 0;
        final falseHits = entry.value[false] ?? 0;

        totalPaths += 2;
        if (trueHits > 0) coveredPaths++;
        if (falseHits > 0) coveredPaths++;

        if (trueHits == 0) {
          final id = '$file:$line:$clauseIdx:true';
          if (knownUntestable.contains(id)) {
            skippedPaths++;
          } else {
            uncovered.add('$file:$line clause $clauseIdx TRUE path (0 hits)');
          }
        }
        if (falseHits == 0) {
          final id = '$file:$line:$clauseIdx:false';
          if (knownUntestable.contains(id)) {
            skippedPaths++;
          } else {
            uncovered.add('$file:$line clause $clauseIdx FALSE path (0 hits)');
          }
        }
      }
    }

    // Print report
    // ignore: avoid_print
    print('\n=== .dnj Branch Verification Report ===');
    for (final file in files) {
      final branches = DnjCoverage.branchHits[file]!;
      int fileTotal = branches.length * 2;
      int fileHit = 0;
      for (final e in branches.values) {
        if ((e[true] ?? 0) > 0) fileHit++;
        if ((e[false] ?? 0) > 0) fileHit++;
      }
      final pct = fileTotal > 0 ? (fileHit * 100 / fileTotal).toStringAsFixed(0) : '100';
      final status = fileHit == fileTotal ? 'OK' : 'GAPS';
      // ignore: avoid_print
      print('  $file: $fileHit/$fileTotal paths ($pct%) [$status]');
    }
    // ignore: avoid_print
    print('  TOTAL: $coveredPaths/$totalPaths paths '
        '(${(coveredPaths * 100 / totalPaths).toStringAsFixed(1)}%)'
        '${skippedPaths > 0 ? ', $skippedPaths known untestable' : ''}');

    expect(uncovered, isEmpty,
        reason: '100% reachable branch coverage required. '
            'Uncovered paths:\n${uncovered.join('\n')}');
  });

  test('LCOV export valid and written', () {
    final lcov = DnjCoverage.toLcov();
    expect(lcov, contains('SF:core.dnj'));
    expect(lcov, contains('end_of_record'));

    // Validate structure
    final lines = lcov.split('\n');
    int sfCount = 0;
    int endCount = 0;
    for (final line in lines) {
      if (line.startsWith('SF:')) sfCount++;
      if (line == 'end_of_record') endCount++;
      if (line.startsWith('DA:')) {
        final parts = line.substring(3).split(',');
        expect(parts.length, 2, reason: 'DA format: $line');
      }
      if (line.startsWith('BRDA:')) {
        final parts = line.substring(5).split(',');
        expect(parts.length, 4, reason: 'BRDA format: $line');
      }
    }
    expect(sfCount, endCount, reason: 'SF/end_of_record mismatch');

    // Write LCOV file
    final coverageDir = Directory(projectPath('coverage'));
    if (!coverageDir.existsSync()) {
      coverageDir.createSync(recursive: true);
    }
    File(projectPath('coverage/dnj_lcov.info')).writeAsStringSync(lcov);
    // ignore: avoid_print
    print('\nLCOV written to: coverage/dnj_lcov.info');
  });
}
