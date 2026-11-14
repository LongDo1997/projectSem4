import 'package:flutter_test/flutter_test.dart';
import 'package:flower_shop_flutter/auth.dart';
import 'package:flower_shop_flutter/shop_api.dart';

void main() {
  test(
    'Selects the first nonempty image URL and preserves the image server port',
    () {
      final auth = AuthService(baseUrl: 'http://10.0.2.2:9003');
      final api = ShopApi(auth);
      addTearDown(auth.dispose);
      addTearDown(api.dispose);
      expect(
        api.imageUrl('http://localhost:5283/images/a.jpg,/images/b.jpg'),
        'http://10.0.2.2:5283/images/a.jpg',
      );
      expect(
        api.imageUrl(' , /images/a.jpg, /images/b.jpg'),
        'http://10.0.2.2:9003/images/a.jpg',
      );
      expect(api.imageUrl(' , '), '');
      expect(
        api.imageUrl('https://example.com/a.jpg'),
        'https://example.com/a.jpg',
      );
    },
  );
}
