import 'package:web/web.dart' as web;
import 'session_store.dart';

SessionStore createSessionStore() => _BrowserSessionStore();

class _BrowserSessionStore implements SessionStore {
  @override
  String? read(String key) => web.window.sessionStorage.getItem(key);
  @override
  void write(String key, String value) =>
      web.window.sessionStorage.setItem(key, value);
  @override
  void remove(String key) => web.window.sessionStorage.removeItem(key);
}
