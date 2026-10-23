/**
 * Comparable-based price estimator.
 *
 * The number is always derived from real catalog prices (median of the most
 * similar items), never invented by the language model. The LLM is only allowed
 * to narrate the result, so a failed AI call can never produce a wrong price.
 */

const ROUNDING_STEP_IDR = 10000;
const DEFAULT_NEIGHBOURS = 9;
const MIN_COMPARABLES = 3;
const MIN_SIMILARITY = 0.5;

// Words that describe the garment but carry no price signal. Kept out of the
// tags derived from a listing title so they do not fake a similarity hit.
const TITLE_STOPWORDS = new Set([
  'vintage', 'archive', 'archival', 'rare', 'collector', 'limited', 'edition',
  'drop', 'item', 'preloved', 'pre-owned', 'second', 'size', 'with', 'without',
  'jacket', 'coat', 'shirt', 'tee', 'trousers', 'pants', 'dress', 'bag', 'boots',
  'sneakers', 'hoodie', 'sweater', 'blazer', 'skirt', 'cardigan', 'vest',
  'black', 'white', 'green', 'blue', 'red', 'grey', 'gray', 'brown', 'pink',
  'beige', 'navy', 'purple', 'yellow', 'orange', 'silver', 'gold',
  'leather', 'wool', 'silk', 'denim', 'cotton', 'linen', 'cashmere', 'suede',
  'oversized', 'logo', 'print', 'embroidered', 'mint', 'excellent', 'good',
  'this', 'that', 'from', 'into', 'over', 'under', 'style', 'fashion',
]);

function toPrice(value) {
  return Number(value) || 0;
}

function median(values) {
  if (values.length === 0) return null;
  const sorted = [...values].sort((a, b) => a - b);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 === 0
    ? (sorted[middle - 1] + sorted[middle]) / 2
    : sorted[middle];
}

function percentile(sortedValues, ratio) {
  if (sortedValues.length === 0) return null;
  const index = (sortedValues.length - 1) * ratio;
  const lower = Math.floor(index);
  const upper = Math.ceil(index);
  if (lower === upper) return sortedValues[lower];
  return sortedValues[lower] + (sortedValues[upper] - sortedValues[lower]) * (index - lower);
}

function roundPrice(value) {
  return Math.round(value / ROUNDING_STEP_IDR) * ROUNDING_STEP_IDR;
}

function normalizeValue(value) {
  return String(value || '').trim().toLowerCase();
}

function normalizeTags(product) {
  return new Set(
    (Array.isArray(product.styleTags) ? product.styleTags : [])
      .map((tag) => normalizeValue(tag))
      .filter(Boolean)
  );
}

/**
 * Tags such as "Vintage" or "Black" appear on a large share of the catalog and
 * would match everything. Weight each tag by inverse document frequency so rare
 * tags (brands, archive labels) dominate the similarity score.
 */
function buildTagIndex(catalog = []) {
  const documentFrequency = new Map();
  for (const product of catalog) {
    for (const tag of normalizeTags(product)) {
      documentFrequency.set(tag, (documentFrequency.get(tag) || 0) + 1);
    }
  }
  return { documentFrequency, total: catalog.length };
}

function tagWeight(tag, tagIndex) {
  const frequency = tagIndex.documentFrequency.get(tag) || 0;
  return Math.log((tagIndex.total + 1) / (frequency + 1));
}

function scoreComparable(target, candidate, tagIndex) {
  if (!candidate || candidate.id === target.id) return null;
  if (normalizeValue(candidate.category) !== normalizeValue(target.category)) return null;

  const targetTags = normalizeTags(target);
  const candidateTags = normalizeTags(candidate);

  let similarity = 0;
  for (const tag of targetTags) {
    if (candidateTags.has(tag)) similarity += tagWeight(tag, tagIndex);
  }

  if (normalizeValue(candidate.conditionRating) === normalizeValue(target.conditionRating)) {
    similarity += 0.4;
  }
  if (normalizeValue(candidate.size) === normalizeValue(target.size)) {
    similarity += 0.2;
  }

  return similarity;
}

function selectComparables(target, catalog, tagIndex, limit = DEFAULT_NEIGHBOURS) {
  return catalog
    .map((product) => ({ product, similarity: scoreComparable(target, product, tagIndex) }))
    .filter((entry) => entry.similarity !== null && entry.similarity >= MIN_SIMILARITY)
    .sort((a, b) => b.similarity - a.similarity)
    .slice(0, limit);
}

function buildPriceEstimate(target, catalog = [], options = {}) {
  const { neighbours = DEFAULT_NEIGHBOURS } = options;
  const tagIndex = buildTagIndex(catalog);
  const comparables = selectComparables(target, catalog, tagIndex, neighbours);

  const buildComparables = () =>
    comparables.map((entry) => ({
      id: entry.product.id,
      title: entry.product.title,
      priceIdr: toPrice(entry.product.priceIdr),
      conditionRating: entry.product.conditionRating,
      similarity: Number(entry.similarity.toFixed(3)),
    }));

  const sameCategoryPrices = catalog
    .filter(
      (product) =>
        product.id !== target.id &&
        normalizeValue(product.category) === normalizeValue(target.category) &&
        toPrice(product.priceIdr) > 0
    )
    .map((product) => toPrice(product.priceIdr))
    .sort((a, b) => a - b);

  const categoryMedian = sameCategoryPrices.length > 0 ? median(sameCategoryPrices) : null;

  if (comparables.length >= MIN_COMPARABLES) {
    const prices = comparables.map((entry) => toPrice(entry.product.priceIdr)).sort((a, b) => a - b);
    const comparableMedian = median(prices);

    return {
      estimateIdr: Math.round(comparableMedian),
      suggestedPriceIdr: roundPrice(comparableMedian),
      lowIdr: roundPrice(percentile(prices, 0.25)),
      highIdr: roundPrice(percentile(prices, 0.75)),
      method: 'COMPARABLES',
      sampleSize: prices.length,
      comparableMedianIdr: Math.round(comparableMedian),
      categoryMedianIdr: categoryMedian === null ? null : Math.round(categoryMedian),
      comparables: buildComparables(),
    };
  }

  if (categoryMedian !== null) {
    return {
      estimateIdr: Math.round(categoryMedian),
      suggestedPriceIdr: roundPrice(categoryMedian),
      lowIdr: roundPrice(percentile(sameCategoryPrices, 0.25)),
      highIdr: roundPrice(percentile(sameCategoryPrices, 0.75)),
      method: 'CATEGORY_MEDIAN',
      sampleSize: sameCategoryPrices.length,
      comparableMedianIdr: null,
      categoryMedianIdr: Math.round(categoryMedian),
      comparables: buildComparables(),
    };
  }

  const everyPrice = catalog.map((product) => toPrice(product.priceIdr)).filter((price) => price > 0).sort((a, b) => a - b);
  if (everyPrice.length === 0) {
    return {
      estimateIdr: null,
      suggestedPriceIdr: null,
      lowIdr: null,
      highIdr: null,
      method: 'NO_DATA',
      sampleSize: 0,
      comparableMedianIdr: null,
      categoryMedianIdr: null,
      comparables: [],
    };
  }

  const fallbackMedian = median(everyPrice);
  return {
    estimateIdr: Math.round(fallbackMedian),
    suggestedPriceIdr: roundPrice(fallbackMedian),
    lowIdr: roundPrice(percentile(everyPrice, 0.25)),
    highIdr: roundPrice(percentile(everyPrice, 0.75)),
    method: 'GLOBAL_MEDIAN',
    sampleSize: everyPrice.length,
    comparableMedianIdr: null,
    categoryMedianIdr: null,
    comparables: [],
  };
}

/**
 * Turns a free-text listing draft into tags the comparables scorer understands.
 * A seller filling the form only has a title and a brand, so without this the
 * target would score against category alone.
 */
function deriveStyleTags({ title, brand, category }) {
  const tags = [];
  if (brand) tags.push(String(brand).trim());

  const tokens = String(title || '')
    .toLowerCase()
    .split(/[^a-z0-9]+/)
    .filter((token) => token.length >= 4 && !TITLE_STOPWORDS.has(token));
  tags.push(...tokens);

  if (category) tags.push(String(category).trim());

  const unique = new Map();
  for (const tag of tags) {
    const normalized = normalizeValue(tag);
    if (normalized && !unique.has(normalized)) unique.set(normalized, tag.trim());
  }
  return [...unique.values()];
}

/**
 * Baseline estimators, kept here so the evaluation script and the production
 * path share the exact same math.
 */function buildBaselineEstimate(target, catalog, strategy) {
  const usable = catalog.filter((product) => product.id !== target.id && toPrice(product.priceIdr) > 0);

  const matches = strategy === 'category'
    ? usable.filter((product) => normalizeValue(product.category) === normalizeValue(target.category))
    : strategy === 'category+condition'
      ? usable.filter(
          (product) =>
            normalizeValue(product.category) === normalizeValue(target.category) &&
            normalizeValue(product.conditionRating) === normalizeValue(target.conditionRating)
        )
      : usable;

  const pool = matches.length > 0 ? matches : usable;
  if (pool.length === 0) return null;
  return median(pool.map((product) => toPrice(product.priceIdr)));
}

module.exports = {
  buildBaselineEstimate,
  buildPriceEstimate,
  buildTagIndex,
  deriveStyleTags,
  median,
  percentile,
};
