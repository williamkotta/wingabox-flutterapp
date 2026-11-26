import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// App-wide state: token, user, language, current application, unread notifications.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  late final Api api = Api(() => token, onUnauthorized: () => signOut(remote: false));
  String? token;
  Map<String, dynamic>? user;
  Map<String, dynamic>? application;
  Map<String, dynamic>? product;
  String language = 'en';
  int unread = 0;
  bool ready = false;

  /// True once the customer picked a language on this phone; that choice then wins over the
  /// account's saved language and is synced to it (same rule as the website).
  bool _explicitLanguage = false;

  bool get signedIn => token != null && user != null;
  Map<String, dynamic> get profile => (user?['profile'] as Map<String, dynamic>?) ?? {};
  String get stage => '${application?['stage'] ?? ''}';
  String get firstName => '${user?['name'] ?? ''}'.trim().split(RegExp(r'\s+')).first;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    await Api.loadBaseUrl(prefs);
    token = prefs.getString('token');
    final saved = prefs.getString('language');
    _explicitLanguage = saved == 'en' || saved == 'sw';
    language = _explicitLanguage ? saved! : (WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'sw' ? 'sw' : 'en');
    if (token != null) {
      try {
        user = (await api.get('auth/me'))['user'] as Map<String, dynamic>;
        _syncLanguage();
        await refresh();
      } on ApiException catch (e) {
        // Only a rejected token signs you out; being offline must not.
        if (e.status == 401) await signOut(remote: false);
      } catch (_) {}
    }
    ready = true;
    notifyListeners();
  }

  Future<void> setLanguage(String lang) async {
    language = lang;
    _explicitLanguage = true;
    (await SharedPreferences.getInstance()).setString('language', lang);
    notifyListeners();
    if (signedIn && user?['language'] != lang) {
      user = {...?user, 'language': lang};
      try {
        await api.patch('auth/me', {'language': lang}); // SMS and email follow the app language
      } catch (_) {}
    }
  }

  Future<void> signIn(String t, Map<String, dynamic> u) async {
    token = t;
    user = u;
    (await SharedPreferences.getInstance()).setString('token', t);
    _syncLanguage();
    await refresh();
  }

  /// Phone choice wins and is saved to the account; with no choice yet, adopt the account's.
  void _syncLanguage() {
    final saved = '${user?['language'] ?? ''}';
    if (saved == language || (saved != 'en' && saved != 'sw')) return;
    if (_explicitLanguage) {
      setLanguage(language);
    } else {
      language = saved;
    }
  }

  Future<void> refresh() async {
    final results = await Future.wait([api.get('me/application'), if (product == null) api.get('product')]);
    application = results[0]['application'] as Map<String, dynamic>?;
    if (results.length > 1) product = results[1];
    notifyListeners();
    refreshUnread();
  }

  Future<void> refreshUnread() async {
    try {
      unread = asCount((await api.get('notifications'))['unread']);
      notifyListeners();
    } catch (_) {}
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
    unread = 0;
    (await SharedPreferences.getInstance()).remove('token');
    notifyListeners();
  }
}

int asCount(dynamic v) => v is int ? v : int.tryParse('$v') ?? 0;
