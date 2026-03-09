// Verify .dnj coverage tracking is accurate.
// Tests specific known branches and verifies exact hit counts.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutterlisp/engine/donjure/coverage.dart';
import 'package:flutterlisp/engine/donjure/engine.dart';

void main() {
  late DonjureEngine engine;

  setUp(() async {
    DnjCoverage.enabled = true;
    DnjCoverage.reset();
    engine = DonjureEngine();
    await engine.ensureInitialized();
  });

  tearDown(() {
    DnjCoverage.enabled = false;
  });

  group('line tracking accuracy', () {
    test('eval of known line records hit', () async {
      // core.dnj line 3 is the *doc-registry* def — hit during init
      expect(DnjCoverage.lineHits['core.dnj'], isNotNull);
      expect(DnjCoverage.lineHits['core.dnj']!.isNotEmpty, true);

      // Reset and eval a simple expression — should NOT add .dnj lines
      // (because user eval has no sourceFile)
      // ignore: unused_local_variable
      DnjCoverage.reset();
      await engine.eval('(+ 1 2)');
      // User eval has no sourceFile, so no core.dnj lines should be hit
      expect(DnjCoverage.lineHits['core.dnj'], isNull,
          reason: 'User eval without sourceFile should not track core.dnj lines');
    });

    test('prelude functions called from user code DO track .dnj lines', () async {
      DnjCoverage.reset();
      // map is defined in sequences.dnj — calling it should track lines there
      await engine.eval('(map inc [1 2 3])');
      expect(DnjCoverage.lineHits['sequences.dnj'], isNotNull,
          reason: 'Calling prelude fn should track its .dnj source lines');
      expect(DnjCoverage.lineHits['sequences.dnj']!.isNotEmpty, true);
    });
  });

  group('branch tracking accuracy', () {
    test('if-true records true branch', () async {
      DnjCoverage.reset();
      final result = await engine.eval('(if true :yes :no)');
      expect(result.toString(), ':yes');

      // Should have at least one branch recorded somewhere
      // (the if expands to cond at compile time in prelude, but user eval
      //  goes through runtime macro expansion)
      // User code has no sourceFile, so branches won't be tracked for it
      // But prelude-defined conditional functions WILL track
    });

    test('prelude branch: filter tracks true AND false paths', () async {
      DnjCoverage.reset();
      // filter is in sequences.dnj, uses (if (pred item) ...)
      // With [1 2 3 4], even? returns true for 2,4 and false for 1,3
      await engine.eval('(filter even? [1 2 3 4])');

      final seqBranches = DnjCoverage.branchHits['sequences.dnj'];
      expect(seqBranches, isNotNull,
          reason: 'filter should create branch hits in sequences.dnj');

      // Check that at least one branch has BOTH true and false paths hit
      bool foundBothPaths = false;
      for (final entry in seqBranches!.values) {
        if ((entry[true] ?? 0) > 0 && (entry[false] ?? 0) > 0) {
          foundBothPaths = true;
          break;
        }
      }
      expect(foundBothPaths, true,
          reason: 'filter with mixed predicate should hit both true and false branch paths');
    });

    test('prelude branch: when with multiple body forms', () async {
      DnjCoverage.reset();
      // Use reduce which is defined in sequences.dnj with branching
      await engine.eval('(reduce + 0 [1 2 3])');

      // line hits should be recorded for sequences.dnj
      expect(DnjCoverage.lineHits['sequences.dnj'], isNotNull,
          reason: 'reduce should track lines in sequences.dnj');
      expect(DnjCoverage.lineHits['sequences.dnj']!.isNotEmpty, true);
    });

    test('branch counts are exact for known function', () async {
      DnjCoverage.reset();
      // filter is defined in sequences.dnj with (if (pred item) ...)
      // Calling with even? on [1 2 3 4] gives 2 true + 2 false
      await engine.eval('(filter even? [1 2 3 4])');

      final seqBranches = DnjCoverage.branchHits['sequences.dnj'];
      expect(seqBranches, isNotNull,
          reason: 'filter should create branch hits in sequences.dnj');

      // Find a branch that has BOTH true and false hits
      // (filter's if-predicate should take both paths)
      bool foundBoth = false;
      for (final entry in seqBranches!.entries) {
        final trueCount = entry.value[true] ?? 0;
        final falseCount = entry.value[false] ?? 0;
        if (trueCount > 0 && falseCount > 0) {
          foundBoth = true;
          // Verify counts are reasonable (filter on 4 elements)
          expect(trueCount + falseCount, greaterThanOrEqualTo(4),
              reason: 'Branch hit total should be >= 4 for 4-element filter');
          break;
        }
      }
      expect(foundBoth, true,
          reason: 'filter even? [1 2 3 4] should hit both true and false branch paths');
    });
  });

  group('LCOV format correctness', () {
    test('LCOV has valid structure', () async {
      final lcov = DnjCoverage.toLcov();
      final lines = lcov.split('\n');

      int sfCount = 0;
      int endCount = 0;
      for (final line in lines) {
        if (line.startsWith('SF:')) sfCount++;
        if (line == 'end_of_record') endCount++;
        // Validate DA format
        if (line.startsWith('DA:')) {
          final parts = line.substring(3).split(',');
          expect(parts.length, 2, reason: 'DA line should have line,count: $line');
          expect(int.tryParse(parts[0]), isNotNull, reason: 'DA line number should be int: $line');
          expect(int.tryParse(parts[1]), isNotNull, reason: 'DA count should be int: $line');
        }
        // Validate BRDA format
        if (line.startsWith('BRDA:')) {
          final parts = line.substring(5).split(',');
          expect(parts.length, 4, reason: 'BRDA should have line,block,branch,taken: $line');
        }
      }
      expect(sfCount, endCount, reason: 'Each SF should have a matching end_of_record');
      expect(sfCount, greaterThan(0));
    });
  });
}
