import 'package:flutter_test/flutter_test.dart';
import 'package:heatscollection/core/utils/search_suggestions.dart';

void main() {
  const products = <Map<String, dynamic>>[
    {
      'title': 'Archival Maison Margiela Artisanal Denim Jacket',
      'category': 'Outerwear',
      'styleTags': ['Archive', 'High Fashion', 'Denim', 'Parisian'],
    },
    {
      'title': 'Vintage 1996 Nirvana In Utero Tour Tee',
      'category': 'Tops',
      'styleTags': ['Vintage', 'Band Tee', 'Grunge', '90s'],
    },
  ];

  group('buildSearchSuggestions', () {
    test('mengembalikan kosong bila query terlalu pendek', () {
      final result = buildSearchSuggestions(products, query: 's');
      expect(result, isEmpty);
    });

    test('mencococokkan awalan kata dari style tag dan judul', () {
      final result = buildSearchSuggestions(products, query: 'shi');

      expect(result, isNotEmpty);
      expect(result.first.text, 'Shirt');
      expect(
        result.any((s) => s.text == 'Shirt'),
        isTrue,
      );
    });

    test('menyorot kecocokan dari katalog sebelum istilah populer', () {
      final result = buildSearchSuggestions(products, query: 'den');

      expect(result.first.text, 'Denim');
      expect(result.first.type, SearchSuggestionType.style);
    });

    test('riwayat memiliki prioritas tertinggi', () {
      final result = buildSearchSuggestions(
        products,
        query: 'den',
        history: const ['Denim SPECIAL'],
      );

      expect(result.first.text, 'Denim SPECIAL');
      expect(result.first.type, SearchSuggestionType.history);
    });

    test('tidaksuggestion yang sama persis dengan query', () {
      final result = buildSearchSuggestions(products, query: 'Denim');
      expect(result.any((s) => s.text.toLowerCase() == 'denim'), isFalse);
    });

    test('menghormati batas jumlah saran', () {
      final result = buildSearchSuggestions(products, query: 'v', limit: 2);
      expect(result.length, lessThanOrEqualTo(2));
    });

    test('mencoret kata umum dan duplikat', () {
      final result = buildSearchSuggestions(
        const [
          {'title': 'Vintage Tee With The Logo', 'category': 'Tops', 'styleTags': ['Vintage']},
        ],
        query: 'vintage',
      );

      final texts = result.map((s) => s.text.toLowerCase()).toList();
      expect(texts.toSet().length, texts.length);
      expect(texts.contains('the'), isFalse);
    });
  });
}
