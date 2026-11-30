import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portal_orbita/core/models/notice.dart';
import 'package:portal_orbita/core/widgets/notice_tile.dart';
import 'package:portal_orbita/features/auth/data/academic_session.dart';
import 'package:portal_orbita/features/notices/data/notices_controller.dart';
import 'package:portal_orbita/features/notices/presentation/notices_screen.dart';

import 'fake_auth_repository.dart';
import 'helpers.dart';
import 'notices_fixtures.dart';

Map<String, dynamic> _doc({Map<String, dynamic>? event, String? status}) => {
  'title': 'Semana de Tecnologia',
  'body': 'Palestras e feira.',
  'category': 'events',
  'publishedAt': Timestamp.fromDate(DateTime.utc(2026, 11, 28, 20, 40)),
  'status': status ?? 'active',
  'author': 'Coordenação',
  'event': ?event,
};

Map<String, dynamic> _event() => {
  'startsAt': Timestamp.fromDate(DateTime.utc(2026, 11, 24, 22)),
  'place': 'Auditório · Bloco C',
  'askConfirmation': true,
};

Future<(NoticesController, FakeNoticesRepository, FakeAuthRepository)> _session(
  WidgetTester tester,
) async {
  final auth = FakeAuthRepository()
    ..account = (
      uid: 'student-a',
      email: 'inst-demo.202600001@auth.orbita.example',
    );
  final session = AcademicSession(auth);
  final repository = FakeNoticesRepository();
  final controller = NoticesController(
    repository: repository,
    session: session,
  );
  addTearDown(() async {
    controller.dispose();
    session.dispose();
    await auth.dispose();
  });
  await tester.pumpAndSettle();
  return (controller, repository, auth);
}

void main() {
  group('Notice.fromMap', () {
    test('lê aviso, evento estruturado e fuso de Brasília', () {
      final notice = Notice.fromMap('semana', _doc(event: _event()));
      expect(notice.isEvent, isTrue);
      expect(notice.event!.details, '24/11/2026 · 19:00 · Auditório · Bloco C');
      expect(notice.dateText, '28/11/2026 · 17:40');
      expect(notice.cancelled, isFalse);
      expect(Notice.fromMap('x', _doc(status: 'cancelled')).cancelled, isTrue);
    });

    test('rejeita campos fora do contrato', () {
      for (final data in [
        {..._doc(), 'category': 'outra'},
        {..._doc(), 'status': 'rascunho'},
        {..._doc(), 'title': ' '},
        {..._doc(), 'title': 'a' * 121},
        {..._doc(), 'body': 'a' * 2001},
        {..._doc(), 'publishedAt': '2026-11-28'},
        {..._doc(), 'extra': 1},
        _doc(event: {..._event(), 'startsAt': null}),
        _doc(event: {..._event(), 'place': ''}),
        _doc(event: {..._event(), 'askConfirmation': 'sim'}),
        _doc(event: {..._event(), 'extra': 1}),
      ]) {
        expect(() => Notice.fromMap('x', data), throwsFormatException);
      }
      expect(() => Notice.fromMap('a/b', _doc()), throwsFormatException);
    });
  });

  group('NoticesController', () {
    testWidgets('carrega uma vez por sessão e descarta ao sair', (
      tester,
    ) async {
      final (controller, repository, auth) = await _session(tester);
      expect(controller.notices, demoNotices);
      expect(repository.calls, hasLength(1));
      await auth.signOut();
      await tester.pumpAndSettle();
      expect(controller.notices, isEmpty);
    });

    testWidgets('erro, repetição e resposta antiga descartada', (tester) async {
      final (controller, repository, _) = await _session(tester);
      repository.error = StateError('permission-denied: privado');
      await controller.reload();
      expect(controller.error, contains('Não foi possível carregar'));
      expect(controller.error, isNot(contains('privado')));
      expect(controller.notices, isEmpty);

      repository.error = const FormatException('doc');
      await controller.reload();
      expect(controller.error, contains('indisponíveis'));

      repository.error = null;
      final late = Completer<List<Notice>>();
      repository.pending = late.future;
      final first = controller.reload();
      repository.pending = null;
      repository.notices = [demoNotices[1]];
      await controller.reload();
      late.complete(demoNotices);
      await first;
      expect(controller.notices, [demoNotices[1]]);
    });
  });

  Future<NoticesController> pumpNotices(
    WidgetTester tester, {
    FakeNoticesRepository? repository,
  }) async {
    final auth = FakeAuthRepository()
      ..account = (
        uid: 'student-a',
        email: 'inst-demo.202600001@auth.orbita.example',
      );
    final session = AcademicSession(auth);
    final controller = NoticesController(
      repository: repository ?? FakeNoticesRepository(),
      session: session,
    );
    addTearDown(() async {
      controller.dispose();
      session.dispose();
      await auth.dispose();
    });
    await tester.pumpAndSettle();
    await pumpScreen(
      tester,
      NoticesScope(controller: controller, child: const NoticesScreen()),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('mural destaca o evento e lista os demais avisos', (
    tester,
  ) async {
    await pumpNotices(tester);
    expect(find.text('Semana de Tecnologia Órbita'), findsOneWidget);
    expect(
      find.text('24/11/2026 · 19:00 · Auditório · Bloco C'),
      findsOneWidget,
    );
    expect(find.text('Coordenação · 28/11/2026 · 17:40'), findsOneWidget);
    expect(
      tester
          .widgetList<NoticeTile>(find.byType(NoticeTile))
          .map((tile) => tile.notice.id),
      ['enrollment', 'november-invoice'],
    );
  });

  testWidgets('confirmar presença alterna o estado do evento', (tester) async {
    await pumpNotices(tester);
    await tapVisible(tester, find.text('Confirmar presença'));
    expect(find.text('Presença confirmada'), findsOneWidget);
    await tapVisible(tester, find.text('Presença confirmada'));
    expect(find.text('Confirmar presença'), findsOneWidget);
  });

  testWidgets('evento cancelado é rotulado e não pede confirmação', (
    tester,
  ) async {
    final repository = FakeNoticesRepository()
      ..notices = [
        Notice(
          id: 'cancelado',
          title: 'Feira',
          category: NoticeCategory.events,
          body: 'Texto',
          publishedAt: DateTime.utc(2026, 11, 28),
          cancelled: true,
          event: NoticeEvent(
            startsAt: DateTime.utc(2026, 12, 1, 22),
            place: 'Pátio',
            askConfirmation: true,
          ),
        ),
      ];
    await pumpNotices(tester, repository: repository);
    expect(find.text('Cancelado'), findsOneWidget);
    expect(find.text('Confirmar presença'), findsNothing);
    expect(find.textContaining('Evento cancelado'), findsOneWidget);
  });

  testWidgets('vazio, erro e nova tentativa', (tester) async {
    final repository = FakeNoticesRepository()..notices = [];
    final controller = await pumpNotices(tester, repository: repository);
    expect(
      find.text('Nenhum aviso publicado para o seu curso.'),
      findsOneWidget,
    );
    repository.error = StateError('offline');
    await tapVisible(tester, find.text('Atualizar avisos'));
    expect(find.textContaining('Não foi possível carregar'), findsOneWidget);
    expect(find.text('Nenhum aviso publicado para o seu curso.'), findsNothing);
    repository
      ..error = null
      ..notices = demoNotices;
    await tapVisible(tester, find.text('Tentar novamente'));
    expect(controller.notices, demoNotices);
    expect(find.text('Boleto de novembro disponível'), findsOneWidget);
  });

  for (final size in testViewports) {
    testWidgets('último aviso alcançável sem overflow em $size', (
      tester,
    ) async {
      useViewport(tester, size, textScale: 2);
      await pumpNotices(tester);
      await tester.ensureVisible(find.text('10/11/2026 · 12:00'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
