import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/utils/marketplace_links.dart';

void main() {
  test('builds a Shopee search URL with an encoded keyword', () {
    final uri = shopeeSearchUri('jaket quilted wanita');

    expect(uri.scheme, 'https');
    expect(uri.host, 'shopee.co.id');
    expect(uri.path, '/search');
    expect(uri.queryParameters['keyword'], 'jaket quilted wanita');
  });

  test('builds a Tokopedia search URL with an encoded keyword', () {
    final uri = tokopediaSearchUri('jaket & outerwear');

    expect(uri.scheme, 'https');
    expect(uri.host, 'www.tokopedia.com');
    expect(uri.path, '/search');
    expect(uri.queryParameters['q'], 'jaket & outerwear');
  });
}
