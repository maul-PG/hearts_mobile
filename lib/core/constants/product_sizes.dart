typedef ProductSizeGroup = ({String key, String label, List<String> sizes});

const List<ProductSizeGroup> kProductSizeGroups = [
  (
    key: 'APPAREL',
    label: 'Pakaian',
    sizes: ['XS', 'S', 'M', 'L', 'XL', 'XXL'],
  ),
  (
    key: 'PANTS',
    label: 'Celana',
    sizes: ['26', '28', '30', '32', '34', '36', '38'],
  ),
  (
    key: 'FOOTWEAR',
    label: 'Sepatu',
    sizes: [
      'EU 36',
      'EU 37',
      'EU 38',
      'EU 39',
      'EU 40',
      'EU 41',
      'EU 42',
      'EU 43',
      'EU 44',
      'EU 45',
      'EU 46',
    ],
  ),
  (
    key: 'ONE_SIZE',
    label: 'One Size',
    sizes: ['OS'],
  ),
];

const Map<String, String> kCategorySizeGroup = {
  'Tops': 'APPAREL',
  'Outerwear': 'APPAREL',
  'Pants': 'PANTS',
  'Dresses': 'APPAREL',
  'Archive': 'APPAREL',
  'Footwear': 'FOOTWEAR',
  'Bags': 'ONE_SIZE',
  'Accessories': 'ONE_SIZE',
};

ProductSizeGroup? sizeGroupByKey(String key) {
  for (final group in kProductSizeGroups) {
    if (group.key == key) return group;
  }
  return null;
}

List<String> sizesForSizeGroup(String key) {
  return sizeGroupByKey(key)?.sizes ?? const [];
}

ProductSizeGroup? sizeGroupForCategory(String category) {
  final key = kCategorySizeGroup[category];
  if (key == null) return null;
  return sizeGroupByKey(key);
}

List<String> sizeOptionsForCategory(String category) {
  return sizeGroupForCategory(category)?.sizes ?? const [];
}

bool isValidSizeForCategory(String category, String size) {
  return sizeOptionsForCategory(category).contains(size);
}

const Map<String, String> kDefaultSizeByGroup = {
  'APPAREL': 'M',
  'PANTS': '32',
  'FOOTWEAR': 'EU 40',
  'ONE_SIZE': 'OS',
};

String defaultSizeForCategory(String category) {
  final options = sizeOptionsForCategory(category);
  if (options.isEmpty) return 'OS';
  final candidate = kDefaultSizeByGroup[kCategorySizeGroup[category]];
  if (candidate != null && options.contains(candidate)) return candidate;
  return options.first;
}

final Map<String, List<String>> kDefaultSizeOptionsByCategory = {
  for (final entry in kCategorySizeGroup.entries)
    entry.key: sizesForSizeGroup(entry.value),
};

final List<String> kAllProductSizes = [
  for (final group in kProductSizeGroups)
    for (final size in group.sizes) size,
];
