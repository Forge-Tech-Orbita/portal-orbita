import 'package:flutter/widgets.dart';

import '../../../core/models/notice.dart';
import '../../auth/data/academic_session.dart';
import 'notices_repository.dart';

/// Mural do curso do aluno, carregado uma vez por sessão/curso e compartilhado
/// entre o Início e os Avisos. Respostas de outra sessão são descartadas.
class NoticesController extends ChangeNotifier {
  NoticesController({required this.repository, required this.session}) {
    session.addListener(_sync);
    _sync();
  }

  final NoticesRepository repository;
  final AcademicSession session;
  List<Notice> notices = const [];
  bool loading = false;
  String? error;
  String? _key;
  int _generation = 0;
  bool _disposed = false;

  void _sync() {
    final profile = session.profile;
    final key = session.loading || profile?.courseId == null
        ? null
        : '${profile!.uid}|${profile.institutionId}|${profile.courseId}';
    if (key == _key) return;
    _key = key;
    if (key == null) {
      _generation++;
      notices = const [];
      loading = false;
      error = null;
      notifyListeners();
    } else {
      reload();
    }
  }

  Future<void> reload() async {
    final profile = session.profile;
    if (profile == null || profile.courseId == null) return;
    final generation = ++_generation;
    notices = const [];
    error = null;
    loading = true;
    notifyListeners();
    try {
      final loaded = await repository.loadNotices(profile);
      if (_disposed || generation != _generation) return;
      notices = loaded;
      loading = false;
    } catch (caught) {
      if (_disposed || generation != _generation) return;
      loading = false;
      error = caught is FormatException
          ? 'Os avisos estão indisponíveis. Tente novamente.'
          : 'Não foi possível carregar os avisos. Confira a conexão e tente novamente.';
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    session.removeListener(_sync);
    super.dispose();
  }
}

class NoticesScope extends InheritedNotifier<NoticesController> {
  const NoticesScope({
    super.key,
    required NoticesController controller,
    required super.child,
  }) : super(notifier: controller);

  static NoticesController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NoticesScope>()?.notifier;
}
