import 'package:flutter/material.dart';

import '../../../core/constants/institution_catalog.dart';
import '../../../core/widgets/labeled_field.dart';
import '../../../core/widgets/orbit_logo.dart';
import '../data/academic_session.dart';
import '../data/staff_profile.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.initialStaffRole});

  final StaffRole? initialStaffRole;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _registration = TextEditingController();
  final _password = TextEditingController();
  String _institution = institutions.keys.first;
  late StaffRole? _staffRole = widget.initialStaffRole;

  Future<void> _login() async {
    final session = AcademicSessionScope.maybeOf(context);
    if (session == null ||
        session.loading ||
        !_formKey.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    final password = _password.text;
    _password.clear();
    await session.signIn(
      _institution,
      _registration.text.trim(),
      password,
      staffRole: _staffRole,
    );
  }

  void _switchAccess(StaffRole? role) {
    _formKey.currentState!.reset();
    _registration.clear();
    _password.clear();
    setState(() {
      _institution = institutions.keys.first;
      _staffRole = role;
    });
  }

  @override
  void dispose() {
    _registration.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = AcademicSessionScope.maybeOf(context);
    final busy = session?.loading ?? false;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 32),
                      const OrbitLogo(),
                      const SizedBox(height: 28),
                      Text(switch (_staffRole) {
                        StaffRole.professor => 'Acesso do professor · Firebase',
                        StaffRole.coordination =>
                          'Acesso da coordenação · Firebase',
                        StaffRole.admin => 'Acesso administrativo · Firebase',
                        null => 'Acesso do aluno · Firebase',
                      }),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _institution,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Instituição',
                        ),
                        items: [
                          for (final entry in institutions.entries)
                            DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value.name),
                            ),
                        ],
                        onChanged: busy
                            ? null
                            : (value) => setState(() => _institution = value!),
                      ),
                      const SizedBox(height: 14),
                      LabeledField(
                        label: 'Matrícula',
                        child: TextFormField(
                          controller: _registration,
                          enabled: !busy,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            hintText: 'Digite sua matrícula',
                          ),
                          validator: (value) {
                            try {
                              technicalEmail(
                                _institution,
                                (value ?? '').trim(),
                              );
                              return null;
                            } on FormatException {
                              return 'Informe uma matrícula numérica de até 20 dígitos.';
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      LabeledField(
                        label: 'Senha de acesso',
                        child: TextFormField(
                          controller: _password,
                          enabled: !busy,
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            hintText: 'Digite sua senha',
                          ),
                          validator: (value) => (value ?? '').isEmpty
                              ? 'Senha obrigatória'
                              : null,
                          onFieldSubmitted: (_) => _login(),
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (session?.error case final String error)
                        Text(error, semanticsLabel: 'Erro: $error'),
                      FilledButton.icon(
                        onPressed: busy ? null : _login,
                        icon: const Icon(Icons.arrow_forward),
                        label: Text(
                          busy ? 'AUTENTICANDO...' : 'ENTRAR NO PORTAL',
                        ),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => showDialog<void>(
                                context: context,
                                builder: (context) => const AlertDialog(
                                  title: Text('Recuperação de acesso'),
                                  content: Text(
                                    'Solicite a redefinição ao responsável pelas contas de demonstração.',
                                  ),
                                ),
                              ),
                        child: const Text('Esqueci minha senha'),
                      ),
                      if (session?.error != null)
                        TextButton(
                          onPressed: busy ? null : session?.signOut,
                          child: const Text(
                            'Encerrar sessão e tentar novamente',
                          ),
                        ),
                      for (final (role, label) in const [
                        (null, 'Voltar ao acesso do aluno'),
                        (StaffRole.professor, 'Acesso do professor'),
                        (StaffRole.coordination, 'Acesso da coordenação'),
                        (StaffRole.admin, 'Acesso administrativo'),
                      ])
                        if (_staffRole != role)
                          TextButton(
                            onPressed: busy || (session?.hasAccount ?? false)
                                ? null
                                : () => _switchAccess(role),
                            child: Text(label),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
