import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portal_orbita/features/auth/data/staff_profile.dart';
import 'package:portal_orbita/core/models/learning_material.dart';
import 'package:portal_orbita/core/widgets/info_card.dart';
import 'package:portal_orbita/core/widgets/material_tile.dart';
import 'package:portal_orbita/features/auth/presentation/login_screen.dart';
import 'package:portal_orbita/features/coordination/data/coordination.dart';
import 'package:portal_orbita/features/coordination/data/coordination_mock.dart';
import 'package:portal_orbita/features/coordination/presentation/coordination_publish_screen.dart';
import 'package:portal_orbita/features/coordination/presentation/coordination_shell.dart';
import 'package:portal_orbita/features/materials/presentation/new_material_screen.dart';

import 'helpers.dart';

Future<void> openCoordination(WidgetTester tester) =>
    pumpTestApp(tester, repository: staffRepository(StaffRole.coordination));

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(BottomNavigationBar),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openPost(WidgetTester tester, String title) async {
  await tapVisible(tester, find.widgetWithText(InfoCard, title));
  expect(find.byType(BackButton), findsOneWidget);
}

void main() {
  testWidgets('login da coordenação exige o papel e encerra a sessão', (
    tester,
  ) async {
    final auth = staffRepository(StaffRole.coordination)..account = null;
    await pumpTestApp(tester, repository: auth);
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Coordenação'));
    expect(accessChip(tester, 'Coordenação').selected, isTrue);

    Future<void> submit(String registration) async {
      await tester.enterText(find.byType(TextFormField).first, registration);
      await tester.enterText(find.byType(TextFormField).last, 'test-only');
      await tapVisible(tester, find.text('ENTRAR NO PORTAL'));
    }

    await submit(auth.profile.registration);
    expect(find.byType(CoordinationShell), findsNothing);
    expect(
      find.textContaining('Não foi possível carregar o perfil'),
      findsOneWidget,
    );
    await tapVisible(tester, find.text('Encerrar sessão e tentar novamente'));
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Coordenação'));
    await submit('700000001');
    expect(find.byType(CoordinationShell), findsOneWidget);
    await tapVisible(tester, find.byTooltip('Encerrar sessão'));
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(auth.account, isNull);
  });

  test('turma em risco tem média abaixo de 7 ou frequência abaixo de 85%', () {
    expect(courseClasses.where((c) => c.atRisk).map((c) => c.code), [
      'ESW-298-N',
    ]);
    expect(formatAverage(6.6), '6,6');
  });

  test('data e horário do evento são validados', () {
    expect(validateEventDate('24/11/2026'), isNull);
    expect(validateEventDate('31/02/2026'), 'Data inválida.');
    expect(validateEventDate('2026-11-24'), 'Use o formato dd/mm/aaaa.');
    expect(validateEventTime('19:00'), isNull);
    expect(validateEventTime('25:00'), 'Use hh:mm.');
  });

  test('data e horário digitados viram o início do evento sem mudar o dia', () {
    expect(validateEventDate('29/02/2028'), isNull);
    expect(validateEventDate('29/02/2027'), 'Data inválida.');
    for (final (date, time) in [
      ('29/02/2028', '19:00'),
      ('31/12/2026', '23:59'),
      ('01/01/2027', '00:00'),
    ]) {
      final startsAt = parseEventDateTime(' $date ', ' $time ');
      expect(formatEventDateTime(startsAt), '$date · $time');
    }
  });

  testWidgets('painel mostra indicadores agregados e pendências', (
    tester,
  ) async {
    await openCoordination(tester);

    expect(find.byType(CoordinationShell), findsOneWidget);
    expect(find.text('Funcionário de teste'), findsOneWidget);
    expect(find.textContaining('participantes demonstrativos'), findsOneWidget);
    for (final text in ['24', '7,9', '89%', 'Alunos em risco']) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text('Semana de Tecnologia em 5 dias'), findsOneWidget);
    expect(
      find.text('Indicadores agregados · sem dados pessoais nesta tela'),
      findsOneWidget,
    );
  });

  testWidgets('pendência de frequência abre turmas em risco', (tester) async {
    await openCoordination(tester);
    await tapVisible(
      tester,
      find.text('12 alunos com frequência abaixo de 75%'),
    );

    expect(find.text('Turmas do curso'), findsOneWidget);
    expect(find.text('Banco de Dados II'), findsOneWidget);
    expect(find.text('Arquitetura de Software'), findsNothing);

    await tapVisible(tester, find.widgetWithText(ChoiceChip, '6º período'));
    expect(find.text('Banco de Dados II'), findsNothing);
    expect(find.text('Média 8,1'), findsOneWidget);
  });

  testWidgets('materiais filtram por público e aceitam novo material', (
    tester,
  ) async {
    await openCoordination(tester);
    await openTab(tester, 'Materiais');
    expect(find.byType(MaterialTile), findsNWidgets(4));
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Calouros'));
    expect(find.byType(MaterialTile), findsOneWidget);

    await tapVisible(tester, find.text('Novo material'));
    expect(find.byType(NewMaterialScreen), findsOneWidget);
    expect(find.text('Para quem'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Calendário 2027');
    await tapVisible(tester, find.text('Publicar material'));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.text('Material publicado.'), findsOneWidget);
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Curso inteiro'));
    expect(find.text('Calendário 2027'), findsOneWidget);
  });

  testWidgets('publicar evento valida campos e entra nos publicados', (
    tester,
  ) async {
    await openCoordination(tester);
    await tapVisible(tester, find.text('Publicar evento'));
    expect(find.text('Eventos e comunicados'), findsOneWidget);

    await tapVisible(tester, find.text('Publicar na lista local'));
    expect(find.text('Use o formato dd/mm/aaaa.'), findsOneWidget);
    expect(find.text('Informe o local.'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Feira de estágios');
    await tester.enterText(fields.at(1), '02/12/2026');
    await tester.enterText(fields.at(2), '18:30');
    await tester.enterText(fields.at(3), 'Hall do Bloco A');
    await tester.enterText(fields.at(4), 'Empresas parceiras e vagas abertas.');
    await tapVisible(tester, find.text('Publicar na lista local'));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.textContaining('nenhum aluno é notificado'), findsOneWidget);
    expect(find.textContaining('publicado no mural'), findsNothing);

    await openPost(tester, 'Feira de estágios');
    for (final text in [
      'Feira de estágios',
      'Empresas parceiras e vagas abertas.',
      'Curso inteiro · Engenharia de Software',
      '02/12/2026 · 18:30',
      'Hall do Bloco A',
      'Pede confirmação de presença',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('não foi enviado'), findsOneWidget);
  });

  testWidgets('comunicado oculta campos de evento', (tester) async {
    await openCoordination(tester);
    await openTab(tester, 'Publicar');
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Comunicado'));
    expect(find.text('Data'), findsNothing);
    expect(find.text('Pedir confirmação de presença'), findsNothing);
  });

  testWidgets('comunicado não herda os dados de evento preenchidos', (
    tester,
  ) async {
    await openCoordination(tester);
    await openTab(tester, 'Publicar');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Prazo de matrícula');
    await tester.enterText(fields.at(1), '02/12/2026');
    await tester.enterText(fields.at(2), '18:30');
    await tester.enterText(fields.at(3), 'Hall do Bloco A');
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Comunicado'));
    await tester.enterText(fields.at(1), 'Primeira linha.\nSegunda linha.');
    await tapVisible(
      tester,
      find.byType(DropdownButtonFormField<AudienceOption>),
    );
    await tester.tap(find.text('Calouros').last);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Publicar na lista local'));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    await openPost(tester, 'Prazo de matrícula');
    expect(find.text('Primeira linha.\nSegunda linha.'), findsOneWidget);
    expect(find.text('Calouros'), findsOneWidget);
    for (final text in ['02/12/2026', 'Hall do Bloco A', 'confirmação']) {
      expect(find.textContaining(text), findsNothing, reason: text);
    }
  });

  testWidgets('evento sem confirmação e toque duplo publica uma vez', (
    tester,
  ) async {
    final published = <CoursePost>[];
    await pumpScreen(
      tester,
      Scaffold(
        body: CoordinationPublishScreen(
          posts: const [],
          onPublished: published.add,
        ),
      ),
    );
    final fields = find.byType(TextFormField);
    for (final (index, text) in [
      'Maratona noturna',
      '31/12/2026',
      '23:59',
      'Laboratório 2',
      'Competição de programação.',
    ].indexed) {
      await tester.enterText(fields.at(index), text);
    }
    await tapVisible(tester, find.byType(SwitchListTile));
    final button = find.text('Publicar na lista local');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    final post = published.single;
    expect(post.description, 'Competição de programação.');
    expect(post.event, (
      startsAt: DateTime(2026, 12, 31, 23, 59),
      place: 'Laboratório 2',
      askConfirmation: false,
    ));
  });

  testWidgets('fixtures abrem detalhes coerentes com o tipo', (tester) async {
    await openCoordination(tester);
    await openTab(tester, 'Publicar');
    for (final post in coursePosts) {
      await openPost(tester, post.title);
      expect(find.text(post.description), findsOneWidget);
      expect(
        find.text('Local'),
        post.event == null ? findsNothing : findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    expect(coursePosts.map((post) => post.id).toSet(), hasLength(2));
  });

  testWidgets('botão de sair encerra a sessão da coordenação', (tester) async {
    await openCoordination(tester);
    await tester.tap(find.byTooltip('Encerrar sessão'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  test('público da coordenação inclui o curso inteiro', () {
    expect(coordinationAudiences.first.audiences, ['Curso inteiro']);
    expect(PostKind.event.label, 'Evento');
  });

  for (final size in testViewports) {
    testWidgets('abas da coordenação sem overflow com texto 2× em $size', (
      tester,
    ) async {
      useViewport(tester, size, textScale: 2);
      await openCoordination(tester);
      for (final (tab, lastText) in [
        ('Painel', 'Indicadores agregados · sem dados pessoais nesta tela'),
        ('Turmas', 'Engenharia de Requisitos'),
        ('Materiais', 'Trilha de estudos para iniciantes'),
        ('Publicar', 'Matrícula 2027.1'),
      ]) {
        await openTab(tester, tab);
        await tester.ensureVisible(find.text(lastText).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
      }
    });
  }

  for (final size in testViewports) {
    testWidgets('detalhes do evento sem overflow com texto 2× em $size', (
      tester,
    ) async {
      useViewport(tester, size, textScale: 2);
      await openCoordination(tester);
      await openTab(tester, 'Publicar');
      await openPost(tester, 'Semana de Tecnologia Órbita');
      await tester.ensureVisible(find.textContaining('não foi enviado'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
