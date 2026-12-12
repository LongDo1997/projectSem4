import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flower_shop_flutter/auth.dart';
import 'package:flower_shop_flutter/shop.dart';
import 'package:flower_shop_flutter/shop_api.dart';

http.Response ok(dynamic data) => http.Response(
  jsonEncode({'code': 20000, 'data': data}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('Guests cannot submit checkout', () async {
    final auth = AuthService(baseUrl: 'http://localhost:9003');
    final api = ShopApi(
      auth,
      client: MockClient((_) async => throw StateError('Must not call server')),
    );
    addTearDown(auth.dispose);
    addTearDown(api.dispose);
    await expectLater(
      api.checkout(
        paymentMethod: 'By Cash',
        name: 'Customer',
        address: 'Hanoi',
        phone: '0901234567',
      ),
      throwsA(isA<ShopException>()),
    );
  });

  for (final card in [false]) {
    testWidgets(
      '${card ? 'Card' : 'Cash'} checkout keeps cart on failure and consumes it on success',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1100, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final auth = AuthService(baseUrl: 'http://localhost:9003')
          ..accessToken = 'test-token';
        var quantity = 2;
        final requests = <Map<String, dynamic>>[];
        final pending = Completer<http.Response>();
        final api = ShopApi(
          auth,
          client: MockClient((r) async {
            if (r.url.path.endsWith('/bouquet')) {
              return ok({'items': [], 'totalPages': 0, 'total': 0});
            }
            if (r.url.path.endsWith('/order/detail/42')) {
              return ok({
                'orderDetailInfor': {
                  'id': 42,
                  'totalAmount': 1380000,
                  'status': 'OB',
                  'paymentMethod': card ? 'Credit Card' : 'By Cash',
                  'paymentStatus': card ? 'Y' : 'N',
                },
                'orderRecipientInfor': {
                  'name': 'Test Customer',
                  'phone': '0901234567',
                  'address': '123 Flower Street, Hanoi',
                },
                'orderItems': [
                  {
                    'bouquetName': 'Test bouquet',
                    'quantity': '2',
                    'price': '690000',
                    'imageUrl': '',
                  },
                ],
              });
            }
            if (r.url.path.endsWith('/order')) {
              return ok({
                'items': [
                  {'id': 42, 'status': 'OB', 'totalAmount': 1380000},
                ],
              });
            }
            if (r.url.path.endsWith('/cart')) {
              return ok({
                'items': quantity == 0
                    ? []
                    : [
                        {
                          'bouquetId': 7,
                          'bouquetName': 'Test bouquet',
                          'price': 690000,
                          'quantity': quantity,
                        },
                      ],
              });
            }
            if (r.url.path.endsWith('/order/checkout')) {
              expect(r.method, 'POST');
              expect(r.headers['Authorization'], 'Bearer test-token');
              expect(r.headers['content-type'], contains('application/json'));
              final body = jsonDecode(r.body) as Map<String, dynamic>;
              requests.add(body);
              expect(body['recipient'], {
                'name': 'Test Customer',
                'phone': '0901234567',
                'address': '123 Flower Street, Hanoi',
                'message': '',
              });
              expect(body.containsKey('totalAmount'), isFalse);
              if (body['simulationResult'] == 'DECLINED') {
                return http.Response(
                  jsonEncode({
                    'code': 10000,
                    'message':
                        'Simulated card payment was declined. Your cart has been kept.',
                  }),
                  200,
                );
              }
              return pending.future;
            }
            return ok({'items': []});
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
        await tester.ensureVisible(find.byTooltip(RegExp(r'^Cart ')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(RegExp(r'^Cart ')));
        await tester.pumpAndSettle();
        final checkout = find.textContaining('PROCEED TO CHECKOUT');
        await tester.ensureVisible(checkout);
        await tester.pumpAndSettle();
        await tester.tap(checkout);
        await tester.pumpAndSettle();
        for (final entry in {
          'name': 'Test Customer',
          'phone': '0901234567',
          'city': 'Hanoi',
          'address': '123 Flower Street',
        }.entries) {
          final field = find.byKey(ValueKey('delivery-${entry.key}'));
          await tester.ensureVisible(field);
          await tester.pumpAndSettle();
          await tester.enterText(field, entry.value);
        }
        await tester.ensureVisible(find.byType(Checkbox));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        expect(find.text('Cash on delivery'), findsOneWidget);
        expect(find.text('Card (simulation)'), findsNothing);
        expect(find.text('Simulated card result'), findsNothing);
        await tester.ensureVisible(find.text('PLACE ORDER'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('PLACE ORDER'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('PLACING ORDER...'), findsOneWidget);
        expect(quantity, 2);
        expect(requests.length, card ? 2 : 1);
        expect(
          requests.last['paymentMethod'],
          card ? 'Credit Card' : 'By Cash',
        );
        expect(requests.last.containsKey('simulationResult'), card);
        await tester.tap(find.text('PLACING ORDER...'));
        await tester.pump();
        expect(requests.length, card ? 2 : 1);
        quantity = 0;
        pending.complete(
          ok({
            'orderId': 42,
            'totalAmount': 1380000,
            'status': 'OB',
            'paymentMethod': card ? 'Credit Card' : 'By Cash',
            'paymentStatus': card ? 'Y' : 'N',
            'simulatedPayment': card,
          }),
        );
        await tester.pumpAndSettle();
        expect(find.text('Order #42'), findsWidgets);
        expect(find.text('Delivery information'), findsOneWidget);
        expect(find.text('Test Customer'), findsOneWidget);
        expect(find.text(card ? 'Paid' : 'Unpaid'), findsOneWidget);
        final backToOrders = find.text('BACK TO ORDERS');
        await tester.ensureVisible(backToOrders);
        await tester.tap(backToOrders);
        await tester.pumpAndSettle();
        expect(find.text('My orders'), findsWidgets);
        expect(find.text('Order #42'), findsOneWidget);
        expect(find.text('VIEW DETAILS'), findsOneWidget);
        await tester.ensureVisible(find.byTooltip(RegExp(r'^Cart ')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(RegExp(r'^Cart ')));
        await tester.pumpAndSettle();
        expect(find.text('Your cart is empty'), findsOneWidget);
      },
    );
  }
}
