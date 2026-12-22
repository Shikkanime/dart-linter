import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:dart_linter/dart_linter.dart';
import 'package:test/test.dart';

void main() {
  test('flags undocumented public members and skips overrides and main', () {
    final parsed = parseString(
      content: '''
void main() {}

/// Documented helper.
void good() {}

void bad() {}

class A {
  /// Creates A.
  A();

  @override
  String toString() => 'A';

  void missing() {}
  void _priv() {}
}
''',
      throwIfDiagnostics: false,
    );
    final violations = checkDartdoc(
      unit: parsed.unit,
      lineInfo: parsed.lineInfo,
      filePath: 'lib/a.dart',
      config: const DartdocConfig(),
    );
    expect(violations, hasLength(2));
    expect(violations[0].message, contains('bad'));
    expect(violations[1].message, contains('missing'));
  });

  test('skips test files by default', () {
    final parsed = parseString(
      content: 'void helper() {}',
      throwIfDiagnostics: false,
    );
    final violations = checkDartdoc(
      unit: parsed.unit,
      lineInfo: parsed.lineInfo,
      filePath: 'test/a_test.dart',
      config: const DartdocConfig(excludeTestFiles: true),
    );
    expect(violations, isEmpty);
  });
}
