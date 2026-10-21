const SIZE_GROUPS = {
  APPAREL: {
    key: 'APPAREL',
    label: 'Pakaian',
    sizes: ['XS', 'S', 'M', 'L', 'XL', 'XXL'],
  },
  PANTS: {
    key: 'PANTS',
    label: 'Celana',
    sizes: ['26', '28', '30', '32', '34', '36', '38'],
  },
  FOOTWEAR: {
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
  },
  ONE_SIZE: {
    key: 'ONE_SIZE',
    label: 'One Size',
    sizes: ['OS'],
  },
};

const CATEGORY_SIZE_GROUP = {
  Tops: 'APPAREL',
  Outerwear: 'APPAREL',
  Pants: 'PANTS',
  Dresses: 'APPAREL',
  Archive: 'APPAREL',
  Footwear: 'FOOTWEAR',
  Bags: 'ONE_SIZE',
  Accessories: 'ONE_SIZE',
};

const SIZE_GROUPS_LIST = Object.values(SIZE_GROUPS);

const SIZE_OPTIONS_BY_CATEGORY = Object.fromEntries(
  Object.keys(CATEGORY_SIZE_GROUP).map((category) => [
    category,
    SIZE_GROUPS[CATEGORY_SIZE_GROUP[category]].sizes,
  ]),
);

const ALL_SIZES = [
  ...new Set(SIZE_GROUPS_LIST.flatMap((group) => group.sizes)),
];

const APPAREL_ALPHA_SIZES = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];

const PANTS_ALPHA_MAP = {
  XS: '28',
  S: '30',
  M: '32',
  L: '34',
  XL: '36',
  XXL: '38',
};

function extractNumber(value) {
  const match = String(value).match(/\d+(?:[.,]\d+)?/);
  if (!match) return null;
  const number = Number.parseFloat(match[0].replace(',', '.'));
  return Number.isFinite(number) ? number : null;
}

function normalizeAlpha(raw) {
  const value = String(raw).toUpperCase().replace(/INTERNATIONAL|INT|KR/g, '').trim();
  if (!value) return null;
  if (APPAREL_ALPHA_SIZES.includes(value)) return value;
  if (/^(3XL|4XL|5XL|6XL|XXXL)$/.test(value)) return 'XXL';
  if (value === 'XXS') return 'XS';
  return null;
}

function normalizeApparelSize(raw) {
  if (raw === null || raw === undefined) return 'M';

  const value = String(raw).toUpperCase().trim();
  if (!value) return 'M';
  if (['1 0 - 6', '2 0 - 6', '4 0 - 6'].includes(value)) return 'M';

  const alpha = normalizeAlpha(value);
  if (alpha) return alpha;

  const number = extractNumber(value);
  if (number === null) return 'M';

  if (value.includes('FR')) {
    if (number <= 34) return 'XS';
    if (number <= 36) return 'S';
    if (number <= 38) return 'M';
    if (number <= 40) return 'L';
    if (number <= 42) return 'XL';
    return 'XXL';
  }

  if (value.includes('IT')) {
    if (number <= 38) return 'XS';
    if (number <= 40) return 'S';
    if (number <= 42) return 'M';
    if (number <= 44) return 'L';
    if (number <= 46) return 'XL';
    return 'XXL';
  }

  if (value.includes('UK') || value.includes('US')) {
    if (number >= 30) {
      if (number <= 36) return 'M';
      if (number <= 40) return 'L';
      if (number <= 42) return 'XL';
      return 'XXL';
    }
    if (number <= 2) return 'XS';
    if (number <= 6) return 'S';
    if (number <= 10) return 'M';
    if (number <= 14) return 'L';
    if (number <= 18) return 'XL';
    return 'XXL';
  }

  if (number <= 34) return 'XS';
  if (number <= 36) return 'S';
  if (number <= 38) return 'M';
  if (number <= 40) return 'L';
  if (number <= 44) return 'XL';
  return 'XXL';
}

function normalizePantsSize(raw) {
  if (raw === null || raw === undefined) return '32';

  const value = String(raw).toUpperCase().trim();
  if (!value) return '32';

  const alpha = normalizeAlpha(value);
  if (alpha) return PANTS_ALPHA_MAP[alpha] || '32';

  const number = extractNumber(value);
  if (number === null) return '32';

  if (value.includes('IT')) {
    if (number <= 44) return '28';
    if (number <= 46) return '30';
    if (number <= 48) return '32';
    if (number <= 50) return '34';
    if (number <= 52) return '36';
    return '38';
  }

  const waist = Math.round(number);
  if (waist <= 26) return '26';
  if (waist <= 28) return '28';
  if (waist <= 30) return '30';
  if (waist <= 32) return '32';
  if (waist <= 34) return '34';
  if (waist <= 36) return '36';
  return '38';
}

function normalizeFootwearSize(raw) {
  if (raw === null || raw === undefined) return 'EU 42';

  const value = String(raw).toUpperCase().trim();
  if (!value) return 'EU 42';

  const number = extractNumber(value);
  if (number === null) return 'EU 42';

  let eu = number;
  if (value.includes('US')) {
    eu = number + 32.5;
  } else if (value.includes('UK')) {
    eu = number + 33.5;
  }

  const rounded = Math.round(eu);
  if (rounded < 36) return 'EU 36';
  if (rounded > 46) return 'EU 46';
  return `EU ${rounded}`;
}

function normalizeOneSizeSize() {
  return 'OS';
}

function normalizeSizeForCategory(raw, category) {
  const group = CATEGORY_SIZE_GROUP[category] || 'APPAREL';

  if (group === 'PANTS') return normalizePantsSize(raw);
  if (group === 'FOOTWEAR') return normalizeFootwearSize(raw);
  if (group === 'ONE_SIZE') return normalizeOneSizeSize();
  return normalizeApparelSize(raw);
}

function sizesForCategory(category) {
  return SIZE_OPTIONS_BY_CATEGORY[category] || [];
}

function isValidSizeForCategory(category, size) {
  return sizesForCategory(category).includes(size);
}

module.exports = {
  SIZE_GROUPS,
  SIZE_GROUPS_LIST,
  CATEGORY_SIZE_GROUP,
  SIZE_OPTIONS_BY_CATEGORY,
  ALL_SIZES,
  normalizeSizeForCategory,
  sizesForCategory,
  isValidSizeForCategory,
};
