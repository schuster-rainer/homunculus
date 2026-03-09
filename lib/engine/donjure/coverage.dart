/// .dnj branch coverage collector with LCOV output.
///
/// When [enabled], the evaluator records line hits and branch outcomes
/// for every Cell that carries a [SourceLoc]. After a test run, call
/// [toLcov] to export standard LCOV format.
class DnjCoverage {
  /// Master switch — set to true before running tests.
  static bool enabled = false;

  /// file → line → hit count
  static final Map<String, Map<int, int>> lineHits = {};

  /// file → branchKey → {true: count, false: count}
  /// branchKey = "$line:$index"
  static final Map<String, Map<String, Map<bool, int>>> branchHits = {};

  /// Record a line hit.
  static void hitLine(String file, int line) {
    if (!enabled) return;
    final fileMap = lineHits.putIfAbsent(file, () => {});
    fileMap[line] = (fileMap[line] ?? 0) + 1;
  }

  /// Record a branch outcome (true = taken, false = not taken).
  static void hitBranch(String file, int line, int index, bool taken) {
    if (!enabled) return;
    final fileMap = branchHits.putIfAbsent(file, () => {});
    final key = '$line:$index';
    final entry = fileMap.putIfAbsent(key, () => {true: 0, false: 0});
    entry[taken] = entry[taken]! + 1;
  }

  /// Clear all recorded data.
  static void reset() {
    lineHits.clear();
    branchHits.clear();
  }

  /// Export as LCOV format string.
  static String toLcov() {
    final buf = StringBuffer();
    // Collect all files from both line and branch data.
    final files = <String>{...lineHits.keys, ...branchHits.keys};
    final sortedFiles = files.toList()..sort();

    for (final file in sortedFiles) {
      buf.writeln('SF:$file');

      // Line data
      final lines = lineHits[file];
      if (lines != null) {
        final sortedLines = lines.keys.toList()..sort();
        for (final line in sortedLines) {
          buf.writeln('DA:$line,${lines[line]}');
        }
        buf.writeln('LF:${sortedLines.length}');
        final linesHit = sortedLines.where((l) => lines[l]! > 0).length;
        buf.writeln('LH:$linesHit');
      }

      // Branch data
      final branches = branchHits[file];
      if (branches != null) {
        final sortedKeys = branches.keys.toList()..sort();
        int blockIdx = 0;
        for (final key in sortedKeys) {
          final entry = branches[key]!;
          final trueCount = entry[true] ?? 0;
          final falseCount = entry[false] ?? 0;
          // BRDA:line,block,branch,taken
          // branch 0 = true path, branch 1 = false path
          buf.writeln('BRDA:${key.split(':')[0]},$blockIdx,0,$trueCount');
          buf.writeln('BRDA:${key.split(':')[0]},$blockIdx,1,$falseCount');
          blockIdx++;
        }
        buf.writeln('BRF:${sortedKeys.length * 2}');
        int pathsHit = 0;
        for (final key in sortedKeys) {
          final e = branches[key]!;
          if ((e[true] ?? 0) > 0) pathsHit++;
          if ((e[false] ?? 0) > 0) pathsHit++;
        }
        buf.writeln('BRH:$pathsHit');
      }

      buf.writeln('end_of_record');
    }
    return buf.toString();
  }
}
