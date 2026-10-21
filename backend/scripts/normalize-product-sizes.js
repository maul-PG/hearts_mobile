const prisma = require('../src/config/prisma');
const {
  normalizeSizeForCategory,
  sizesForCategory,
} = require('../src/constants/productSizes');

async function main() {
  const products = await prisma.product.findMany({
    select: { id: true, title: true, category: true, size: true },
    orderBy: { createdAt: 'asc' },
  });

  const updates = [];
  const skipped = [];

  for (const product of products) {
    const allowedSizes = sizesForCategory(product.category);
    if (allowedSizes.length === 0) {
      skipped.push(product);
      continue;
    }

    const normalizedSize = normalizeSizeForCategory(product.size, product.category);
    if (!allowedSizes.includes(normalizedSize)) {
      skipped.push(product);
      continue;
    }

    if (normalizedSize !== product.size) {
      updates.push({
        id: product.id,
        title: product.title,
        category: product.category,
        from: product.size,
        to: normalizedSize,
      });
    }
  }

  for (const update of updates) {
    await prisma.product.update({
      where: { id: update.id },
      data: { size: update.to },
    });
  }

  console.log(`Scanned ${products.length} products.`);
  console.log(`Updated ${updates.length} products.`);

  const mappingSummary = updates.reduce((summary, update) => {
    const key = `${update.category}: ${update.from} -> ${update.to}`;
    summary[key] = (summary[key] || 0) + 1;
    return summary;
  }, {});

  Object.entries(mappingSummary).forEach(([mapping, count]) => {
    console.log(`  ${mapping} (${count})`);
  });

  if (skipped.length > 0) {
    console.warn(`Skipped ${skipped.length} products with unsupported category or size:`);
    skipped.forEach((product) => {
      console.warn(`  ${product.category} | ${product.size} | ${product.title}`);
    });
  }
}

main()
  .catch((error) => {
    console.error('Size normalization failed:', error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
