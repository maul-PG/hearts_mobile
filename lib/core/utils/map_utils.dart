/// Utilitas normalisasi map agar cast downstream ke `Map<String, dynamic>?`
/// selalu aman.
///
/// Dua sumber data di aplikasi ini menghasilkan map tanpa jaminan key String:
/// - Hive menyimpan nested map sebagai `Map<dynamic, dynamic>`
/// - `jsonDecode` dapat mengembalikan map tanpa key yang dijamin String
///
/// Keduanya dinormalisasi secara rekursif lewat fungsi di bawah ini.
library;

/// Konversi rekursif: map → `Map<String, dynamic>`, list → list terkonversi.
dynamic toStringKeyed(dynamic value) {
  if (value is Map) {
    return Map<String, dynamic>.fromEntries(
      value.entries.map((e) => MapEntry(e.key.toString(), toStringKeyed(e.value))),
    );
  }
  if (value is List) {
    return value.map(toStringKeyed).toList();
  }
  return value;
}

/// Konversi satu map apa pun menjadi `Map<String, dynamic>`.
/// Nested map ikut dinormalisasi. Nilai non-map menghasilkan map kosong.
Map<String, dynamic> asStringMap(dynamic value) {
  if (value is! Map) return <String, dynamic>{};
  return Map<String, dynamic>.fromEntries(
    value.entries.map((e) => MapEntry(e.key.toString(), toStringKeyed(e.value))),
  );
}

/// Sama seperti [asStringMap] tetapi mempertahankan `null` untuk nilai non-map.
Map<String, dynamic>? asStringMapOrNull(dynamic value) {
  if (value is! Map) return null;
  return asStringMap(value);
}
