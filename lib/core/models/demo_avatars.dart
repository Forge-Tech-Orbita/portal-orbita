import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DemoAvatars extends ChangeNotifier {
  DemoAvatars(this._preferences);

  final SharedPreferences _preferences;
  static const options = {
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

  String _key(String uid) => 'profile.demoAvatar.$uid';

  String? selected(String? uid) =>
      uid == null ? null : _preferences.getString(_key(uid));

  Future<bool> save(String uid, String? choice) async {
    final saved = choice == null
        ? await _preferences.remove(_key(uid))
        : await _preferences.setString(_key(uid), choice);
    if (saved && hasListeners) notifyListeners();
    return saved;
  }
}
