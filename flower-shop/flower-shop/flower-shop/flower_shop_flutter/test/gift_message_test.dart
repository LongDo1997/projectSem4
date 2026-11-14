import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flower_shop_flutter/auth.dart';
import 'package:flower_shop_flutter/shop_api.dart';
import 'package:flower_shop_flutter/gift_message_field.dart';

void main() {
  testWidgets(
    'Fetch suggestions, select one, edit and switch to custom message',
    (tester) async {
      final auth = AuthService()..accessToken = 'token';
      final api = ShopApi(
        auth,
        client: MockClient((request) async {
          if (request.url.path.endsWith('/occasion/all')) {
            return http.Response(
              jsonEncode({
                'code': 20000,
                'data': {
                  'items': [
                    {'id': 1, 'name': 'Birthday'},
                    {'id': 2, 'name': 'Thanksgiving'},
                  ],
                },
              }),
              200,
            );
          }
          expect(request.url.path, '/api/v1/message/all');
          expect(request.headers['Authorization'], 'Bearer token');
          return http.Response(
            jsonEncode({
              'code': 20000,
              'data': {
                'items': [
                  {'occasionId': '1', 'content': 'Happy birthday!'},
                  {'occasionId': '2', 'content': 'Thank you!'},
                  {'occasionId': '1', 'content': 'Happy birthday!'},
                  {'content': ''},
                ],
              },
            }),
            200,
          );
        }),
      );
      final controller = TextEditingController();
      addTearDown(auth.dispose);
      addTearDown(api.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GiftMessageField(api: api, controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('message-suggestions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Happy birthday!').last);
      await tester.pumpAndSettle();
      expect(controller.text, 'Happy birthday!');
      await tester.enterText(
        find.byKey(const ValueKey('delivery-note')),
        'My personal greeting',
      );
      await tester.pumpAndSettle();
      expect(controller.text, 'My personal greeting');
      expect(
        tester
            .widget<DropdownButton<String>>(
              find.byKey(const ValueKey('message-suggestions')),
            )
            .value,
        '',
      );
      await tester.tap(find.byKey(const ValueKey('message-suggestions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thank you!').last);
      await tester.pumpAndSettle();
      expect(controller.text, 'Thank you!');
      await tester.tap(find.byKey(const ValueKey('message-suggestions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Write my own message').last);
      await tester.pumpAndSettle();
      expect(controller.text, '');
      await tester.tap(find.byKey(const ValueKey('message-occasion')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Birthday').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('message-suggestions')));
      await tester.pumpAndSettle();
      expect(find.text('Thank you!'), findsNothing);
      await tester.tap(find.text('Happy birthday!').last);
      await tester.pumpAndSettle();
      expect(controller.text, 'Happy birthday!');
      await tester.tap(find.byKey(const ValueKey('message-occasion')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thanksgiving').last);
      await tester.pumpAndSettle();
      expect(controller.text, '');
      await tester.enterText(
        find.byKey(const ValueKey('delivery-note')),
        'Personal note',
      );
      await tester.tap(find.byKey(const ValueKey('message-occasion')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Birthday').last);
      await tester.pumpAndSettle();
      expect(controller.text, 'Personal note');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Suggestion failure preserves custom input and supports retry', (
    tester,
  ) async {
    final auth = AuthService()..accessToken = 'token';
    var calls = 0;
    final api = ShopApi(
      auth,
      client: MockClient((request) async {
        if (request.url.path.endsWith('/occasion/all')) {
          return http.Response(
            jsonEncode({
              'code': 20000,
              'data': {'items': []},
            }),
            200,
          );
        }
        calls++;
        return calls == 1
            ? http.Response('', 500)
            : http.Response(
                jsonEncode({
                  'code': 20000,
                  'data': {'items': []},
                }),
                200,
              );
      }),
    );
    final controller = TextEditingController(text: 'Keep my message');
    addTearDown(auth.dispose);
    addTearDown(api.dispose);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GiftMessageField(api: api, controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Message suggestions could not be loaded'),
      findsOneWidget,
    );
    expect(controller.text, 'Keep my message');
    await tester.tap(find.text('Retry suggestions'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(
      find.text('No suggestions yet. Write your own message below.'),
      findsOneWidget,
    );
    expect(controller.text, 'Keep my message');
  });
}
