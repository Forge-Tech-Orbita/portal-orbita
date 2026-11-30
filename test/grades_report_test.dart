import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portal_orbita/features/grades/data/grade.dart';
import 'package:portal_orbita/features/grades/data/grades_report.dart';
import 'package:portal_orbita/features/grades/presentation/grades_screen.dart';

import 'fake_grades_repository.dart';
import 'helpers.dart';

const _pending = Grade(
  subject: 'Cálculo Numérico',
  code: 'MAT-210',
  firstStage: GradeStage.first(exam: 4, ted: 1.5),
  secondStage: GradeStage.second(),
  frequency: 82,
  status: GradeStatus.inProgress,
);

const _label = 'Exportar espelho (PDF)';

Future<void> _pump(
  WidgetTester tester,
  FakeGradesRepository repository,
  List<Uint8List> exported,
) async {
  await pumpScreen(
    tester,
    Scaffold(
      body: GradesScreen(
        repository: repository,
        profile: gradesProfile,
        exportPdf: (bytes, filename) async => exported.add(bytes),
      ),
    ),
  );
}

bool _enabled(WidgetTester tester) =>
    tester.widget<TextButton>(find.widgetWithText(TextButton, _label)).enabled;

void main() {
  test('linhas: etapa incompleta é "não informada", nunca zero', () {
    final row = gradesReportRows([_pending]).single;
    expect(row, [
      'Cálculo Numérico (MAT-210)',
      '5,5',
      gradesReportMissing,
      gradesReportMissing,
      '82%',
      'Cursando',
    ]);
    expect(row.join(), isNot(contains('0,0')));
  });

  test('cabeçalho não inclui UID, e-mail técnico nem matrícula', () {
    final text = gradesReportIdentity(
      gradesProfile,
      DateTime(2026, 11, 29, 9, 5),
    ).join('\n');
    expect(text, contains('Aluno: Aluno'));
    expect(text, contains('Curso: Sistemas de Informação'));
    expect(text, contains('Semestre: 2026-2'));
    expect(text, contains('29/11/2026 09:05'));
    expect(text, isNot(contains('student-a')));
    expect(text, isNot(contains('202600001')));
    expect(text, isNot(contains('@')));
  });

  test('gera um PDF válido', () async {
    final bytes = await buildGradesReportPdf(gradesProfile, [
      _pending,
    ], DateTime(2026, 11, 29));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  testWidgets('exporta as notas carregadas e confirma', (tester) async {
    final exported = <Uint8List>[];
    await _pump(tester, FakeGradesRepository(), exported);
    await tester.pumpAndSettle();
    expect(_enabled(tester), isTrue);
    await tester.tap(find.text(_label));
    await tester.pumpAndSettle();
    expect(exported, hasLength(1));
    expect(find.text('Espelho demonstrativo gerado.'), findsOneWidget);
  });

  testWidgets('desabilitada em carregamento, erro e lista vazia', (
    tester,
  ) async {
    final exported = <Uint8List>[];
    final pending = Completer<List<Grade>>();
    final repository = FakeGradesRepository()..pending = pending.future;
    await _pump(tester, repository, exported);
    expect(_enabled(tester), isFalse);
    pending.complete([]);
    await tester.pumpAndSettle();
    expect(_enabled(tester), isFalse);

    repository
      ..pending = null
      ..error = StateError('falha');
    await tapVisible(tester, find.text('Atualizar notas'));
    expect(_enabled(tester), isFalse);
    expect(exported, isEmpty);
  });

  testWidgets('falha ao compartilhar avisa sem fechar a tela', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: GradesScreen(
          repository: FakeGradesRepository(),
          profile: gradesProfile,
          exportPdf: (_, _) async => throw StateError('privado'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(_label));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível exportar o espelho.'), findsOneWidget);
    expect(find.textContaining('privado'), findsNothing);
  });
}
