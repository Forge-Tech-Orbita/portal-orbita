import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portal_orbita/app.dart';
import 'package:portal_orbita/core/constants/institution_catalog.dart';
import 'package:portal_orbita/features/auth/data/academic_session.dart';
import 'package:portal_orbita/features/auth/data/biometric_lock.dart';
import 'package:portal_orbita/features/navigation/presentation/main_navigation_screen.dart';
import 'package:portal_orbita/features/profile/presentation/profile_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_auth_repository.dart';
import 'fake_grades_repository.dart';

class FakeDeviceAuthenticator implements DeviceAuthenticator {
  bool supported = true;
  final results = <bool>[];
  int calls = 0;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<bool> authenticate(String reason) async {
    calls++;
    return results.isEmpty ? false : results.removeAt(0);
  }
}

AuthAccountRecord get _account =>
    (uid: 'student-a', email: technicalEmail('inst-demo', '202600001'));

typedef AuthAccountRecord = ({String uid, String email});

Future<SharedPreferences> _prefs([bool enabled = true]) async {
  SharedPreferences.setMockInitialValues({
    if (enabled) 'biometria_student-a': true,
  });
  return SharedPreferences.getInstance();
}

void main() {
  late FakeAuthRepository auth;
  late FakeDeviceAuthenticator device;
  var clock = DateTime(2026, 11, 29, 10);

  setUp(() {
    auth = FakeAuthRepository();
    device = FakeDeviceAuthenticator();
    clock = DateTime(2026, 11, 29, 10);
  });
  tearDown(() => auth.dispose());

  Future<(AcademicSession, BiometricLock)> start(
    WidgetTester tester, {
    bool restored = true,
    bool enabled = true,
  }) async {
    if (restored) auth.account = _account;
    final session = AcademicSession(auth);
    final lock = BiometricLock(
      session: session,
      authenticator: device,
      preferences: await _prefs(enabled),
      now: () => clock,
    );
    addTearDown(() {
      lock.dispose();
      session.dispose();
    });
    await tester.pumpAndSettle();
    return (session, lock);
  }

  testWidgets('sessão restaurada com preferência começa bloqueada', (
    tester,
  ) async {
    final (_, lock) = await start(tester);
    expect(lock.locked, isTrue);
    device.results.add(false);
    expect(await lock.unlock(), isFalse);
    expect(lock.locked, isTrue);
    device.results.add(true);
    expect(await lock.unlock(), isTrue);
    expect(lock.locked, isFalse);
  });

  testWidgets('sem preferência ou com login por senha não bloqueia', (
    tester,
  ) async {
    var (_, lock) = await start(tester, enabled: false);
    expect(lock.locked, isFalse);

    auth.account = null;
    (_, lock) = await start(tester, restored: false);
    auth.account = _account;
    auth.events.add(_account);
    await tester.pumpAndSettle();
    expect(lock.locked, isFalse);
    expect(device.calls, 0);
  });

  testWidgets('volta do segundo plano bloqueia só após o limite', (
    tester,
  ) async {
    final (_, lock) = await start(tester, enabled: true);
    device.results.add(true);
    await lock.unlock();
    expect(lock.locked, isFalse);

    lock.didChangeAppLifecycleState(AppLifecycleState.paused);
    clock = clock.add(const Duration(seconds: 59));
    lock.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(lock.locked, isFalse);

    lock.didChangeAppLifecycleState(AppLifecycleState.paused);
    clock = clock.add(const Duration(minutes: 1));
    lock.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(lock.locked, isTrue);
  });

  testWidgets(
    'ativar exige autenticação; recusa ou falta de suporte não ativa',
    (tester) async {
      final (_, lock) = await start(tester, enabled: false);
      expect(lock.enabled, isFalse);

      device.results.add(false);
      expect(await lock.setEnabled(true), isFalse);
      expect(lock.enabled, isFalse);

      device.supported = false;
      device.results.add(true);
      expect(await lock.setEnabled(true), isFalse);
      expect(lock.enabled, isFalse);

      device.supported = true;
      device.results.add(true);
      expect(await lock.setEnabled(true), isTrue);
      expect(lock.enabled, isTrue);
      expect(await lock.setEnabled(false), isTrue);
      expect(lock.enabled, isFalse);
    },
  );

  testWidgets('logout limpa a preferência e não bloqueia outra conta', (
    tester,
  ) async {
    final (session, lock) = await start(tester);
    device.results.add(true);
    await lock.unlock();
    expect(lock.enabled, isTrue);

    await session.signOut();
    await tester.pumpAndSettle();
    expect(lock.locked, isFalse);
    expect(lock.enabled, isFalse);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.containsKey('biometria_student-a'), isFalse);
  });

  testWidgets('app bloqueado oculta o conteúdo, mantém a pilha e libera', (
    tester,
  ) async {
    auth.account = _account;
    final preferences = await _prefs();
    await tester.pumpWidget(
      MainApp(
        authRepository: auth,
        gradesRepository: FakeGradesRepository(),
        preferences: preferences,
        deviceAuthenticator: device,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sessão bloqueada'), findsOneWidget);
    expect(find.byType(MainNavigationScreen), findsNothing);
    expect(device.calls, 1);

    device.results.add(true);
    await tester.tap(find.text('Desbloquear'));
    await tester.pumpAndSettle();
    expect(find.text('Sessão bloqueada'), findsNothing);
    expect(find.byType(MainNavigationScreen), findsOneWidget);
  });

  testWidgets('encerrar sessão a partir do bloqueio volta ao login', (
    tester,
  ) async {
    auth.account = _account;
    final preferences = await _prefs();
    await tester.pumpWidget(
      MainApp(
        authRepository: auth,
        gradesRepository: FakeGradesRepository(),
        preferences: preferences,
        deviceAuthenticator: device,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Encerrar sessão'));
    await tester.pumpAndSettle();
    expect(find.text('Sessão bloqueada'), findsNothing);
    expect(auth.signOutCalls, 1);
  });

  testWidgets('switch do perfil só liga após autenticação bem-sucedida', (
    tester,
  ) async {
    final (session, lock) = await start(tester, enabled: false);
    await tester.pumpWidget(
      AcademicSessionScope(
        session: session,
        child: BiometricLockScope(
          lock: lock,
          child: const MaterialApp(home: ProfileScreen(isWeb: false)),
        ),
      ),
    );
    final biometrics = find.widgetWithText(SwitchListTile, 'Biometria');
    await tester.scrollUntilVisible(biometrics, 200);
    device.results.add(false);
    await tester.tap(biometrics);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(biometrics).value, isFalse);
    expect(find.textContaining('Não foi possível ativar'), findsOneWidget);

    device.results.add(true);
    await tester.tap(biometrics);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(biometrics).value, isTrue);
  });
}
