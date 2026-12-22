import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

import '../config.dart';
import '../models.dart';

/// Reports missing Dartdoc on declarations and optionally forbidden property docs.
List<LintViolation> checkDartdoc({
  required CompilationUnit unit,
  required LineInfo lineInfo,
  required String filePath,
  required DartdocConfig config,
}) {
  if (!config.enabled) return const [];
  if (config.excludeTestFiles && isTestPath(filePath)) return const [];

  final visitor = _DartdocVisitor(lineInfo, filePath, config);
  unit.accept(visitor);
  return visitor.violations;
}

class _DartdocVisitor extends RecursiveAstVisitor<void> {
  final LineInfo lineInfo;
  final String filePath;
  final DartdocConfig config;
  final List<LintViolation> violations = [];

  _DartdocVisitor(this.lineInfo, this.filePath, this.config);

  bool _hasNonEmptyDoc(Comment? comment) {
    if (comment == null || comment.tokens.isEmpty) return false;
    final first = comment.tokens.first.lexeme;
    if (!first.startsWith('///') && !first.startsWith('/**')) return false;
    for (final token in comment.tokens) {
      final text = token.lexeme
          .replaceFirst(RegExp(r'^///\s?'), '')
          .replaceAll(RegExp(r'^/\*\*|\*/$'), '')
          .trim();
      if (text.isNotEmpty) return true;
    }
    return false;
  }

  bool _hasOverride(NodeList<Annotation> metadata) =>
      metadata.any((a) => a.name.name == 'override');

  bool _shouldCheckName(String name) =>
      config.includePrivate || !name.startsWith('_');

  void _report(Token token, String message, String correction) {
    final loc = lineInfo.getLocation(token.offset);
    violations.add(
      LintViolation(
        rule: RuleIds.dartdoc,
        filePath: filePath,
        line: loc.lineNumber,
        column: loc.columnNumber,
        offset: token.offset,
        length: token.length,
        message: message,
        correction: correction,
      ),
    );
  }

  void _checkCallable({
    required Token nameToken,
    required Comment? documentationComment,
    required NodeList<Annotation> metadata,
    required String label,
  }) {
    if (_hasOverride(metadata) ||
        !_shouldCheckName(nameToken.lexeme) ||
        _hasNonEmptyDoc(documentationComment)) {
      return;
    }
    _report(
      nameToken,
      'Missing Dartdoc comment on $label "${nameToken.lexeme}".',
      'Add a concise /// documentation comment.',
    );
  }

  bool _isInPrivateType(AstNode node) {
    final grandParent = node.parent?.parent;
    if (grandParent is ClassDeclaration) {
      return grandParent.namePart.typeName.lexeme.startsWith('_');
    }
    if (grandParent is EnumDeclaration) {
      return grandParent.namePart.typeName.lexeme.startsWith('_');
    }
    if (grandParent is ExtensionTypeDeclaration) {
      return grandParent.namePart.typeName.lexeme.startsWith('_');
    }
    return false;
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.parent is! CompilationUnit || node.name.lexeme == 'main') return;
    _checkCallable(
      nameToken: node.name,
      documentationComment: node.documentationComment,
      metadata: node.metadata,
      label: 'function',
    );
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.isGetter || node.isSetter || node.isOperator) return;
    _checkCallable(
      nameToken: node.name,
      documentationComment: node.documentationComment,
      metadata: node.metadata,
      label: 'method',
    );
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final name = node.name?.lexeme;
    if (!config.includePrivate && _isInPrivateType(node)) return;
    if (name != null && !_shouldCheckName(name)) return;
    if (_hasOverride(node.metadata) ||
        _hasNonEmptyDoc(node.documentationComment)) {
      return;
    }
    final token = node.name ?? node.typeName?.beginToken ?? node.beginToken;
    _report(
      token,
      'Missing Dartdoc comment on constructor.',
      'Add a concise /// documentation comment.',
    );
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (!config.forbidOnProperties || node.documentationComment == null) return;
    final token = node.fields.variables.first.name;
    _report(
      token,
      'Dartdoc comments are forbidden on field "${token.lexeme}".',
      'Remove the documentation comment or document the class instead.',
    );
  }

  @override
  void visitTopLevelVariableDeclaration(TopLevelVariableDeclaration node) {
    if (!config.forbidOnProperties || node.documentationComment == null) return;
    final token = node.variables.variables.first.name;
    _report(
      token,
      'Dartdoc comments are forbidden on top-level variable '
          '"${token.lexeme}".',
      'Remove the documentation comment.',
    );
  }
}
