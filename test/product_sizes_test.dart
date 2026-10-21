import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/constants/product_sizes.dart';

void main() {
  group('product size taxonomy', () {
    test('apparel categories use alpha sizes', () {
      expect(sizeOptionsForCategory('Tops'), contains('S'));
      expect(sizeOptionsForCategory('Outerwear'), contains('XXL'));
      expect(sizeOptionsForCategory('Archive'), isNot(contains('32')));
    });

    test('pants use numeric waist sizes', () {
      expect(sizeOptionsForCategory('Pants'), contains('32'));
      expect(sizeOptionsForCategory('Pants'), isNot(contains('M')));
    });

    test('footwear uses EU sizes', () {
      expect(sizeOptionsForCategory('Footwear'), contains('EU 42'));
      expect(sizeOptionsForCategory('Footwear'), isNot(contains('M')));
    });

    test('bags and accessories use one size', () {
      expect(sizeOptionsForCategory('Bags'), equals(['OS']));
      expect(sizeOptionsForCategory('Accessories'), equals(['OS']));
    });

    test('size validation respects category group', () {
      expect(isValidSizeForCategory('Tops', 'M'), isTrue);
      expect(isValidSizeForCategory('Footwear', 'M'), isFalse);
      expect(isValidSizeForCategory('Pants', '32'), isTrue);
      expect(isValidSizeForCategory('Bags', 'OS'), isTrue);
    });
  });
}
