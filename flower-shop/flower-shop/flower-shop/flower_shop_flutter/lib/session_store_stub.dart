import 'session_store.dart';

SessionStore createSessionStore() => _NoStorage();

class _NoStorage implements SessionStore {
  @override
  String? read(String key) => null;
  @override
  void write(String key, String value) {}
  @override
  void remove(String key) {}
}
