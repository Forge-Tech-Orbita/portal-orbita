class CourseClass {
  const CourseClass({
    required this.subject,
    required this.code,
    required this.professor,
    required this.average,
    required this.attendance,
    required this.period,
  });

  final String subject;
  final String code;
  final String professor;
  final double average;
  final int attendance;
  final int period;

  /// Turma em risco: média abaixo de 7 ou frequência abaixo de 85%.
  bool get atRisk => average < 7 || attendance < 85;
}

enum PostKind {
  event('Evento'),
  announcement('Comunicado');

  const PostKind(this.label);

  final String label;
}

/// Início na hora local do aparelho, exibido como foi digitado.
typedef CourseEvent = ({DateTime startsAt, String place, bool askConfirmation});

class CoursePost {
  const CoursePost({
    required this.id,
    required this.title,
    required this.description,
    required this.kind,
    required this.audience,
    required this.date,
    this.event,
  });

  final String id;
  final String title;
  final String description;
  final PostKind kind;
  final String audience;

  /// Dia da publicação, não do evento.
  final String date;

  /// Preenchido só quando [kind] é [PostKind.event].
  final CourseEvent? event;
}

String formatAverage(double value) =>
    value.toStringAsFixed(1).replaceAll('.', ',');
