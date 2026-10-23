/**
 * Price estimator evaluation.
 *
 * Hold-out protocol: 20% of the catalog is removed from the comparable pool, so
 * the estimator can never peek at the price it is trying to predict. Every
 * baseline is scored on exactly the same split.
 *
 * Run: node scripts/evaluation/eval-pricing.js
 */

const prisma = require('../../src/config/prisma');
const { buildBaselineEstimate, buildPriceEstimate } = require('../../src/services/pricing.service');

const TEST_RATIO = 0.2;
const MIN_POOL = 20;

function assert(condition, message) {
  if (!condition) {
    console.error(`[FAIL] ${message}`);
    process.exitCode = 1;
    return false;
  }
  return true;
}

function splitDeterministic(items, ratio) {
  const ordered = [...items].sort((a, b) => a.id.localeCompare(b.id));
  const size = Math.max(1, Math.round(ordered.length * ratio));
  return { test: ordered.slice(0, size), train: ordered.slice(size) };
}

function score(estimates) {
  const errors = estimates.map((entry) => Math.abs(entry.estimate - entry.actual));
  const percentage = estimates.map((entry) => Math.abs(entry.estimate - entry.actual) / entry.actual);
  const sorted = [...errors].sort((a, b) => a - b);
  const mean = (values) => values.reduce((sum, value) => sum + value, 0) / values.length;

  return {
    n: estimates.length,
    mae: mean(errors),
    mape: mean(percentage) * 100,
    medianAe: sorted[Math.floor(sorted.length / 2)],
    worst: estimates.reduce((worst, entry) => {
      const error = Math.abs(entry.estimate - entry.actual);
      return !worst || error > worst.error ? { ...entry, error } : worst;
    }, null),
  };
}

function formatIdr(value) {
  return `Rp${Math.round(value).toLocaleString('id-ID')}`;
}

function printTable(rows) {
  const header = ['Method', 'N', 'MAE', 'MAPE', 'Median AE'];
  const widths = [22, 4, 16, 8, 14];
  const line = (cells) => cells.map((cell, index) => String(cell).padEnd(widths[index])).join('  ');

  console.log(line(header));
  console.log(widths.map((width) => '-'.repeat(width)).join('  '));
  for (const row of rows) {
    console.log(
      line([
        row.name,
        row.n,
        formatIdr(row.mae),
        `${row.mape.toFixed(1)}%`,
        formatIdr(row.medianAe),
      ])
    );
  }
}

async function run() {
  const catalog = await prisma.product.findMany({
    where: { status: 'AVAILABLE' },
    select: {
      id: true,
      title: true,
      category: true,
      size: true,
      conditionRating: true,
      priceIdr: true,
      styleTags: true,
    },
  });

  if (!assert(catalog.length >= MIN_POOL, `Catalog too small for a hold-out split (${catalog.length} items)`)) {
    return;
  }

  const { test, train } = splitDeterministic(catalog, TEST_RATIO);
  console.log(`Catalog: ${catalog.length} | train: ${train.length} | test: ${test.length}\n`);

  // k is a design constant (odd, ~10% of the catalog) so that the comparable
  // median is stable. The sweep at the bottom is reported for transparency only;
  // it was not used to pick the constant.
  const strategies = [
    { name: 'Global median', build: (target, pool) => buildBaselineEstimate(target, pool, 'global') },
    { name: 'Category median', build: (target, pool) => buildBaselineEstimate(target, pool, 'category') },
    { name: 'Category+condition', build: (target, pool) => buildBaselineEstimate(target, pool, 'category+condition') },
    { name: 'Comparables (ours)', build: (target, pool) => buildPriceEstimate(target, pool).estimateIdr },
  ];

  const rows = [];
  let ours = null;

  for (const strategy of strategies) {
    const estimates = [];
    for (const target of test) {
      const estimate = strategy.build(target, train);
      if (estimate === null || !Number.isFinite(estimate) || estimate <= 0) continue;
      estimates.push({ estimate, actual: Number(target.priceIdr), title: target.title });
    }

    if (estimates.length === 0) {
      console.log(`${strategy.name}: no usable estimates`);
      continue;
    }

    const result = score(estimates);
    const row = { name: strategy.name, ...result };
    rows.push(row);
    if (strategy.name === 'Comparables (ours)') ours = row;
  }

  printTable(rows);

  console.log('\nNeighbour sensitivity (post hoc, not used for selection):');
  for (const neighbours of [3, 5, 9, 15, 25]) {
    const estimates = [];
    for (const target of test) {
      const estimate = buildPriceEstimate(target, train, { neighbours }).estimateIdr;
      if (estimate === null || !Number.isFinite(estimate) || estimate <= 0) continue;
      estimates.push({ estimate, actual: Number(target.priceIdr), title: target.title });
    }
    const result = score(estimates);
    console.log(
      `  k=${String(neighbours).padStart(2)}  MAE ${formatIdr(result.mae)}  MAPE ${result.mape.toFixed(0)}%  medianAE ${formatIdr(result.medianAe)}`
    );
  }

  if (ours) {
    const baseline = rows.find((row) => row.name === 'Category median');
    console.log(`\nWorst comparable miss: ${ours.worst.title} -> ${formatIdr(ours.worst.estimate)} vs ${formatIdr(ours.worst.actual)}`);
    if (baseline) {
      const improvement = ((baseline.mae - ours.mae) / baseline.mae) * 100;
      console.log(
        improvement > 0
          ? `Comparables beat the category baseline by ${improvement.toFixed(1)}% on MAE.`
          : `Comparables are ${Math.abs(improvement).toFixed(1)}% WORSE than the category baseline on MAE.`
      );
    }
    assert(ours.n === test.length, 'Every held-out product received an estimate');
  }

  console.log('\nDone.');
}

run()
  .catch((error) => {
    console.error('Evaluation failed:', error);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
