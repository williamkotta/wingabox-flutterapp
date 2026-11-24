import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// App-wide state: token, user, language, current application.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  late final Api api = Api(() => token);
  String? token;
  Map<String, dynamic>? user;
  Map<String, dynamic>? application;
  Map<String, dynamic>? product;
  String language = 'en';
  bool ready = false;

  bool get signedIn => token != null && user != null;
  Map<String, dynamic> get profile => (user?['profile'] as Map<String, dynamic>?) ?? {};
  String get stage => '${application?['stage'] ?? ''}';

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString('token');
    language = prefs.getString('language') ?? 'en';
    if (token != null) {
      try {
        user = (await api.get('auth/me'))['user'] as Map<String, dynamic>;
        await refresh();
      } catch (_) {
        await signOut(remote: false);
      }
    }
    ready = true;
    notifyListeners();
  }

  Future<void> setLanguage(String lang) async {
    language = lang;
    (await SharedPreferences.getInstance()).setString('language', lang);
    notifyListeners();
  }

  Future<void> signIn(String t, Map<String, dynamic> u) async {
    token = t;
    user = u;
    (await SharedPreferences.getInstance()).setString('token', t);
    await refresh();
  }

  Future<void> refresh() async {
    final results = await Future.wait([api.get('me/application'), if (product == null) api.get('product')]);
    application = results[0]['application'] as Map<String, dynamic>?;
    if (results.length > 1) product = results[1];
    notifyListeners();
  }

  void setApplication(Map<String, dynamic>? a) {
    application = a;
    notifyListeners();
  }

  void setUser(Map<String, dynamic> u) {
    user = u;
    notifyListeners();
  }

  Future<void> signOut({bool remote = true}) async {
    if (remote) {
      try {
        await api.post('auth/logout');
      } catch (_) {}
    }
    token = null;
    user = null;
    application = null;
    (await SharedPreferences.getInstance()).remove('token');
    notifyListeners();
  }
}
