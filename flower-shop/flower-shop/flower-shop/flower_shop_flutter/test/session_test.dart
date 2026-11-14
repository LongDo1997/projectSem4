import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flower_shop_flutter/auth.dart';
import 'package:flower_shop_flutter/session_store.dart';

class MemoryStore implements SessionStore {
  final values = <String, String>{};
  @override
  String? read(String key) => values[key];
  @override
  void write(String key, String value) => values[key] = value;
  @override
  void remove(String key) => values.remove(key);
}

String token(int expires) =>
    'header.${base64Url.encode(utf8.encode(jsonEncode({'exp': expires}))).replaceAll('=', '')}.signature';

void main() {
  test(
    'Login survives service recreation and logout clears the saved session',
    () async {
      final store = MemoryStore();
      final jwt = token(DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600);
      final first = AuthService(
        sessionStore: store,
        client: MockClient(
          (_) async => http.Response(jsonEncode({'accessToken': jwt}), 200),
        ),
      );
      addTearDown(first.dispose);
      await first.login('customer@example.com', 'password');
      final afterRefresh = AuthService(sessionStore: store);
      addTearDown(afterRefresh.dispose);
      expect(afterRefresh.accessToken, jwt);
      expect(afterRefresh.email, 'customer@example.com');
      afterRefresh.logout();
      expect(store.values, isEmpty);
      final afterLogout = AuthService(sessionStore: store);
      addTearDown(afterLogout.dispose);
      expect(afterLogout.isLoggedIn, isFalse);
    },
  );
  test('Expired and malformed saved sessions are removed', () {
    for (final saved in [
      'invalid json',
      jsonEncode({'accessToken': token(1), 'email': 'customer@example.com'}),
    ]) {
      final store = MemoryStore()
        ..write('rosebud-session:http://localhost:9003', saved);
      final auth = AuthService(
        sessionStore: store,
        baseUrl: 'http://localhost:9003',
      );
      addTearDown(auth.dispose);
      expect(auth.isLoggedIn, isFalse);
      expect(store.values, isEmpty);
    }
  });
}
