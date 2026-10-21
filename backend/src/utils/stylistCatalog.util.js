const FALLBACK_STYLIST_REPLY =
  'Aku khusus membantu styling dan rekomendasi produk dari katalog Hearts Collective. Ceritakan acara, budget, kategori, atau gaya yang kamu cari, ya.';

const CATEGORY_KEYWORDS = {
  Outerwear: ['outerwear', 'jaket', 'jacket', 'coat', 'blazer', 'mantel', 'parka', 'bomber'],
  Tops: ['top', 'tops', 'baju', 'kaos', 't-shirt', 'tee', 'kemeja', 'shirt', 'blouse', 'sweater', 'jumper', 'knit', 'hoodie'],
  Pants: ['celana', 'pants', 'trousers', 'jeans', 'kulot', 'short'],
  Dresses: ['dress', 'gaun', 'gown'],
  Footwear: ['sepatu', 'shoes', 'sneakers', 'loafer', 'loafers', 'boots', 'heels', 'sandal'],
  Bags: ['tas', 'bag', 'handbag', 'tote', 'clutch'],
  Accessories: ['aksesoris', 'accessory', 'kalung', 'necklace', 'cincin', 'ring', 'gelang', 'bracelet', 'topi', 'hat', 'scarf', 'syal'],
  Archive: ['archive', 'archival', 'rare', 'langka', 'collector'],
};

const OCCASION_KEYWORDS = {
  casual: ['santai', 'casual', 'kuliah', 'kampus', 'sekolah', 'jalan', 'hangout', 'coffee', 'weekend'],
  smartCasual: ['rapi', 'smart casual', 'kerja', 'kantor', 'interview', 'meeting', 'presentasi', 'formal kerja', 'kerja formal', 'formal'],
  evening: ['pesta', 'malam', 'dinner', 'party', 'elegant'],
  outdoor: ['dingin', 'hujan', 'outdoor', 'travel', 'liburan'],
};

const OCCASION_LABELS = {
  casual: 'santai',
  smartCasual: 'rapi',
  evening: 'pesta atau malam',
  outdoor: 'cuaca dingin atau outdoor',
};

const OCCASION_TAG_HINTS = {
  casual: ['casual', 'streetwear', 'daily', 'relaxed', 'vintage'],
  smartCasual: ['tailored', 'minimal', 'classic', 'smart', 'formal', 'office'],
  evening: ['evening', 'party', 'elegant', 'glam', 'statement', 'silk', 'satin'],
  outdoor: ['utility', 'weather', 'layering', 'outerwear', 'wool'],
};

const STOPWORDS = new Set([
  'yang', 'dan', 'untuk', 'dengan', 'dari', 'aku', 'saya', 'kamu', 'ini', 'itu', 'ada', 'apa',
  'cari', 'mau', 'ingin', 'bisa', 'boleh', 'rekomendasi', 'outfit', 'styling', 'style', 'budget',
  'bawah', 'atas', 'sampai', 'ukuran', 'size', 'warna', 'cocok', 'atau', 'juga', 'biar', 'tetap',
  'tapi', 'lebih', 'paling', 'murah', 'mahal', 'terjangkau', 'juta', 'ribu', 'the', 'and', 'for',
  'with', 'under', 'below', 'look', 'want', 'need', 'please', 'recommend', 'recommendation', 'good',
  'nice', 'some', 'from', 'this', 'that',
]);

const OUT_OF_SCOPE_PATTERNS = [
  /\b(escrow|hearts pay|top ?up|topup|tarik saldo|withdraw|refund|pengembalian dana)\b/i,
  /\b(cara (jual|beli|bayar|kirim)|jual barang|upload produk|pasang iklan|relist)\b/i,
  /\b(pengiriman|ongkos kirim|ongkir|resi|kurir|tracking|alamat pengiriman)\b/i,
  /\b(akun|password|login|logout|registrasi|daftar akun|kyc|verifikasi identitas|otp)\b/i,
  /\b(blockchain|garment passport|nft|hash|sha-?256|timed drop|voucher|mini game|game|koin|poin)\b/i,
  /\b(politik|presiden|coding|javascript|python|kesehatan|dokter|resep|saham|crypto|bitcoin)\b/i,
];

const STRONG_OUT_OF_SCOPE_PATTERNS =
  /\b(escrow|hearts pay|top ?up|topup|refund|pengiriman|ongkir|resi|kurir|password|login|logout|kyc|otp|blockchain|garment passport|nft|sha-?256)\b/i;

const STYLING_HINTS =
  /\b(outfit|styling|style|padu|padan|look|cocok|rekomendasi|warna|ukuran|size|bahan|potongan|kategori|budget|acara|kuliah|kantor|kerja|interview|pesta|jalan|hangout|casual|formal|vintage|outerwear|jaket|baju|kaos|kemeja|celana|sepatu|tas|aksesoris)\b/i;

const APPAREL_CATEGORIES = new Set(['Tops', 'Pants', 'Outerwear', 'Footwear', 'Dresses', 'Archive']);
const COMPLEMENTARY_CATEGORIES = new Set(['Bags', 'Accessories']);
const REFERENCE_HINTS = /\b(tadi|sebelumnya|produk tadi|yang tadi|itu|tersebut)\b/i;

const IDR_FORMATTER = new Intl.NumberFormat('id-ID', {
  style: 'currency',
  currency: 'IDR',
  maximumFractionDigits: 0,
});

function formatIdr(value) {
  return IDR_FORMATTER.format(Number(value) || 0);
}

function normalizeText(value) {
  return String(value || '').toLowerCase().replace(/\s+/g, ' ').trim();
}

function parseBudget(message = '') {
  const text = normalizeText(message).replace(/rp\.?\s*/g, '');
  const millionMatch = text.match(/(\d+(?:[.,]\d+)?)\s*(?:jt|juta|million)\b/);
  if (millionMatch) {
    return Math.round(Number(millionMatch[1].replace(',', '.')) * 1000000);
  }

  const thousandMatch = text.match(/(\d+(?:[.,]\d+)?)\s*(?:rb|ribu|k)\b/);
  if (thousandMatch) {
    return Math.round(Number(thousandMatch[1].replace(',', '.')) * 1000);
  }

  const rawMatch = text.match(
    /(?:budget|maks(?:imal)?|max|di bawah|dibawah|kurang dari|s\.?d\.?|sampai)\s*(?:rp\s*)?([\d.]+)/
  );
  if (rawMatch) {
    const digits = rawMatch[1].replace(/\./g, '');
    if (digits.length >= 4) return Number(digits);
  }

  return null;
}

function parseSize(message = '') {
  const text = normalizeText(message);
  const footwear = text.match(/\b(eu\s*\d{2})\b/);
  if (footwear) return footwear[1].replace(/\s+/g, ' ').toUpperCase();

  const labeled = text.match(/(?:size|ukuran)\s*(xxl|xl|xs|s|m|l)\b/);
  if (labeled) return labeled[1].toUpperCase();

  const pants = text.match(/(?:size|ukuran)\s*(2[6-9]|3[0-8])\b/);
  if (pants) return pants[1];

  const standalone = text.match(/\b(xxl|xl|xs|s|m|l)\b/);
  if (standalone) return standalone[1].toUpperCase();

  return null;
}

function detectOutOfScope(message = '') {
  const text = normalizeText(message);
  if (!text) return false;

  const hasStylingHint = STYLING_HINTS.test(text);
  return OUT_OF_SCOPE_PATTERNS.some((pattern) => {
    if (!pattern.test(text)) return false;
    if (hasStylingHint) return STRONG_OUT_OF_SCOPE_PATTERNS.test(text);
    return true;
  });
}

function findCategories(text) {
  return Object.entries(CATEGORY_KEYWORDS)
    .filter(([, keywords]) => keywords.some((keyword) => text.includes(keyword)))
    .map(([category]) => category);
}

function findOccasion(text) {
  if (OCCASION_KEYWORDS.evening.some((keyword) => text.includes(keyword))) {
    return 'evening';
  }

  return Object.keys(OCCASION_KEYWORDS).find((key) =>
    OCCASION_KEYWORDS[key].some((keyword) => text.includes(keyword))
  ) || null;
}

function extractKeywords(text) {
  return [...new Set(
    text
      .split(/[^a-z0-9]+/)
      .filter((word) => word.length >= 3 && !STOPWORDS.has(word))
      .filter((word) => !/^rp\d*$/.test(word) && !/^\d+$/.test(word))
  )].slice(0, 20);
}

function isApparelCategory(category) {
  return APPAREL_CATEGORIES.has(category);
}

function isComplementaryCategory(category) {
  return COMPLEMENTARY_CATEGORIES.has(category);
}

function resolveExcludedIds(products = [], excludeIds = [], message = '') {
  const ids = new Set(
    (Array.isArray(excludeIds) ? excludeIds : []).filter((id) => typeof id === 'string')
  );
  if (ids.size === 0) return ids;

  const text = normalizeText(message);
  if (REFERENCE_HINTS.test(text)) return new Set();

  const productsById = new Map(products.map((product) => [product.id, product]));

  for (const id of [...ids]) {
    const product = productsById.get(id);
    if (!product) {
      ids.delete(id);
      continue;
    }

    const referenceText = normalizeText([
      product.title,
      Array.isArray(product.styleTags) ? product.styleTags.join(' ') : '',
    ].join(' '));
    const referenceWords = referenceText
      .split(/[^a-z0-9]+/)
      .filter((word) => word.length >= 4);
    const matchCount = referenceWords.filter((word) => text.includes(word)).length;

    if (matchCount >= 2) ids.delete(id);
  }

  return ids;
}

function extractStylistSignals(message = '', history = []) {
  const currentText = normalizeText(message);
  const userHistory = history
    .filter((item) => item && item.role === 'user' && typeof item.content === 'string')
    .slice(-3)
    .map((item) => item.content);
  const historyText = normalizeText(userHistory.join(' '));
  const text = normalizeText([historyText, currentText].join(' '));

  const currentCategories = findCategories(currentText);
  const categories = currentCategories.length > 0 ? currentCategories : findCategories(historyText);
  const occasion = findOccasion(currentText) || findOccasion(text);

  const currentKeywords = extractKeywords(currentText);
  const keywords = currentKeywords.length > 0 ? currentKeywords : extractKeywords(text);

  const currentIsOutfitRequest =
    /\b(outfit|padu|padan|look|styling|set|pakaian|berpakaian)\b/.test(currentText);
  const historyIsOutfitRequest =
    /\b(outfit|padu|padan|look|styling|set|pakaian|berpakaian)\b/.test(historyText);
  const isOutfitRequest =
    currentIsOutfitRequest || (currentCategories.length === 0 && historyIsOutfitRequest);
  const requiresApparel =
    currentIsOutfitRequest ||
    currentCategories.some(isApparelCategory) ||
    (currentCategories.length === 0 && isOutfitRequest);

  return {
    text,
    currentText,
    categories,
    occasion,
    keywords,
    budget: parseBudget(message) ?? parseBudget(text),
    size: parseSize(message) ?? parseSize(text),
    isOutfitRequest,
    requiresApparel,
  };
}

function scoreProduct(product, signals) {
  const price = Number(product.priceIdr);
  if (signals.budget != null && price > signals.budget) return null;

  const haystack = normalizeText([
    product.title,
    product.category,
    product.description,
    Array.isArray(product.styleTags) ? product.styleTags.join(' ') : '',
    product.size,
    product.conditionRating,
  ].join(' '));

  let score = 0;
  if (signals.categories.includes(product.category)) score += 8;
  if (signals.size && normalizeText(product.size) === normalizeText(signals.size)) score += 6;

  for (const keyword of signals.keywords) {
    if (haystack.includes(keyword)) score += 2;
  }

  if (signals.occasion) {
    const hints = OCCASION_TAG_HINTS[signals.occasion] || [];
    if (hints.some((hint) => haystack.includes(hint))) score += 3;
  }

  if (signals.requiresApparel && isApparelCategory(product.category)) {
    score += 4;
  }

  if (signals.requiresApparel && isComplementaryCategory(product.category)) {
    score -= 2;
  }

  return score;
}

function selectFocusCandidates(products = [], signals, limit = 16, excludeIds = new Set()) {
  const excluded = excludeIds instanceof Set ? excludeIds : new Set(excludeIds || []);
  const scored = products
    .filter((product) => !excluded.has(product.id))
    .map((product) => ({ product, score: scoreProduct(product, signals) }))
    .filter((item) => item.score !== null);

  const timestamp = (product) => new Date(product.createdAt || 0).getTime();
  scored.sort((a, b) => b.score - a.score || timestamp(b.product) - timestamp(a.product));

  const hasApparelCandidates = scored.some((item) => isApparelCategory(item.product.category));
  const eligible = signals.requiresApparel && hasApparelCandidates
    ? scored.filter((item) => isApparelCategory(item.product.category))
    : scored;

  const selected = [];
  const selectedIds = new Set();

  const addProduct = (product) => {
    if (!product || selectedIds.has(product.id) || selected.length >= limit) return;
    selected.push(product);
    selectedIds.add(product.id);
  };

  if (signals.requiresApparel && signals.categories.length === 0) {
    for (const category of ['Tops', 'Pants', 'Outerwear', 'Footwear', 'Dresses']) {
      const candidate = eligible.find((item) => item.product.category === category);
      if (candidate) addProduct(candidate.product);
    }
  }

  for (const item of eligible) {
    addProduct(item.product);
    if (selected.length >= limit) break;
  }

  return selected;
}

function buildCatalogDigest(products = []) {
  return products.map((product) => {
    const title = String(product.title || '').replace(/\|/g, '/');
    const tags = Array.isArray(product.styleTags) ? product.styleTags.join(', ') : '';
    return `- ${product.id} | ${title} | ${product.category} | ${product.size} | ${product.conditionRating} | ${formatIdr(product.priceIdr)} | ${tags}`;
  }).join('\n');
}

function buildFocusDigest(products = []) {
  return products.map((product) => {
    const title = String(product.title || '').replace(/\|/g, '/');
    const description = String(product.description || '').replace(/\s+/g, ' ').slice(0, 140);
    const tags = Array.isArray(product.styleTags) ? product.styleTags.join(', ') : '';
    return `- ${product.id} | ${title} | ${product.category} | ${product.size} | ${product.conditionRating} | ${formatIdr(product.priceIdr)} | ${tags} | ${description}`;
  }).join('\n');
}

function validateRecommendations(ids, products, budget, options = {}) {
  const { requiresApparel = false, excludeIds = new Set() } = options;
  const excluded = excludeIds instanceof Set ? excludeIds : new Set(excludeIds || []);
  const idList = Array.isArray(ids) ? ids : [];
  const productsById = new Map(products.map((product) => [product.id, product]));
  const selected = [];
  let hadInvalid = false;

  for (const id of idList) {
    if (typeof id !== 'string') {
      hadInvalid = true;
      continue;
    }

    if (excluded.has(id)) {
      hadInvalid = true;
      continue;
    }

    const product = productsById.get(id);
    if (!product) {
      hadInvalid = true;
      continue;
    }

    if (budget != null && Number(product.priceIdr) > budget) {
      hadInvalid = true;
      continue;
    }

    if (selected.some((item) => item.id === id)) continue;
    selected.push(product);
    if (selected.length >= 3) break;
  }

  if (idList.length > 3) hadInvalid = true;

  if (requiresApparel && selected.length > 0) {
    const apparel = selected.filter((product) => isApparelCategory(product.category));
    const complementary = selected.filter((product) => !isApparelCategory(product.category));

    if (apparel.length === 0) {
      hadInvalid = true;
    } else {
      selected.splice(0, selected.length, ...apparel, ...complementary);
    }
  }

  return { products: selected, hadInvalid };
}

function toProductCard(product) {
  return {
    id: product.id,
    title: product.title,
    priceIdr: Number(product.priceIdr),
    imageUrl: product.imageUrl,
    category: product.category,
    size: product.size,
    conditionRating: product.conditionRating,
  };
}

function buildFallbackStylistReply({ products = [], signals = {} } = {}) {
  if (products.length === 0) {
    const budgetText = signals.budget ? ` di bawah ${formatIdr(signals.budget)}` : '';
    const categoryText = signals.categories.length > 0
      ? ` untuk kategori ${signals.categories.join('/')}`
      : '';
    const itemLabel = signals.requiresApparel ? 'pakaian' : 'item';
    return `Aku belum menemukan ${itemLabel}${budgetText}${categoryText} yang benar-benar cocok. Mau aku bantu longgarkan budget, kategori, atau ukurannya?`;
  }

  const names = products.map((product) => `'${product.title}'`).join(', ');
  const reasons = [];

  if (signals.occasion) reasons.push(`untuk suasana ${OCCASION_LABELS[signals.occasion]}`);
  if (signals.budget) reasons.push(`masih di bawah ${formatIdr(signals.budget)}`);

  const first = products[0];
  if (Array.isArray(first.styleTags) && first.styleTags.length > 0) {
    reasons.push(`punya karakter ${first.styleTags.slice(0, 2).join(' dan ')}`);
  }

  const reasonText = reasons.length > 0 ? ` Pilihannya ${reasons.join(', ')}.` : '';
  return `Untuk gaya yang kamu cari, aku sarankan ${names}.${reasonText} Padukan dengan item netral agar siluetnya tetap seimbang.`;
}

module.exports = {
  FALLBACK_STYLIST_REPLY,
  buildCatalogDigest,
  buildFallbackStylistReply,
  buildFocusDigest,
  detectOutOfScope,
  extractStylistSignals,
  formatIdr,
  isApparelCategory,
  isComplementaryCategory,
  parseBudget,
  parseSize,
  resolveExcludedIds,
  selectFocusCandidates,
  toProductCard,
  validateRecommendations,
};
