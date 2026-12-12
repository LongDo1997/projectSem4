import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flower_shop_flutter/auth.dart';
import 'package:flower_shop_flutter/shop_api.dart';
import 'package:flower_shop_flutter/orders_page.dart';
import 'package:flower_shop_flutter/storefront_widgets.dart' show ProductImage;

http.Response ok(dynamic data) => http.Response(jsonEncode({'code': 20000, 'data': data}), 200);

void main() {
  test('Order API requires login and does not make a guest request', () async {
    final auth = AuthService();
    final api = ShopApi(auth, client: MockClient((_) async => throw StateError('Guest request')));
    addTearDown(auth.dispose);
    addTearDown(api.dispose);
    await expectLater(api.orders(), throwsA(isA<ShopException>()));
    await expectLater(api.orderDetail('42'), throwsA(isA<ShopException>()));
  });

  testWidgets('Orders load with auth, filter, show recipient and historical prices on mobile', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final auth = AuthService(baseUrl: 'http://localhost:9003')..accessToken = 'order-token';
    final api = ShopApi(auth, client: MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer order-token');
      if (request.url.path.endsWith('/order')) {
        return ok({'items': [
          {'id': 1, 'status': 'CO', 'paymentStatus': 'N', 'totalAmount': 100},
          {'id': 42, 'status': 'OB', 'paymentStatus': 'Y', 'paymentMethod': 'Credit Card', 'totalAmount': 1380000, 'createdAt': '2026-11-14T10:00:00Z'},
        ]});
      }
      expect(request.url.path, '/api/v1/order/detail/42');
      return ok({
        'orderDetailInfor': {'id': 42, 'status': 'OB', 'paymentStatus': 'Y', 'paymentMethod': 'Credit Card', 'totalAmount': 1380000},
        'orderRecipientInfor': {'name': 'Test Recipient', 'phone': '0901234567', 'address': '123 Flower Street', 'message': 'Happy birthday'},
        'orderItems': [{'bouquetName': 'Birthday roses', 'quantity': '2', 'price': '690000', 'imageUrls': ['first.jpg', 'second.jpg']}],
      });
    }));
    addTearDown(auth.dispose);
    addTearDown(api.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: OrdersPage(api: api, onSignIn: () async {}, onShop: () {})))));
    await tester.pumpAndSettle();
    expect(find.text('Order #42'), findsOneWidget);
    expect(find.text('Order #1'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Booked').last);
    await tester.pumpAndSettle();
    expect(find.text('Order #1'), findsNothing);
    await tester.ensureVisible(find.text('VIEW DETAILS'));
    await tester.tap(find.text('VIEW DETAILS'));
    await tester.pumpAndSettle();
    expect(find.text('Test Recipient'), findsOneWidget);
    expect(find.text('123 Flower Street'), findsOneWidget);
    expect(find.text('Happy birthday'), findsOneWidget);
    expect(find.text('Birthday roses'), findsOneWidget);
    expect(find.text('Quantity: 2'), findsOneWidget);
    expect(tester.widget<ProductImage>(find.byType(ProductImage)).source, 'first.jpg');
    expect(find.text('Subtotal: ${money(1380000)}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Order errors offer retry and recover to empty history', (tester) async {
    final auth = AuthService()..accessToken = 'token';
    var calls = 0;
    final api = ShopApi(auth, client: MockClient((_) async {
      calls++;
      return calls == 1 ? http.Response('server failure', 500) : ok({'items': []});
    }));
    addTearDown(auth.dispose);
    addTearDown(api.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: OrdersPage(api: api, onSignIn: () async {}, onShop: () {})))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TRY AGAIN'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Your placed orders will appear here.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}