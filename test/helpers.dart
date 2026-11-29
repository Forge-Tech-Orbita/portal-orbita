import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portal_orbita/app.dart';
import 'package:portal_orbita/core/constants/app_routes.dart';
import 'package:portal_orbita/core/constants/institution_catalog.dart';
import 'package:portal_orbita/core/theme/orbita_theme.dart';
import 'package:portal_orbita/core/models/student_profile.dart';
import 'package:portal_orbita/features/admin/presentation/admin_login_screen.dart';
import 'package:portal_orbita/features/admin/presentation/admin_mfa_screen.dart';
import 'package:portal_orbita/features/admin/presentation/admin_shell.dart';
import 'package:portal_orbita/features/auth/data/staff_profile.dart';

import 'fake_auth_repository.dart';
import 'fake_grades_repository.dart';

Future<FakeAuthRepository> pumpTestApp(
  WidgetTester tester, {
  FakeAuthRepository? repository,
  FakeGradesRepository? gradesRepository,
}) async {
  final auth = repository ?? FakeAuthRepository();
  addTearDown(auth.dispose);
  await tester.pumpWidget(
    MainApp(
      authRepository: auth,
      gradesRepository: gradesRepository ?? FakeGradesRepository(),
    ),
  );
  await tester.pumpAndSettle();
  return auth;
}

const testViewports = [Size(360, 800), Size(390, 844), Size(360, 640)];

/// Ajusta viewport e escala de texto, restaurando tudo no teardown.
void useViewport(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> pumpScreen(WidgetTester tester, Widget screen) {
  return tester.pumpWidget(MaterialApp(theme: OrbitaTheme.data, home: screen));
}

/// Abre o app e entra com a matrícula informada (padrão: aluna).
Future<void> loginAs(WidgetTester tester, [String? registration]) async {
  final auth = await pumpTestApp(tester);
  if (registration != null) {
    auth.profile = StudentProfile(
      uid: auth.profile.uid,
      name: auth.profile.name,
      registration: registration,
      institutionId: 'inst-demo',
      courseId: 'si',
      semester: '2026-2',
      period: 4,
    );
  }
  await tester.enterText(
    find.byType(TextFormField).first,
    auth.profile.registration,
  );
  await tester.enterText(find.byType(TextFormField).last, 'test-only');
  final enter = find.text('ENTRAR NO PORTAL');
  await tester.ensureVisible(enter);
  await tester.pumpAndSettle();
  await tester.tap(enter);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pumpAndSettle();
}

FakeAuthRepository staffRepository(StaffRole role) {
  final registration = switch (role) {
    StaffRole.professor => '600000001',
    StaffRole.coordination => '700000001',
    StaffRole.admin => '800000001',
  };
  final account = (
    uid: 'staff-${role.name}',
    email: technicalEmail('inst-demo', registration),
  );
  return FakeAuthRepository()
    ..staffAccount = account
    ..account = account
    ..staffProfile = StaffProfile(
      name: 'Funcionário de teste',
      role: role,
      institutionId: 'inst-demo',
    );
}

/// Exercita o protótipo isolado, sem reativar suas rotas no MainApp.
Future<void> openAdminRoute(WidgetTester tester, String route) async {
  await tester.pumpWidget(const SizedBox());
  Route<void> buildRoute(RouteSettings settings) => MaterialPageRoute<void>(
    settings: settings,
    builder: (_) => switch (settings.name) {
      AppRoutes.adminLogin => const AdminLoginScreen(),
      AppRoutes.adminMfa => const AdminMfaScreen(),
      AppRoutes.admin => const AdminShell(),
      _ => throw StateError('Rota administrativa inválida: ${settings.name}'),
    },
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: OrbitaTheme.data,
      initialRoute: route,
      onGenerateRoute: buildRoute,
      onGenerateInitialRoutes: (route) => [
        buildRoute(RouteSettings(name: route)),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Abre uma opção da aba Mais do aluno.
Future<void> openFromMore(WidgetTester tester, String label) async {
  await tester.tap(find.text('Mais'));
  await tester.pumpAndSettle();
  await tapVisible(tester, find.text(label));
}

String? currentRouteName(WidgetTester tester, Type screen) =>
    ModalRoute.of(tester.element(find.byType(screen)))?.settings.name;
