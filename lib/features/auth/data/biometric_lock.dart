import 'package:flutter/widgets.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'academic_session.dart';

/// Autenticação local do aparelho (biometria ou credencial do dispositivo).
abstract class DeviceAuthenticator {
  Future<bool> isSupported();
  Future<bool> authenticate(String reason);
}

/// Fail-closed: qualquer erro, cancelamento ou plataforma sem suporte é `false`.
class LocalDeviceAuthenticator implements DeviceAuthenticator {
  const LocalDeviceAuthenticator();

  @override
  Future<bool> isSupported() async {
    try {
      return await LocalAuthentication().isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await LocalAuthentication().authenticate(localizedReason: reason);
    } catch (_) {
      return false;
    }
  }
}

/// Bloqueia uma sessão Firebase já existente até a autenticação local.
/// Não é login, MFA nem guarda credenciais. A preferência é local, por UID.
///
/// Bloqueia na restauração da sessão (início do app) e ao voltar do segundo
/// plano após [backgroundLimit]. Um login por matrícula e senha não bloqueia.
class BiometricLock extends ChangeNotifier with WidgetsBindingObserver {
  BiometricLock({
    required this.session,
    this.authenticator = const LocalDeviceAuthenticator(),
    this.preferences,
    this.backgroundLimit = const Duration(minutes: 1),
    this.now = DateTime.now,
  }) {
    session.addListener(_onSession);
    WidgetsBinding.instance.addObserver(this);
    _onSession();
  }

  final AcademicSession session;
  final DeviceAuthenticator authenticator;
  final SharedPreferences? preferences;
  final Duration backgroundLimit;
  final DateTime Function() now;
  final _memory = <String>{};
  String? _uid;
  bool _resolved = false;
  bool _busy = false;
  bool _disposed = false;
  DateTime? _backgroundAt;

  bool locked = false;

  static String _key(String uid) => 'biometria_$uid';

  bool get enabled {
    final uid = _uid;
    if (uid == null) return false;
    return preferences?.getBool(_key(uid)) ?? _memory.contains(uid);
  }

  void _onSession() {
    if (session.loading) return;
    final uid = session.profile?.uid;
    if (uid == _uid && _resolved) return;
    final previous = _uid;
    _uid = uid;
    if (uid == null) {
      if (previous != null && !session.hasAccount) _forget(previous);
      _setLocked(false);
    } else if (!_resolved) {
      // Sessão restaurada na abertura do app.
      _setLocked(enabled);
    } else {
      _setLocked(false);
    }
    _resolved = true;
  }

  void _forget(String uid) {
    _memory.remove(uid);
    preferences?.remove(_key(uid));
  }

  void _setLocked(bool value) {
    if (_disposed || locked == value) return;
    locked = value;
    notifyListeners();
  }

  /// Desbloqueia após autenticação bem-sucedida; falha mantém o bloqueio.
  Future<bool> unlock() async {
    final uid = _uid;
    if (!locked || uid == null || _busy) return false;
    _busy = true;
    final ok = await authenticator.authenticate('Desbloqueie o Portal Órbita');
    _busy = false;
    if (_disposed || uid != _uid) return false;
    if (ok) _setLocked(false);
    return ok;
  }

  /// Ativa só após autenticar; desativa sem exigir autenticação.
  Future<bool> setEnabled(bool value) async {
    final uid = _uid;
    if (uid == null || _busy) return false;
    if (value) {
      if (!await authenticator.isSupported()) return false;
      _busy = true;
      final ok = await authenticator.authenticate('Ative o desbloqueio');
      _busy = false;
      if (_disposed || uid != _uid || !ok) return false;
      _memory.add(uid);
      await preferences?.setBool(_key(uid), true);
    } else {
      _forget(uid);
    }
    if (!_disposed) notifyListeners();
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_busy) return;
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _backgroundAt ??= now();
      case AppLifecycleState.resumed:
        final since = _backgroundAt;
        _backgroundAt = null;
        if (since != null &&
            enabled &&
            now().difference(since) >= backgroundLimit) {
          _setLocked(true);
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    session.removeListener(_onSession);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

class BiometricLockScope extends InheritedNotifier<BiometricLock> {
  const BiometricLockScope({
    super.key,
    required BiometricLock lock,
    required super.child,
  }) : super(notifier: lock);

  static BiometricLock? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<BiometricLockScope>()
      ?.notifier;
}
