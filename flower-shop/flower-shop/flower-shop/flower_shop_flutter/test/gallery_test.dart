import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flower_shop_flutter/auth.dart';
import 'package:flower_shop_flutter/shop_api.dart';
import 'package:flower_shop_flutter/storefront_widgets.dart';

void main() {
  testWidgets(
    'Gallery uses the backend array and changes the main image on tap',
    (tester) async {
      final product = Product.fromJson({
        'id': 1,
        'imageUrls': ['', ' '],
      });
      final auth = AuthService();
      final api = ShopApi(auth);
      addTearDown(auth.dispose);
      addTearDown(api.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              child: ProductGallery(api: api, images: product.imageUrls),
            ),
          ),
        ),
      );
      expect(
        tester.widget<ProductImage>(find.byType(ProductImage).first).source,
        '',
      );
      await tester.tap(find.byType(InkWell).last);
      await tester.pump();
      expect(
        tester.widget<ProductImage>(find.byType(ProductImage).first).source,
        ' ',
      );
      await tester.tap(find.byKey(const ValueKey('gallery-thumbnail-0')));
      await tester.pump();
      expect(
        tester.widget<ProductImage>(find.byType(ProductImage).first).source,
        '',
      );
      expect(find.byType(ProductImage), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    },
  );
}
