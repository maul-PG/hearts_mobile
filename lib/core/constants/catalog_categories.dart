/// Sumber tunggal daftar kategori katalog.
///
/// Dipakai bersama oleh chip kategori Home, sheet filter, dan form jual agar
/// daftar tidak drift ketika kategori baru ditambahkan.
typedef CatalogCategory = ({String value, String label});

const List<CatalogCategory> kCatalogCategories = [
  (value: 'All', label: 'Semua'),
  (value: 'Tops', label: 'Tops'),
  (value: 'Outerwear', label: 'Outerwear'),
  (value: 'Pants', label: 'Pants'),
  (value: 'Footwear', label: 'Footwear'),
  (value: 'Archive', label: 'Archive'),
  (value: 'Dresses', label: 'Dresses'),
  (value: 'Bags', label: 'Bags'),
  (value: 'Accessories', label: 'Accessories'),
];
