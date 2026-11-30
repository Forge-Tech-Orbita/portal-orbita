import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/constants/institution_catalog.dart';
import '../../../core/models/student_profile.dart';
import 'grade.dart';

const gradesReportLabel = 'Espelho demonstrativo — sem validade acadêmica';
const gradesReportMissing = 'não informada';
const gradesReportHeader = [
  'Disciplina',
  'AV1',
  'AV2',
  'Média',
  'Freq.',
  'Situação',
];

/// Linhas do espelho. Etapa incompleta vira "não informada", nunca zero.
List<List<String>> gradesReportRows(Iterable<Grade> grades) {
  String score(double? value) =>
      value == null ? gradesReportMissing : formatGrade(value);
  return [
    for (final grade in grades)
      [
        '${grade.subject} (${grade.code})',
        score(grade.firstStage.total),
        score(grade.secondStage.total),
        score(grade.average),
        '${grade.frequency}%',
        grade.status.label,
      ],
  ];
}

/// Dados do cabeçalho: sem UID, e-mail técnico, matrícula ou CPF.
List<String> gradesReportIdentity(StudentProfile profile, DateTime issuedAt) {
  final institution = institutions[profile.institutionId];
  final course = institution?.courses[profile.courseId];
  String two(int value) => value.toString().padLeft(2, '0');
  return [
    'Aluno: ${profile.name}',
    if (institution != null) 'Instituição: ${institution.name}',
    if (course != null) 'Curso: $course',
    'Semestre: ${profile.semester}',
    'Emitido em: ${two(issuedAt.day)}/${two(issuedAt.month)}/${issuedAt.year} '
        '${two(issuedAt.hour)}:${two(issuedAt.minute)}',
  ];
}

Future<Uint8List> buildGradesReportPdf(
  StudentProfile profile,
  Iterable<Grade> grades,
  DateTime issuedAt,
) {
  final document = pw.Document(title: 'Espelho de boletim');
  // shortcut: fonte padrão do PDF não tem travessão nem Unicode amplo; rever
  // se surgirem nomes fora do Latin-1.
  String text(String value) => value.replaceAll('—', '-');
  final rows = [
    for (final row in gradesReportRows(grades)) [for (final c in row) text(c)],
  ];
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (_) => [
        pw.Text(
          'Portal Órbita - Espelho de boletim',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          text(gradesReportLabel),
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 12),
        for (final line in gradesReportIdentity(profile, issuedAt))
          pw.Text(text(line)),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: gradesReportHeader,
          data: rows,
          cellStyle: const pw.TextStyle(fontSize: 9),
          headerStyle: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
          ),
          columnWidths: {0: const pw.FlexColumnWidth(3)},
        ),
        pw.SizedBox(height: 12),
        pw.Text(
          'Documento gerado a partir dos dados fictícios de apresentação. '
          'Não é histórico, boletim oficial nem comprovante.',
          style: const pw.TextStyle(fontSize: 9),
        ),
      ],
    ),
  );
  return document.save();
}
