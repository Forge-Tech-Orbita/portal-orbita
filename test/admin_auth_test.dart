import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portal_orbita/core/constants/app_routes.dart';
import 'package:portal_orbita/features/admin/data/admin.dart';
import 'package:portal_orbita/features/admin/presentation/admin_shell.dart';
import 'package:portal_orbita/features/auth/data/staff_profile.dart';
import 'package:portal_orbita/features/auth/presentation/login_screen.dart';

import 'helpers.dart';

void main() {
  test('e-mail fictício e vigência do pedido de papel são validados', () {
    expect(validateAdminEmail('adm.ana@orbita.edu'), isNull);
    expect(validateAdminEmail('ADM.Lucas@orbita.edu'), isNull);
    expect(validateAdminEmail('marina.costa@orbita.edu'), isNotNull);
    expect(validateAdminEmail(''), isNotNull);
    final today = DateTime(2026, 11, 19);
    expect(validateValidity('31/12/2026', today), isNull);
    expect(
      validateValidity('19/11/2026', today),
      'A vigência deve terminar no futuro.',
    );
    expect(validateValidity('31/02/2027', today), 'Data inválida.');
    expect(validateValidity('2026-12-31', today), 'Use o formato dd/mm/aaaa.');
  });

  testWidgets('acesso administrativo exige credenciais e vínculo de admin', (
    tester,
  ) async {
    final auth = staffRepository(StaffRole.admin)..account = null;
    final membership = auth.staffProfile;
    await pumpTestApp(tester, repository: auth);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed(AppRoutes.adminLogin);
    await tester.pumpAndSettle();
    expect(accessChip(tester, 'Administrador').selected, isTrue);

    Future<void> submit(String registration) async {
      await tester.enterText(find.byType(TextFormField).first, registration);
      await tester.enterText(find.byType(TextFormField).last, 'test-only');
      await tapVisible(tester, find.text('ENTRAR NO PORTAL'));
    }

    await submit('800000002');
    expect(find.textContaining('Não foi possível entrar'), findsOneWidget);
    expect(find.byType(AdminShell), findsNothing);

    auth.staffProfile = null;
    await submit('800000001');
    expect(find.textContaining('Não foi possível carregar'), findsOneWidget);
    expect(find.byType(AdminShell), findsNothing);
    await tapVisible(tester, find.text('Encerrar sessão e tentar novamente'));

    auth.staffProfile = membership;
    if (!accessChip(tester, 'Administrador').selected) {
      await tapVisible(
        tester,
        find.widgetWithText(ChoiceChip, 'Administrador'),
      );
    }
    await submit('800000001');
    expect(find.byType(AdminShell), findsOneWidget);

    await tapVisible(tester, find.byTooltip('Sair do portal administrativo'));
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AdminShell, skipOffstage: false), findsNothing);
    expect(auth.account, isNull);
  });
}
