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

  // Budget is a preference, not a hard cut-off. Items above budget stay visible
  // so the stylist can offer a close alternative instead of silently dropping them.
  if (signals.budget != null && price > 0) {
    if (price <= signals.budget) {
      score += 5;
    } else {
      const overshoot = price / signals.budget - 1;
      score -= Math.min(12, Math.ceil(overshoot * 4));
    }
  }

  return score;
}

function selectFocusCandidates(products = [], signals, limit = 16, excludeIds = new Set()) {
  const excluded = excludeIds instanceof Set ? excludeIds : new Set(excludeIds || []);
  const scored = products
    .filter((product) => !excluded.has(product.id))
    .map((product) => ({ product, score: scoreProduct(product, signals) }));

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

function buildCatalogSummary(products = []) {
  if (products.length === 0) return '(katalog sedang kosong)';

  const categoryCounts = new Map();
  const tagCounts = new Map();
  const prices = [];

  for (const product of products) {
    categoryCounts.set(product.category, (categoryCounts.get(product.category) || 0) + 1);
    prices.push(Number(product.priceIdr) || 0);
    for (const tag of Array.isArray(product.styleTags) ? product.styleTags : []) {
      const key = String(tag).trim();
      if (key) tagCounts.set(key, (tagCounts.get(key) || 0) + 1);
    }
  }

  prices.sort((a, b) => a - b);
  const cheapest = prices[0];
  const median = prices[Math.floor(prices.length / 2)];
  const priciest = prices[prices.length - 1];

  const categories = [...categoryCounts.entries()]
    .sort((a, b) => b[1] - a[1])
    .map(([category, count]) => `${category} ${count}`)
    .join(', ');
  const topTags = [...tagCounts.entries()]
    .sort((a, b) => b[1] - a[1])
    .slice(0, 12)
    .map(([tag]) => tag)
    .join(', ');

  return [
    `Total item tersedia: ${products.length}`,
    `Sebaran kategori: ${categories}`,
    `Rentang harga: ${formatIdr(cheapest)} - ${formatIdr(priciest)} (median ${formatIdr(median)})`,
    `Tag gaya terbanyak: ${topTags}`,
  ].join('\n');
}

const KNOWN_STYLING_WORDS =
  /\b(outfit|style|styling|baju|kaos|kemeja|celana|sepatu|tas|jaket|outerwear|dress|gaun|aksesori|budget|ukuran|size|warna|kuliah|kantor|kerja|pesta|malam|santai|formal|vintage|archive|trend|tren|casual|rapi)\b/i;

/**
 * Detects random keyboard-mashing input so the stylist can ask for a clearer
 * message instead of inventing a recommendation out of noise.
 */
function looksLikeGibberish(message = '') {
  const text = normalizeText(message).replace(/[^a-z\s]/g, ' ').replace(/\s+/g, ' ').trim();
  if (text.length < 4) return false;
  if (KNOWN_STYLING_WORDS.test(text)) return false;

  const letters = text.replace(/\s/g, '');
  if (letters.length < 5) return false;

  const vowels = (letters.match(/[aeiou]/g) || []).length;
  const vowelRatio = vowels / letters.length;
  const longestConsonantRun = letters
    .split(/[aeiou]+/)
    .reduce((longest, part) => Math.max(longest, part.length), 0);

  return longestConsonantRun >= 5 || (vowelRatio < 0.2 && longestConsonantRun >= 4);
}

/**
 * Keeps the model's prose and only trims what cannot be trusted (unknown IDs,
 * duplicates, excluded items, overflow). Never discards the whole reply.
 */
function repairRecommendations(ids, products, options = {}) {
  const { excludeIds = new Set(), max = 3 } = options;
  const excluded = excludeIds instanceof Set ? excludeIds : new Set(excludeIds || []);
  const productsById = new Map(products.map((product) => [product.id, product]));
  const idList = Array.isArray(ids) ? ids : [];
  const selected = [];
  const seen = new Set();
  let droppedCount = 0;

  for (const id of idList) {
    if (typeof id !== 'string' || excluded.has(id) || !productsById.has(id) || seen.has(id)) {
      droppedCount += 1;
      continue;
    }
    seen.add(id);
    selected.push(productsById.get(id));
  }

  if (selected.length > max) {
    droppedCount += selected.length - max;
    selected.length = max;
  }

  return { products: selected, droppedCount };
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

const AI_FALLBACK_MESSAGES = {
  quota: 'Stylist AI sedang mencapai batas kuota. Coba lagi beberapa menit lagi, ya.',
  auth: 'Stylist AI sedang tidak tersedia karena kunci API belum valid. Coba lagi nanti.',
  timeout: 'Stylist AI terlalu lama merespons. Coba kirim ulang pertanyaanmu.',
  parse: 'Stylist AI memberi jawaban yang tidak bisa dibaca. Coba tanya dengan kalimat lain.',
  offline: 'Stylist AI sedang offline. Coba lagi saat koneksi stabil.',
  unknown: 'Stylist AI sedang tidak bisa diakses. Coba lagi sebentar.',
};

function buildOfflineFallbackReply(reason) {
  return AI_FALLBACK_MESSAGES[reason] || AI_FALLBACK_MESSAGES.unknown;
}

module.exports = {
  AI_FALLBACK_MESSAGES,
  FALLBACK_STYLIST_REPLY,
  buildCatalogDigest,
  buildCatalogSummary,
  buildFocusDigest,
  buildOfflineFallbackReply,
  detectOutOfScope,
  extractStylistSignals,
  formatIdr,
  isApparelCategory,
  isComplementaryCategory,
  looksLikeGibberish,
  parseBudget,
  parseSize,
  repairRecommendations,
  resolveExcludedIds,
  selectFocusCandidates,
  toProductCard,
};
