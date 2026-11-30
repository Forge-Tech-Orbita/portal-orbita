import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants/app_routes.dart';
import 'core/models/app_notification.dart';
import 'core/models/demo_avatars.dart';
import 'core/theme/orbita_theme_controller.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/data/academic_session.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/data/staff_profile.dart';
import 'features/admin/presentation/admin_shell.dart';
import 'features/auth/presentation/biometric_gate.dart';
import 'features/auth/data/biometric_lock.dart';
import 'features/grades/data/grades_repository.dart';
import 'features/profile/presentation/course_selection_screen.dart';
import 'features/coordination/data/coordination_mock.dart';
import 'features/coordination/presentation/coordination_shell.dart';
import 'features/financial/presentation/financial_screen.dart';
import 'features/financial/presentation/payment_screen.dart';
import 'features/library/presentation/catalog_screen.dart';
import 'features/library/presentation/library_screen.dart';
import 'features/materials/presentation/materials_screen.dart';
import 'features/materials/presentation/new_material_screen.dart';
import 'features/navigation/presentation/main_navigation_screen.dart';
import 'features/notices/data/notices_controller.dart';
import 'features/notices/data/notices_repository.dart';
import 'features/notices/presentation/notices_screen.dart';
import 'features/notifications/presentation/notifications_screen.dart';
import 'features/professor/data/professor_mock.dart';
import 'features/professor/presentation/professor_shell.dart';
import 'features/profile/presentation/profile_screen.dart';
import 'features/support/data/support_ticket.dart';
import 'features/support/presentation/new_ticket_screen.dart';
import 'features/support/presentation/support_screen.dart';
import 'features/support/presentation/ticket_sent_screen.dart';

class MainApp extends StatefulWidget {
  const MainApp({
    super.key,
    this.authRepository,
    this.gradesRepository,
    this.noticesRepository,
    this.preferences,
    this.deviceAuthenticator,
  });

  /// Autenticação local do aparelho; sem ela, usa `local_auth`.
  final DeviceAuthenticator? deviceAuthenticator;

  /// Armazenamento local do tema; sem ele, a escolha não é persistida.
  final SharedPreferences? preferences;
  final AuthRepository? authRepository;
  final GradesRepository? gradesRepository;
  final NoticesRepository? noticesRepository;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  late final _gradesRepository =
      widget.gradesRepository ?? FirebaseGradesRepository();
  var _themeController = OrbitaThemeController();
  late final _session = AcademicSession(
    widget.authRepository ?? FirebaseAuthRepository(),
  );
  late final _notices = NoticesController(
    repository: widget.noticesRepository ?? FirebaseNoticesRepository(),
    session: _session,
  );
  late final _lock = BiometricLock(
    session: _session,
    authenticator:
        widget.deviceAuthenticator ?? const LocalDeviceAuthenticator(),
    preferences: widget.preferences,
  );
  late final AppLifecycleListener _lifecycle;
  late final _demoAvatars =
      const bool.fromEnvironment('DEMO_AVATARS') && widget.preferences != null
      ? DemoAvatars(widget.preferences!)
      : null;
  String? _themeUid;

  @override
  void initState() {
    super.initState();
    _notices;
    _lock;
    _session.addListener(_resetUserTheme);
    _lifecycle = AppLifecycleListener(onResume: _session.revalidateStaff);
  }

  void _resetUserTheme() {
    final uid = _session.authorizedUid;
    if (uid == _themeUid) return;
    _themeUid = uid;
    final previous = _themeController;
    setState(
      () => _themeController = OrbitaThemeController(
        preferences: widget.preferences,
        userId: uid,
      ),
    );
    previous.dispose();
  }

  @override
  void dispose() {
    _session.removeListener(_resetUserTheme);
    _lifecycle.dispose();
    _themeController.dispose();
    _demoAvatars?.dispose();
    _notices.dispose();
    _lock.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // O app inteiro é reconstruído com o novo tema quando a escolha muda.
    return AcademicSessionScope(
      session: _session,
      child: NoticesScope(
        controller: _notices,
        child: BiometricLockScope(
          lock: _lock,
          child: OrbitaThemeScope(
            controller: _themeController,
            child: ListenableBuilder(
              listenable: Listenable.merge([_themeController, _session, _lock]),
              builder: (context, _) => MaterialApp(
                key: ValueKey(_session.navigationEpoch),
                title: 'Portal Órbita',
                debugShowCheckedModeBanner: false,
                theme: _themeController.themeData,
                builder: (context, child) =>
                    BiometricGate(lock: _lock, child: child!),
                initialRoute: _initialRoute,
                onGenerateRoute: _onGenerateRoute,
                onGenerateInitialRoutes: (route) => [
                  _onGenerateRoute(RouteSettings(name: route)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _initialRoute {
    if (_session.loading) return AppRoutes.login;
    return switch (_session.staff?.role) {
      StaffRole.professor => AppRoutes.professor,
      StaffRole.coordination => AppRoutes.coordination,
      StaffRole.admin => AppRoutes.admin,
      null =>
        _session.profile?.courseId != null ? AppRoutes.main : AppRoutes.login,
    };
  }

  Route<void> _onGenerateRoute(RouteSettings settings) {
    final arguments = settings.arguments;
    final requiredRole = switch (settings.name) {
      AppRoutes.professor ||
      AppRoutes.professorNewMaterial => StaffRole.professor,
      AppRoutes.coordination ||
      AppRoutes.coordinationNewMaterial => StaffRole.coordination,
      AppRoutes.admin => StaffRole.admin,
      _ => null,
    };
    if (settings.name == AppRoutes.adminMfa ||
        (requiredRole != null &&
            (_session.loading || _session.staff?.role != requiredRole))) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (context) => _session.loading
            ? _entry()
            : _accessUnavailable(
                'Área indisponível para esta sessão.',
                TextButton(
                  onPressed: () =>
                      Navigator.of(context)
                          .pushNamedAndRemoveUntil(_initialRoute, (_) => false),
                  child: const Text('Voltar ao início'),
                ),
              ),
      );
    }
    final sessionReady =
        _session.profile?.courseId != null && !_session.loading;
    final protectedRoute = {
      AppRoutes.main,
      AppRoutes.financial,
      AppRoutes.payment,
      AppRoutes.library,
      AppRoutes.catalog,
      AppRoutes.materials,
      AppRoutes.notices,
      AppRoutes.notifications,
      AppRoutes.support,
      AppRoutes.newTicket,
      AppRoutes.ticketSent,
      AppRoutes.profile,
      AppRoutes.editProfile,
    }.contains(settings.name);
    if (protectedRoute && !sessionReady) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => _entry(),
      );
    }
    final screen = switch (settings.name) {
      AppRoutes.login => _entry(),
      AppRoutes.adminLogin => _entry(initialStaffRole: StaffRole.admin),
      AppRoutes.admin => AdminShell(name: _session.staff!.name),
      AppRoutes.main => MainNavigationScreen(
        gradesRepository: _gradesRepository,
        demoAvatars: _demoAvatars,
      ),
      AppRoutes.financial => const FinancialScreen(),
      AppRoutes.payment => PaymentScreen(
        initialMethod: arguments is PaymentMethod
            ? arguments
            : PaymentMethod.pix,
      ),
      AppRoutes.library => const LibraryScreen(),
      AppRoutes.catalog => CatalogScreen(
        initial: arguments is CatalogQuery ? arguments : const CatalogQuery(),
      ),
      AppRoutes.materials => const MaterialsScreen(),
      AppRoutes.notices => const NoticesScreen(),
      AppRoutes.notifications => NotificationsScreen(
        notifications: arguments is ValueNotifier<List<AppNotification>>
            ? arguments
            : null,
      ),
      AppRoutes.support => const SupportScreen(),
      AppRoutes.newTicket => const NewTicketScreen(),
      AppRoutes.ticketSent when arguments is SupportTicket => TicketSentScreen(
        ticket: arguments,
      ),
      AppRoutes.profile => ProfileScreen(demoAvatars: _demoAvatars),
      AppRoutes.professor => ProfessorShell(name: _session.staff!.name),
      AppRoutes.professorNewMaterial => NewMaterialScreen(
        audienceLabel: 'Para qual turma',
        author: _session.staff!.name,
        audienceOptions: [
          for (final teachingClass in teachingClasses)
            (
              label: '${teachingClass.code} · ${teachingClass.subject}',
              audiences: [teachingClass.code],
            ),
        ],
      ),
      AppRoutes.coordination => CoordinationShell(name: _session.staff!.name),
      AppRoutes.coordinationNewMaterial => NewMaterialScreen(
        audienceLabel: 'Para quem',
        author: _session.staff!.name,
        audienceOptions: coordinationAudiences,
      ),
      _ => const Scaffold(
        body: SafeArea(child: Center(child: Text('Rota não encontrada'))),
      ),
    };

    return MaterialPageRoute<void>(settings: settings, builder: (_) => screen);
  }

  Widget _entry({StaffRole? initialStaffRole}) {
    if (_session.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    switch (_session.staff?.role) {
      case StaffRole.professor:
        return ProfessorShell(name: _session.staff!.name);
      case StaffRole.coordination:
        return CoordinationShell(name: _session.staff!.name);
      case StaffRole.admin:
        return AdminShell(name: _session.staff!.name);
      case null:
        break;
    }
    if (_session.profile == null) {
      return LoginScreen(initialStaffRole: initialStaffRole);
    }
    if (_session.profile!.courseId == null) {
      return const CourseSelectionScreen();
    }
    return MainNavigationScreen(
      gradesRepository: _gradesRepository,
      demoAvatars: _demoAvatars,
    );
  }

  Widget _accessUnavailable(String message, Widget action) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              Text(message, textAlign: TextAlign.center),
              action,
            ],
          ),
        ),
      ),
    );
  }
}
