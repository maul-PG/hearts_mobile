/// Utilitas rekomendasi pencarian (search-as-you-type).
///
/// Saran disusun dari empat sumber yang sudah tersedia di sisi klien:
/// riwayat pencarian user, katalog yang sedang dimuat (kategori, style tag,
/// dan judul produk), serta daftar istilah populer di dunia preloved fashion.
/// Semua digabung tanpa jaringan tambahan sehingga saran tetap muncul saat
/// perangkat offline.
library;

class SearchSuggestion {
  const SearchSuggestion({required this.text, required this.type});

  /// Teks yang ditampilkan (dan dikirim sebagai query bila dipilih).
  final String text;

  /// Asal saran, dipakai sebagai label kecil di baris saran.
  final String type;

  @override
  bool operator ==(Object other) =>
      other is SearchSuggestion && other.text.toLowerCase() == text.toLowerCase();

  @override
  int get hashCode => text.toLowerCase().hashCode;

  @override
  String toString() => 'SearchSuggestion($text, $type)';
}

/// Label sumber saran.
class SearchSuggestionType {
  const SearchSuggestionType._();

  static const String history = 'Riwayat';
  static const String popular = 'Populer';
  static const String category = 'Kategori';
  static const String style = 'Gaya';
  static const String product = 'Produk';
}

/// Istilah yang sering dicari pengguna di marketplace busana preloved.
///
/// Dipakai sebagai cadangan ketika katalog belum termuat atau istilah tidak
/// muncul di data seed, sehingga kolom pencarian tidak pernah kosong.
const List<String> kPopularSearchTerms = [
  'Shirt',
  'Tee',
  'Band Tee',
  'Hoodie',
  'Jacket',
  'Denim',
  'Vintage',
  'Archive',
  'Workwear',
  'Streetwear',
  'Grunge',
  'Minimalism',
  'Sneaker',
  'Boots',
  'Baggy',
  'Oversize',
  'Silk',
  'Leather',
  'Knitwear',
  'Flannel',
  'Cargo Pants',
  'Outerwear',
];

/// Kata umum yang tidak berguna sebagai saran.
const Set<String> _stopWords = {
  'the',
  'and',
  'with',
  'for',
  'from',
  'that',
  'this',
  'dari',
  'dan',
  'atau',
  'yang',
  'untuk',
  'size',
  'exclusive',
};

/// Minimum panjang query sebelum saran ditampilkan.
const int kMinSuggestionQueryLength = 2;

/// Maksimum jumlah saran yang ditampilkan.
const int kMaxSearchSuggestions = 8;

/// Bangun daftar saran pencarian untuk [query].
///
/// [products] adalah daftar produk mentah dari API (map JSON), [history] adalah
/// riwayat pencarian user. Hasil diurutkan dari yang paling relevan: kecocokan
/// di awal kata lebih dulu, lalu sumber saran (riwayat > populer > kategori >
/// gaya > produk), lalu teks terpendek.
List<SearchSuggestion> buildSearchSuggestions(
  List<Map<String, dynamic>> products, {
  required String query,
  List<String> history = const [],
  int limit = kMaxSearchSuggestions,
}) {
  final q = query.trim().toLowerCase();
  if (q.length < kMinSuggestionQueryLength) return const [];

  final candidates = <String, _SuggestionCandidate>{};

  void add(String text, String type, int priority) {
    final trimmed = text.trim();
    if (trimmed.length < 2) return;
    final key = trimmed.toLowerCase();
    if (key == q) return;
    final existing = candidates[key];
    if (existing != null && existing.priority <= priority) return;
    candidates[key] = _SuggestionCandidate(text: trimmed, type: type, priority: priority);
  }

  for (final term in history) {
    add(term, SearchSuggestionType.history, 0);
  }

  for (final product in products) {
    final category = product['category'];
    if (category is String) add(category, SearchSuggestionType.category, 1);

    final tags = product['styleTags'];
    if (tags is List) {
      for (final tag in tags) {
        if (tag is String) add(tag, SearchSuggestionType.style, 2);
      }
    }

    final title = product['title'];
    if (title is String) {
      add(title, SearchSuggestionType.product, 4);
      for (final word in title.split(RegExp(r'[^A-Za-z0-9]+'))) {
        if (word.length < 3) continue;
        if (_stopWords.contains(word.toLowerCase())) continue;
        add(word, SearchSuggestionType.product, 4);
      }
    }
  }

  for (final term in kPopularSearchTerms) {
    add(term, SearchSuggestionType.popular, 3);
  }

  final scored = <_ScoredSuggestion>[];
  for (final candidate in candidates.values) {
    final quality = _matchQuality(candidate.text, q);
    if (quality == null) continue;
    scored.add(_ScoredSuggestion(candidate: candidate, quality: quality));
  }

  scored.sort((a, b) {
    if (a.quality != b.quality) return a.quality.compareTo(b.quality);
    if (a.candidate.priority != b.candidate.priority) {
      return a.candidate.priority.compareTo(b.candidate.priority);
    }
    final byLength = a.candidate.text.length.compareTo(b.candidate.text.length);
    if (byLength != 0) return byLength;
    return a.candidate.text.toLowerCase().compareTo(b.candidate.text.toLowerCase());
  });

  return scored
      .take(limit)
      .map((item) => SearchSuggestion(text: item.candidate.text, type: item.candidate.type))
      .toList();
}

/// Nilai kecocokan: 0 = diawali query, 1 = awal kata, 2 = berisi di tengah.
int? _matchQuality(String text, String q) {
  final lower = text.toLowerCase();
  if (lower.startsWith(q)) return 0;
  for (final word in lower.split(RegExp(r'[^a-z0-9]+'))) {
    if (word.startsWith(q)) return 1;
  }
  if (lower.contains(q)) return 2;
  return null;
}

class _SuggestionCandidate {
  const _SuggestionCandidate({
    required this.text,
    required this.type,
    required this.priority,
  });

  final String text;
  final String type;
  final int priority;
}

class _ScoredSuggestion {
  const _ScoredSuggestion({required this.candidate, required this.quality});

  final _SuggestionCandidate candidate;
  final int quality;
}
