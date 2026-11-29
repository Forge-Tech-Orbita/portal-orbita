import 'package:portal_orbita/core/models/notice.dart';
import 'package:portal_orbita/core/models/student_profile.dart';
import 'package:portal_orbita/features/notices/data/notices_repository.dart';

// Fixtures exclusivas de testes; o app lê o mural do Firestore.
final demoNotices = [
  Notice(
    id: 'technology-week',
    title: 'Semana de Tecnologia Órbita',
    category: NoticeCategory.events,
    body: 'Palestras, workshops e feira de projetos dos alunos.',
    event: NoticeEvent(
      startsAt: DateTime.utc(2026, 11, 24, 22),
      place: 'Auditório · Bloco C',
      askConfirmation: true,
    ),
    author: 'Coordenação',
    publishedAt: DateTime.utc(2026, 11, 28, 20, 40),
  ),
  Notice(
    id: 'enrollment',
    title: 'Matrícula do próximo período',
    category: NoticeCategory.academic,
    body: 'As inscrições para o período 2027.1 abrem em 01/12, às 8h.',
    publishedAt: DateTime.utc(2026, 11, 29, 11, 12),
  ),
  Notice(
    id: 'november-invoice',
    title: 'Boleto de novembro disponível',
    category: NoticeCategory.financial,
    body: 'A fatura já pode ser emitida na área Financeiro do portal.',
    publishedAt: DateTime.utc(2026, 11, 10, 15),
  ),
];

class FakeNoticesRepository implements NoticesRepository {
  List<Notice> notices = demoNotices;
  Future<List<Notice>>? pending;
  Object? error;
  final calls = <StudentProfile>[];

  @override
  Future<List<Notice>> loadNotices(StudentProfile profile) async {
    calls.add(profile);
    if (error != null) throw error!;
    return pending ?? notices;
  }
}
