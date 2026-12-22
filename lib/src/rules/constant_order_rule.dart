import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

import '../models.dart';

/// Reports constants declared after non-constant members or top-level code.
List<LintViolation> checkConstantOrder({
  required CompilationUnit unit,
  required LineInfo lineInfo,
  required String filePath,
}) {
  final visitor = _ConstantOrderVisitor(lineInfo, filePath);
  unit.accept(visitor);
  return visitor.violations;
}

class _ConstantOrderVisitor extends RecursiveAstVisitor<void> {
  final LineInfo lineInfo;
  final String filePath;
  final List<LintViolation> violations = [];

  _ConstantOrderVisitor(this.lineInfo, this.filePath);

  void _report(Token token, String message) {
    final loc = lineInfo.getLocation(token.offset);
    violations.add(
      LintViolation(
        rule: RuleIds.constantOrder,
        filePath: filePath,
        line: loc.lineNumber,
        column: loc.columnNumber,
        offset: token.offset,
        length: token.length,
        message: message,
        correction: 'Move constant declarations to the top.',
      ),
    );
  }

  void _checkMembers(NodeList<ClassMember> members) {
    var seenNonConstMember = false;
    for (final member in members) {
      final isStaticConst =
          member is FieldDeclaration &&
          member.isStatic &&
          member.fields.isConst;
      if (!isStaticConst) {
        seenNonConstMember = true;
        continue;
      }
      if (!seenNonConstMember) continue;
      final firstVar = member.fields.variables.first.name;
      _report(
        firstVar,
        'Constant "${firstVar.lexeme}" should be placed before '
        'non-const members.',
      );
    }
  }

  @override
  void visitCompilationUnit(CompilationUnit node) {
    var seenNonConst = false;
    for (final decl in node.declarations) {
      final isTopLevelConst =
          decl is TopLevelVariableDeclaration && decl.variables.isConst;
      if (!isTopLevelConst) {
        seenNonConst = true;
        continue;
      }
      if (!seenNonConst) continue;
      final firstVar = decl.variables.variables.first.name;
      _report(
        firstVar,
        'Top-level constant "${firstVar.lexeme}" should be placed '
        'before non-const declarations.',
      );
    }
    super.visitCompilationUnit(node);
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    _checkMembers(node.body.members);
    super.visitClassDeclaration(node);
  }

  @override
  void visitMixinDeclaration(MixinDeclaration node) {
    _checkMembers(node.body.members);
    super.visitMixinDeclaration(node);
  }

  @override
  void visitExtensionDeclaration(ExtensionDeclaration node) {
    _checkMembers(node.body.members);
    super.visitExtensionDeclaration(node);
  }
}
