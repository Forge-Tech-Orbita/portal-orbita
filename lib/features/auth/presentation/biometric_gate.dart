import 'package:flutter/material.dart';

import '../data/academic_session.dart';
import '../data/biometric_lock.dart';

/// Cobre o app inteiro (inclusive rotas secundárias) enquanto bloqueado,
/// sem descartar a pilha de navegação.
class BiometricGate extends StatelessWidget {
  const BiometricGate({super.key, required this.lock, required this.child});

  final BiometricLock lock;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Visibility(maintainState: true, visible: !lock.locked, child: child),
        if (lock.locked) _LockScreen(lock: lock),
      ],
    );
  }
}

class _LockScreen extends StatefulWidget {
  const _LockScreen({required this.lock});

  final BiometricLock lock;

  @override
  State<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<_LockScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.lock.unlock();
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                const Icon(Icons.lock_outline, size: 48),
                Text(
                  'Sessão bloqueada',
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge,
                ),
                const Text(
                  'Confirme sua identidade para continuar.',
                  textAlign: TextAlign.center,
                ),
                FilledButton.icon(
                  onPressed: widget.lock.unlock,
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('Desbloquear'),
                ),
                OutlinedButton(
                  onPressed: () =>
                      AcademicSessionScope.maybeOf(context)?.signOut(),
                  child: const Text('Encerrar sessão'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
