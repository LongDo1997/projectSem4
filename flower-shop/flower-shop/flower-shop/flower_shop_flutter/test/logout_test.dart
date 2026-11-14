import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flower_shop_flutter/auth.dart';
import 'package:flower_shop_flutter/shop.dart';
import 'package:flower_shop_flutter/shop_api.dart';

void main() {
  testWidgets('Header logout clears session and hides private order history', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final auth = AuthService()
      ..accessToken = 'token'
      ..email = 'customer@example.com';
    final api = ShopApi(
      auth,
      client: MockClient((r) async {
        dynamic data = {'items': [], 'totalPages': 0, 'total': 0};
        if (r.url.path.endsWith('/order')) {
          data = {
            'items': [
              {
                'id': 42,
                'status': 'OB',
                'totalAmount': 100,
                'paymentStatus': 'N',
              },
            ],
          };
        }
        return http.Response(jsonEncode({'code': 20000, 'data': data}), 200);
      }),
    );
    addTearDown(auth.dispose);
    addTearDown(api.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Shop(auth: auth, api: api),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('MY ORDERS'));
    await tester.pumpAndSettle();
    expect(find.text('Order #42'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('logout')));
    await tester.pumpAndSettle();
    expect(auth.accessToken, isNull);
    expect(auth.email, isNull);
    expect(find.byKey(const ValueKey('logout')), findsNothing);
    expect(find.text('Order #42'), findsNothing);
    expect(find.byTooltip('Đăng nhập'), findsOneWidget);
    await tester.tap(find.text('MY ORDERS'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to view your orders'), findsOneWidget);
    expect(find.text('Order #42'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
