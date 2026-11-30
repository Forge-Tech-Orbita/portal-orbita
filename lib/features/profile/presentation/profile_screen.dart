import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/mock/student_mock.dart';
import '../../auth/data/academic_session.dart';
import '../../auth/data/biometric_lock.dart';
import '../../../core/widgets/account_avatar.dart';
import '../../../core/theme/orbita_colors.dart';
import '../../../core/widgets/student_id_card.dart';
import 'edit_profile_screen.dart';
import 'widgets/theme_selector.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.pickPhoto,
    this.isWeb = kIsWeb,
    this.preferences,
    this.showDemoAvatars = const bool.fromEnvironment('DEMO_AVATARS'),
  });

  /// Permite substituir o seletor de imagens em testes.
  final PickProfilePhoto? pickPhoto;

  /// Biometria só pode ser ativada nos apps Android/iOS.
  final bool isWeb;
  final SharedPreferences? preferences;
  final bool showDemoAvatars;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _demoAvatars = {
    'a': NetworkImage(
      'https://notas.marcosreisdutra.com.br/ricardo/aluno_a.jpg',
    ),
    'b': NetworkImage(
      'https://notas.marcosreisdutra.com.br/ricardo/aluno_b.jpg',
    ),
    'c': NetworkImage(
      'https://notas.marcosreisdutra.com.br/ricardo/aluno_c.jpg',
    ),
    'd': NetworkImage(
      'https://notas.marcosreisdutra.com.br/ricardo/aluno_d.jpg',
    ),
  };

  var _pushNotifications = true;
  // shortcut: a foto fica só no estado da tela, sem persistência.
  PersonalData? _localData;
  String? _dataUid;
  String? _demoAvatar;
  bool _changingAvatar = false;

  PersonalData get _data => _localData!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final profile = AcademicSessionScope.maybeOf(context)?.profile;
    if (_localData == null || _dataUid != profile?.uid) {
      _dataUid = profile?.uid;
      _demoAvatar = widget.showDemoAvatars && profile != null
          ? widget.preferences?.getString('profile.demoAvatar.${profile.uid}')
          : null;
      final student = profile?.student ?? demoStudent;
      _localData = (
        phone: student.phone,
        personalEmail: student.personalEmail,
        postalCode: student.postalCode,
        address: student.address,
        photo: null,
      );
    }
  }

  Future<void> _chooseDemoAvatar(String uid) async {
    setState(() => _changingAvatar = true);
    try {
      final choice = await showModalBottomSheet<String>(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final id in _demoAvatars.keys)
                ListTile(
                  title: Text('Avatar ${id.toUpperCase()}'),
                  selected: id == _demoAvatar && _data.photo == null,
                  onTap: () => Navigator.pop(sheetContext, id),
                ),
              if (_demoAvatar != null)
                ListTile(
                  title: const Text('Remover avatar da demonstração'),
                  onTap: () => Navigator.pop(sheetContext, ''),
                ),
            ],
          ),
        ),
      );
      if (!mounted || _dataUid != uid || choice == null) return;

      final image = _demoAvatars[choice];
      if (image != null) {
        var loaded = true;
        await precacheImage(
          image,
          context,
          onError: (_, _) => loaded = false,
        ).timeout(const Duration(seconds: 10));
        if (!loaded) throw StateError('Avatar indisponível');
      }
      if (!mounted || _dataUid != uid) return;

      final preferences = widget.preferences!;
      final key = 'profile.demoAvatar.$uid';
      final saved = image == null
          ? await preferences.remove(key)
          : await preferences.setString(key, choice);
      if (!saved) throw StateError('Preferência não gravada');
      if (!mounted || _dataUid != uid) return;
      setState(() {
        _demoAvatar = image == null ? null : choice;
        if (image != null) {
          _localData = (
            phone: _data.phone,
            personalEmail: _data.personalEmail,
            postalCode: _data.postalCode,
            address: _data.address,
            photo: null,
          );
        }
      });
    } catch (_) {
      if (!mounted || _dataUid != uid) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível trocar o avatar.')),
      );
    } finally {
      if (mounted) setState(() => _changingAvatar = false);
    }
  }

  Future<void> _toggleBiometrics(BiometricLock lock, bool value) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await lock.setEnabled(value);
    if (ok || !value || !mounted) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Não foi possível ativar o desbloqueio neste aparelho.'),
      ),
    );
  }

  Future<void> _edit() async {
    final session = AcademicSessionScope.maybeOf(context);
    final student = session?.profile?.student ?? demoStudent;
    final data = await Navigator.of(context).push<PersonalData>(
      MaterialPageRoute(
        settings: const RouteSettings(name: AppRoutes.editProfile),
        builder: (_) => EditProfileScreen(
          initial: _data,
          pickPhoto: widget.pickPhoto,
          student: student,
          onSave: session?.profile == null
              ? null
              : (data) => session!.saveContact(
                  phone: data.phone,
                  personalEmail: data.personalEmail,
                  postalCode: data.postalCode,
                  address: data.address,
                ),
        ),
      ),
    );
    if (!mounted || data == null) return;

    setState(() => _localData = data);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Dados pessoais atualizados.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final session = AcademicSessionScope.maybeOf(context);
    final lock = BiometricLockScope.maybeOf(context);
    final profile = session?.profile;
    final student = profile?.student ?? demoStudent;
    final colors = OrbitaColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Meu perfil')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('CONTA', style: textTheme.labelMedium),
              const SizedBox(height: 6),
              StudentIdCard(
                student: student,
                compact: true,
                photo: _data.photo ?? _demoAvatars[_demoAvatar],
              ),
              if (widget.showDemoAvatars &&
                  widget.preferences != null &&
                  profile != null)
                OutlinedButton.icon(
                  onPressed: _changingAvatar
                      ? null
                      : () => _chooseDemoAvatar(profile.uid),
                  icon: const Icon(Icons.image_outlined),
                  label: Text(
                    _changingAvatar
                        ? 'Aguarde…'
                        : 'Escolher avatar da demonstração',
                  ),
                ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (icon, label, value) in [
                        (Icons.badge_outlined, 'CPF', student.maskedCpf),
                        (
                          Icons.near_me_outlined,
                          'E-mail institucional',
                          student.email,
                        ),
                        (
                          Icons.person_outline,
                          'Telefone',
                          _data.phone.isEmpty
                              ? 'Não informado'
                              : maskPhone(_data.phone),
                        ),
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Icon(icon, size: 18, color: colors.muted),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  spacing: 12,
                                  runSpacing: 4,
                                  children: [Text(label), Text(value)],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (profile != null) ...[
                Text(
                  '${student.institution} · ${profile.semester} · ${student.period}',
                ),
                Text('Curso: ${student.course} · vínculo não editável'),
                const Text(
                  'Dados pessoais, foto e preferências são locais; não são salvos no banco.',
                ),
              ],
              OutlinedButton.icon(
                onPressed: _changingAvatar ? null : _edit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Editar dados pessoais'),
              ),
              const SizedBox(height: 14),
              Text('PREFERÊNCIAS', style: textTheme.labelMedium),
              const SizedBox(height: 6),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.notifications_outlined),
                      title: const Text('Notificações push'),
                      value: _pushNotifications,
                      onChanged: (value) =>
                          setState(() => _pushNotifications = value),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.fingerprint),
                      title: const Text('Biometria'),
                      subtitle: const Text(
                        'Biometria ou credencial do aparelho; só no app Android/iOS',
                      ),
                      value: lock?.enabled ?? false,
                      onChanged: widget.isWeb || lock == null
                          ? null
                          : (value) => _toggleBiometrics(lock, value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const ThemeSelector(),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => signOut(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.secondary,
                  side: BorderSide(color: colors.secondary),
                ),
                icon: const Icon(Icons.logout),
                label: const Text('Encerrar sessão'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
