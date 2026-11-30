import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portal_orbita/core/constants/app_routes.dart';
import 'package:portal_orbita/core/theme/orbita_theme.dart';
import 'package:portal_orbita/features/admin/presentation/admin_shell.dart';
import 'package:portal_orbita/features/auth/data/academic_session.dart';
import 'package:portal_orbita/features/auth/data/staff_profile.dart';
import 'package:portal_orbita/features/auth/presentation/login_screen.dart';
import 'package:portal_orbita/features/coordination/presentation/coordination_shell.dart';
import 'package:portal_orbita/features/courses/presentation/courses_screen.dart';
import 'package:portal_orbita/features/grades/presentation/grades_screen.dart';
import 'package:portal_orbita/features/home/presentation/home_screen.dart';
import 'package:portal_orbita/features/more/presentation/more_screen.dart';
import 'package:portal_orbita/features/navigation/presentation/main_navigation_screen.dart';
import 'package:portal_orbita/features/professor/presentation/professor_shell.dart';
import 'package:portal_orbita/features/schedule/presentation/schedule_screen.dart';

import 'helpers.dart';

void main() {
  testWidgets('inicia no Login sem barra inferior e com tema claro', (
    tester,
  ) async {
    await pumpTestApp(tester);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(
      tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .debugShowCheckedModeBanner,
      isFalse,
    );
    final theme = Theme.of(tester.element(find.byType(LoginScreen)));
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, OrbitaTheme.background);
    expect(theme.colorScheme.onSurface, OrbitaTheme.text);
  });

  testWidgets('abas do aluno alternam sem empilhar nem recriar', (
    tester,
  ) async {
    await loginAs(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final home = tester.element(find.byType(HomeScreen));

    var index = 0;
    for (final (label, screenType) in [
      ('Início', HomeScreen),
      ('Horário', ScheduleScreen),
      ('Notas', GradesScreen),
      ('Cursos', CoursesScreen),
      ('Mais', MoreScreen),
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(screenType), findsOneWidget);
      expect(find.text('Ambiente de apresentação'), findsNothing);
      expect(
        tester
            .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
            .currentIndex,
        index++,
      );
      expect(navigator.canPop(), isFalse);
      expect(
        tester.element(find.byType(HomeScreen, skipOffstage: false)),
        same(home),
      );
    }
  });

  testWidgets('matrícula de aluno abre a própria casca', (tester) async {
    await loginAs(tester, '2023104567');
    expect(currentRouteName(tester, MainNavigationScreen), AppRoutes.main);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );
  });

  for (final (role, shell, route, wrongRoute) in [
    (
      StaffRole.professor,
      ProfessorShell,
      AppRoutes.professor,
      AppRoutes.coordinationNewMaterial,
    ),
    (
      StaffRole.coordination,
      CoordinationShell,
      AppRoutes.coordination,
      AppRoutes.professorNewMaterial,
    ),
  ]) {
    testWidgets('sessão restaurada de ${role.name} só abre o próprio portal', (
      tester,
    ) async {
      await pumpTestApp(tester, repository: staffRepository(role));
      expect(currentRouteName(tester, shell), route);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      expect(navigator.canPop(), isFalse);
      navigator.pushNamed(wrongRoute);
      await tester.pumpAndSettle();
      expect(find.text('Área indisponível para esta sessão.'), findsOneWidget);
      expect(find.text('Publicar material'), findsNothing);
    });
  }

  for (final route in [
    AppRoutes.professor,
    AppRoutes.professorNewMaterial,
    AppRoutes.coordination,
    AppRoutes.coordinationNewMaterial,
    AppRoutes.adminMfa,
    AppRoutes.admin,
  ]) {
    testWidgets('abrir diretamente $route sem sessão é negado', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = route;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      await pumpTestApp(tester);
      expect(find.text('Área indisponível para esta sessão.'), findsOneWidget);
      await tester.tap(find.text('Voltar ao início'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  }

  testWidgets('só o admin autenticado abre o painel; rota MFA fica fechada', (
    tester,
  ) async {
    await loginAs(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed(AppRoutes.admin);
    await tester.pumpAndSettle();
    expect(find.text('Área indisponível para esta sessão.'), findsOneWidget);
    expect(find.byType(AdminShell), findsNothing);

    await tester.pumpWidget(const SizedBox());
    tester.platformDispatcher.defaultRouteNameTestValue = AppRoutes.admin;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await pumpTestApp(tester, repository: staffRepository(StaffRole.admin));
    expect(find.byType(AdminShell), findsOneWidget);
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .pushNamed(AppRoutes.adminMfa);
    await tester.pumpAndSettle();
    expect(find.text('Área indisponível para esta sessão.'), findsOneWidget);
    expect(find.byType(AdminShell), findsNothing);
  });

  testWidgets(
    'login exige o papel pedido e logout limpa a sessão do professor',
    (tester) async {
      final auth = staffRepository(StaffRole.professor)..account = null;
      await pumpTestApp(tester, repository: auth);
      final session = AcademicSessionScope.maybeOf(
        tester.element(find.byType(LoginScreen)),
      )!;
      for (final role in [null, StaffRole.coordination]) {
        await session.signIn(
          'inst-demo',
          '600000001',
          'test-only',
          staffRole: role,
        );
        await tester.pumpAndSettle();
        expect(session.staff, isNull);
        expect(session.error, isNotNull);
        expect(find.byType(ProfessorShell), findsNothing);
        await session.signOut();
        await tester.pumpAndSettle();
      }

      await session.signIn(
        'inst-demo',
        '600000001',
        'test-only',
        staffRole: StaffRole.professor,
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProfessorShell), findsOneWidget);
      await session.signOut();
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(auth.account, isNull);
      expect(session.authorizedUid, isNull);
    },
  );

  testWidgets(
    'retomar o app bloqueia a área até confirmar o vínculo novamente',
    (tester) async {
      final auth = staffRepository(StaffRole.professor);
      await pumpTestApp(tester, repository: auth);
      expect(find.byType(ProfessorShell), findsOneWidget);

      final pending = Completer<StaffProfile>();
      auth.pendingStaffProfile = pending.future;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.byType(ProfessorShell, skipOffstage: false), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      pending.completeError(const FormatException('Vínculo desativado'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfessorShell), findsNothing);
      expect(
        find.textContaining('Não foi possível carregar o perfil'),
        findsOne,
      );
    },
  );

  testWidgets('rota desconhecida exibe fallback sem abrir sessão', (
    tester,
  ) async {
    await pumpTestApp(tester);
    final context = tester.element(find.byType(LoginScreen));
    Navigator.of(context).pushNamed('/inexistente');
    await tester.pumpAndSettle();

    expect(find.text('Rota não encontrada'), findsOneWidget);
    expect(
      find.byType(MainNavigationScreen, skipOffstage: false),
      findsNothing,
    );
    expect(
      ModalRoute.of(tester.element(find.text('Rota não encontrada')))!
          .settings
          .name,
      '/inexistente',
    );
  });

  testWidgets('chamado enviado sem chamado nos argumentos cai no fallback', (
    tester,
  ) async {
    await loginAs(tester);
    Navigator.of(tester.element(find.byType(MainNavigationScreen)))
        .pushNamed(AppRoutes.ticketSent);
    await tester.pumpAndSettle();
    expect(find.text('Rota não encontrada'), findsOneWidget);
  });
}
