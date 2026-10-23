const { PrismaClient } = require('@prisma/client');
const bcrypt = require('bcrypt');
const crypto = require('crypto');
const { calculateBlockHash, createGenesisBlockData } = require('../src/utils/blockchain.util');
const { normalizeSizeForCategory } = require('../src/constants/productSizes');
const { vestiaireCatalog } = require('./data/vestiaireCatalog');

let seedImageMap = {};
try {
  seedImageMap = require('./data/seedImageMap.json');
} catch (error) {
  if (error.code !== 'MODULE_NOT_FOUND') {
    throw error;
  }
}

const prisma = new PrismaClient();

const USD_TO_IDR = 15625;
const VESTIAIRE_CONDITIONS = ['Mint 99%', 'Used - Very Good', 'Used - Good', 'Like New'];

function resolveSeedImage(file) {
  return seedImageMap[file] || `/uploads/vestiaire/${file}`;
}

function toTitleCase(value) {
  return value
    .split(' ')
    .map((word) => (word.length > 1 ? word.charAt(0).toUpperCase() + word.slice(1).toLowerCase() : word))
    .join(' ');
}

function categorizeVestiaireProduct(name) {
  const normalized = name.toLowerCase();
  if (/(trainers|sneakers|boots|shoes)/.test(normalized)) return 'Footwear';
  if (/(handbag|crossbody bag|mini bag|clutch|\bbag\b)/.test(normalized)) return 'Bags';
  if (/(earrings|scarf|necklace|bracelet|\bring\b)/.test(normalized)) return 'Accessories';
  if (/(dress|skirt)/.test(normalized)) return 'Dresses';
  if (/(trousers|jeans|leggings|pants)/.test(normalized)) return 'Pants';
  if (/(coat|jacket|blazer|trench|suit)/.test(normalized)) return 'Outerwear';
  return 'Tops';
}

function buildVestiaireProducts(sellers) {
  return vestiaireCatalog.map((item, index) => {
    const brand = toTitleCase(item.brand);
    const category = categorizeVestiaireProduct(item.name);
    const conditionRating = VESTIAIRE_CONDITIONS[index % VESTIAIRE_CONDITIONS.length];
    const isJakartaSeller = index % 2 === 0;
    const size = normalizeSizeForCategory(item.size, category);
    const imagePath = resolveSeedImage(item.file);

    return {
      title: `${item.color} ${brand} ${item.name}`,
      description: `${item.color} ${item.name.toLowerCase()} by ${brand}. ${conditionRating} condition, size ${size}. Curated vintage piece sourced from our international archive partner.`,
      category,
      size,
      conditionRating,
      priceIdr: Math.round((item.priceUsd * USD_TO_IDR) / 1000) * 1000,
      imageUrl: imagePath,
      imageUrls: [imagePath],
      styleTags: [brand, 'Vintage', item.color, category],
      isTimedDrop: false,
      dropTimeUtc: null,
      latitude: isJakartaSeller ? -6.2432 : 51.5074,
      longitude: isJakartaSeller ? 106.7978 : -0.1278,
      sellerId: isJakartaSeller ? sellers.seller1.id : sellers.curatorLondon.id,
    };
  });
}

async function main() {
  console.log('🌱 Starting idempotent database seed for Hearts Collective...');

  // 1. Clean existing records in safe foreign-key order
  console.log('🧹 Cleaning existing records...');
  await prisma.otpCode.deleteMany();
  await prisma.pamFeedback.deleteMany();
  await prisma.blockchainLedger.deleteMany();
  await prisma.walletTransaction.deleteMany();
  await prisma.order.deleteMany();
  await prisma.auctionBid.deleteMany();
  await prisma.auction.deleteMany();
  await prisma.product.deleteMany();
  await prisma.gameReward.deleteMany();
  await prisma.gameSession.deleteMany();
  await prisma.userSession.deleteMany();
  await prisma.user.deleteMany();

  // 2. Hash default password ("password123")
  const safeCodSpots = [
    { name: 'Titik Temu Malioboro', address: 'Jl. Malioboro, Suryatmajan, Danurejan, Kota Yogyakarta', mapsUrl: 'https://maps.google.com/?q=-7.7928,110.3655', latitude: -7.7928, longitude: 110.3655, city: 'Yogyakarta', openingHours: 'Setiap hari 08:00-22:00', notes: 'Area publik ramai dan mudah dijangkau' },
    { name: 'Stasiun Yogyakarta (Tugu)', address: 'Jl. Pasar Kembang, Sosromenduran, Gedong Tengen, Kota Yogyakarta', mapsUrl: 'https://maps.google.com/?q=-7.7892,110.3638', latitude: -7.7892, longitude: 110.3638, city: 'Yogyakarta', openingHours: 'Setiap hari 06:00-22:00', notes: 'Titik temu area publik stasiun' },
    { name: 'Pakuwon Mall Jogja', address: 'Jl. Ring Road Utara, Kaliwaru, Condongcatur, Kabupaten Sleman', mapsUrl: 'https://maps.google.com/?q=-7.7585,110.3995', latitude: -7.7585, longitude: 110.3995, city: 'Sleman', openingHours: 'Setiap hari 10:00-22:00', notes: 'Temui di area lobby utama' },
  ];
  for (const spot of safeCodSpots) {
    await prisma.safeCodSpot.upsert({ where: { id: `00000000-0000-4000-8000-${String(safeCodSpots.indexOf(spot) + 1).padStart(12, '0')}` }, create: { ...spot, id: `00000000-0000-4000-8000-${String(safeCodSpots.indexOf(spot) + 1).padStart(12, '0')}` }, update: spot });
  }

  // 2. Hash default password ("password123")
  const passwordHash = await bcrypt.hash('password123', 10);
  const initialBalance = 2500000.00;

  // 3. Seed 3 Users
  console.log('👤 Seeding 3 demo user accounts...');
  const seller1 = await prisma.user.create({
    data: {
      fullName: 'Archie Vintage Curator',
      username: 'archie_vintage',
      email: 'seller1@hearts.id',
      phone: '+6281234567890',
      isKycVerified: true,
      passwordHash,
      avatarUrl: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=400',
      walletBalance: initialBalance,
      biometricEnabled: false,
      latitude: -6.2432,
      longitude: 106.7978,
      walletTransactions: {
        create: {
          type: 'TOPUP',
          amountIdr: initialBalance,
          balanceAfter: initialBalance,
          description: 'Initial demo balance top-up',
        },
      },
    },
  });

  const buyer1 = await prisma.user.create({
    data: {
      fullName: 'Santosa Adhi Nugroho',
      username: 'santosa_thrift',
      email: 'buyer1@hearts.id',
      phone: '+6281987654321',
      isKycVerified: false,
      passwordHash,
      avatarUrl: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=400',
      walletBalance: initialBalance,
      biometricEnabled: true,
      latitude: -6.3731,
      longitude: 106.8346,
      walletTransactions: {
        create: {
          type: 'TOPUP',
          amountIdr: initialBalance,
          balanceAfter: initialBalance,
          description: 'Initial demo balance top-up',
        },
      },
    },
  });

  const curatorLondon = await prisma.user.create({
    data: {
      fullName: 'Camden Archive London',
      username: 'camden_archive',
      email: 'curator.london@hearts.id',
      phone: '+447911123456',
      isKycVerified: true,
      passwordHash,
      avatarUrl: 'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=400',
      walletBalance: initialBalance,
      biometricEnabled: false,
      latitude: 51.5074,
      longitude: -0.1278,
      walletTransactions: {
        create: {
          type: 'TOPUP',
          amountIdr: initialBalance,
          balanceAfter: initialBalance,
          description: 'Initial demo balance top-up',
        },
      },
    },
  });

  const adminUser = await prisma.user.create({
    data: {
      fullName: 'Hearts Collective Admin',
      username: 'hearts_admin',
      email: 'admin@hearts.id',
      phone: '+6281100000000',
      isKycVerified: true,
      passwordHash,
      avatarUrl: 'https://images.unsplash.com/photo-1472099645785-5658abf4ff4e?w=400',
      walletBalance: 0.00,
      biometricEnabled: false,
      role: 'ADMIN',
      latitude: -6.2088,
      longitude: 106.8456,
    },
  });

  console.log(`✅ Created users: ${seller1.username}, ${buyer1.username}, ${curatorLondon.username}, ${adminUser.username}`);

  // 4. Seed Regular Products (AVAILABLE) with Genesis Block #0
  const vestiaireProductsData = buildVestiaireProducts({ seller1, curatorLondon });
  console.log(`👕 Seeding ${5 + vestiaireProductsData.length} regular products with Genesis Block #0...`);
  const regularProductsData = [
    {
      title: 'Vintage 1996 Nirvana In Utero Tour Tee',
      description: 'Authentic 1996 winter tour merchandise. Single stitch hem, beautifully aged charcoal fade with minor authentic collar fraying.',
      category: 'Tops',
      size: 'L',
      conditionRating: 'Used - Very Good',
      priceIdr: 1250000.00,
      imageUrl: 'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=800',
      styleTags: ['Vintage', 'Band Tee', 'Grunge', '90s'],
      isTimedDrop: false,
      dropTimeUtc: null,
      latitude: -6.2432,
      longitude: 106.7978,
      sellerId: seller1.id,
    },
    {
      title: 'Archival Maison Margiela Artisanal Denim Jacket',
      description: 'Deconstructed collar with signature four white stitches at back neck. Heavy raw Japanese selvedge denim.',
      category: 'Outerwear',
      size: 'M',
      conditionRating: 'Mint 99%',
      priceIdr: 3850000.00,
      imageUrl: 'https://images.unsplash.com/photo-1576995853123-5a10305d93c0?w=800',
      styleTags: ['Archive', 'High Fashion', 'Denim', 'Parisian'],
      isTimedDrop: false,
      dropTimeUtc: null,
      latitude: 51.5074,
      longitude: -0.1278,
      sellerId: curatorLondon.id,
    },
    {
      title: 'Carhartt Double Knee Work Pants Brown Fade',
      description: 'Original heavyweight duck canvas with iconic workwear rivets. Natural distressed patina throughout.',
      category: 'Pants',
      size: 'XL',
      conditionRating: 'Distressed Authentic',
      priceIdr: 850000.00,
      imageUrl: 'https://images.unsplash.com/photo-1624378439575-d8705ad7ae80?w=800',
      styleTags: ['Workwear', 'Streetwear', 'Baggy', 'Skate'],
      isTimedDrop: false,
      dropTimeUtc: null,
      latitude: -6.2432,
      longitude: 106.7978,
      sellerId: seller1.id,
    },
    {
      title: 'Raf Simons x Adidas Ozweego 2 Chalk White',
      description: 'Early collaboration silhouette with translucent silicone bubble inserts and metallic accent pods.',
      category: 'Footwear',
      size: 'M',
      conditionRating: 'Like New',
      priceIdr: 2400000.00,
      imageUrl: 'https://images.unsplash.com/photo-1595950653106-6c9ebd614d3a?w=800',
      styleTags: ['Dad Shoes', 'Chunky', 'Sneakerhead', 'Collab'],
      isTimedDrop: false,
      dropTimeUtc: null,
      latitude: 51.5074,
      longitude: -0.1278,
      sellerId: curatorLondon.id,
    },
    {
      title: '1980s Issey Miyake Plantation Kimono Coat',
      description: 'Ultra-rare archival structured drape coat from early Plantation line. Raw woven linen and textured cotton blend.',
      category: 'Archive',
      size: 'S',
      conditionRating: 'Museum Grade',
      priceIdr: 4950000.00,
      imageUrl: 'https://images.unsplash.com/photo-1544441893-675973e31985?w=800',
      styleTags: ['Archive', 'Japanese Design', 'Avant-Garde', 'Silk'],
      isTimedDrop: false,
      dropTimeUtc: null,
      latitude: 51.5074,
      longitude: -0.1278,
      sellerId: curatorLondon.id,
    },
    {
      title: 'Woolrich Wool Blend Overcoat Black',
      description: 'Classic heavy wool blend overcoat in jet black. Structured shoulders with clean lapels and a relaxed straight silhouette. Ideal for layering in transitional weather.',
      category: 'Outerwear',
      size: 'M',
      conditionRating: 'Used - Very Good',
      priceIdr: 1850000.00,
      imageUrl: resolveSeedImage('black-wool-woolrich-coat-72628941-1_2.jpg'),
      imageUrls: [resolveSeedImage('black-wool-woolrich-coat-72628941-1_2.jpg')],
      styleTags: ['Wool', 'Overcoat', 'Minimalist', 'Winter'],
      isTimedDrop: false,
      dropTimeUtc: null,
      latitude: -6.2432,
      longitude: 106.7978,
      sellerId: seller1.id,
    },
    ...vestiaireProductsData,
  ];

  for (const item of regularProductsData) {
    const product = await prisma.product.create({
      data: {
        ...item,
        size: normalizeSizeForCategory(item.size, item.category),
        status: 'AVAILABLE',
      },
    });

    const genesisBlock = createGenesisBlockData({
      productId: product.id,
      sellerId: product.sellerId,
      priceIdr: product.priceIdr,
      conditionSnapshot: product.conditionRating,
    });

    await prisma.blockchainLedger.create({
      data: genesisBlock,
    });
  }

  // 5. Seed 2 Timed Vintage Drop Products
  console.log('⏰ Seeding 2 Timed Vintage Drop products...');

  // Drop 1: 15 minutes into the future (Locked for demo countdown in 4 timezones)
  const dropFutureTime = new Date(Date.now() + 15 * 60 * 1000);
  const drop1 = await prisma.product.create({
    data: {
      title: 'Helmut Lang 1999 Astro Biker Jacket (Exclusive Drop)',
      description: 'The definitive grail of 90s minimalism. Features collar strap with bonded wire reinforcement and internal bondage backpack straps.',
      category: 'Archive',
      size: normalizeSizeForCategory('M', 'Archive'),
      conditionRating: 'Mint 99%',
      priceIdr: 6200000.00,
      imageUrl: 'https://images.unsplash.com/photo-1551028719-00167b16eac5?w=800',
      styleTags: ['Helmut Lang', 'Archive', 'Minimalism', 'Holy Grail'],
      isTimedDrop: true,
      dropTimeUtc: dropFutureTime,
      latitude: 51.5074,
      longitude: -0.1278,
      status: 'AVAILABLE',
      sellerId: curatorLondon.id,
    },
  });

  await prisma.blockchainLedger.create({
    data: createGenesisBlockData({
      productId: drop1.id,
      sellerId: drop1.sellerId,
      priceIdr: drop1.priceIdr,
      conditionSnapshot: drop1.conditionRating,
    }),
  });

  // Drop 2: 10 minutes in the past (Unlocked & ready for instant checkout demo)
  const dropPastTime = new Date(Date.now() - 10 * 60 * 1000);
  const drop2 = await prisma.product.create({
    data: {
      title: 'Vintage Stussy 1989 Crown Logo Hoodie',
      description: 'Original late 80s Laguna Beach heavyweight cotton weave. Intact drawstrings and flawless puff-print graphic.',
      category: 'Tops',
      size: normalizeSizeForCategory('L', 'Tops'),
      conditionRating: 'Used - Very Good',
      priceIdr: 1100000.00,
      imageUrl: 'https://images.unsplash.com/photo-1556905055-8f358a7a47b2?w=800',
      styleTags: ['Stussy', 'Vintage', 'Old Skool', 'Streetwear'],
      isTimedDrop: true,
      dropTimeUtc: dropPastTime,
      latitude: -6.2432,
      longitude: 106.7978,
      status: 'AVAILABLE',
      sellerId: seller1.id,
    },
  });

  await prisma.blockchainLedger.create({
    data: createGenesisBlockData({
      productId: drop2.id,
      sellerId: drop2.sellerId,
      priceIdr: drop2.priceIdr,
      conditionSnapshot: drop2.conditionRating,
    }),
  });

  // 5b. Seed 2 Auctions (1 live with a bid, 1 scheduled for later)
  console.log('Seeding 2 auction sessions...');

  const activeAuction = await prisma.auction.create({
    data: {
      productId: drop2.id,
      requestedById: drop2.sellerId,
      proposedStartPrice: 900000.00,
      startingPriceIdr: 900000.00,
      bidIncrementIdr: 50000.00,
      startsAtUtc: new Date(Date.now() - 10 * 60 * 1000),
      endsAtUtc: new Date(Date.now() + 30 * 60 * 1000),
      status: 'ACTIVE',
      currentBidIdr: 1050000.00,
      currentBidderId: buyer1.id,
    },
  });

  await prisma.auctionBid.create({
    data: {
      auctionId: activeAuction.id,
      bidderId: buyer1.id,
      amountIdr: 1050000.00,
      isWinning: true,
    },
  });

  await prisma.auction.create({
    data: {
      productId: drop1.id,
      requestedById: drop1.sellerId,
      proposedStartPrice: 5200000.00,
      startingPriceIdr: 5500000.00,
      bidIncrementIdr: 100000.00,
      startsAtUtc: new Date(Date.now() + 15 * 60 * 1000),
      endsAtUtc: new Date(Date.now() + 45 * 60 * 1000),
      status: 'SCHEDULED',
    },
  });

  // 6. Seed 1 Multi-Block / Relisted Product (Block #0 -> Block #1 -> One-Click Relist by buyer1)
  console.log('🔄 Seeding 1 Multi-Block Relisted product (Genesis -> Sold -> Relisted)...');
  const relistProduct = await prisma.product.create({
    data: {
      title: 'Vintage 1994 Pink Floyd The Division Bell Tee',
      description: 'Original 1994 tour tee purchased from Archie Vintage and now relisted through Hearts Collective One-Click Relist.',
      category: 'Tops',
      size: normalizeSizeForCategory('L', 'Tops'),
      conditionRating: 'Used - Very Good',
      priceIdr: 1050000.00, // New relisted price
      imageUrl: 'https://images.unsplash.com/photo-1503342217505-b0a15ec3261c?w=800',
      styleTags: ['Pink Floyd', 'Band Tee', 'Relisted', 'Rock'],
      isTimedDrop: false,
      dropTimeUtc: null,
      latitude: -6.3731,
      longitude: 106.8346,
      status: 'AVAILABLE',
      sellerId: buyer1.id, // Current seller is buyer1 after One-Click Relist
    },
  });

  // Genesis Block #0 (seller1 listed it initially at 950000.00)
  const block0Time = new Date(Date.now() - 2 * 3600 * 1000); // 2 hours ago
  const block0Hash = calculateBlockHash({
    blockIndex: 0,
    timestampIso: block0Time.toISOString(),
    productId: relistProduct.id,
    sellerId: seller1.id,
    buyerId: null,
    priceIdr: 950000.00,
    conditionSnapshot: 'Used - Good',
    previousHash: '0'.repeat(64),
  });

  await prisma.blockchainLedger.create({
    data: {
      productId: relistProduct.id,
      blockIndex: 0,
      timestamp: block0Time,
      sellerId: seller1.id,
      buyerId: null,
      priceIdr: 950000.00,
      conditionSnapshot: 'Used - Good',
      previousHash: '0'.repeat(64),
      currentHash: block0Hash,
    },
  });

  // Completed Order simulating the purchase of this product by buyer1 from seller1
  const completedOrderTime = new Date(Date.now() - 1 * 3600 * 1000); // 1 hour ago
  const order = await prisma.order.create({
    data: {
      productId: relistProduct.id,
      buyerId: buyer1.id,
      sellerId: seller1.id,
      amountIdr: 950000.00,
      discountIdr: 0.00,
      netPaidIdr: 950000.00,
      currencyUsed: 'IDR',
      status: 'COMPLETED',
      createdAt: new Date(Date.now() - 1.5 * 3600 * 1000),
      completedAt: completedOrderTime,
    },
  });

  // Block #1 (Ownership transfer block from seller1 to buyer1 upon Order COMPLETED)
  const block1Time = completedOrderTime;
  const block1Hash = calculateBlockHash({
    blockIndex: 1,
    timestampIso: block1Time.toISOString(),
    productId: relistProduct.id,
    sellerId: seller1.id,
    buyerId: buyer1.id,
    priceIdr: 950000.00,
    conditionSnapshot: 'Used - Good',
    previousHash: block0Hash,
  });

  await prisma.blockchainLedger.create({
    data: {
      productId: relistProduct.id,
      blockIndex: 1,
      timestamp: block1Time,
      sellerId: seller1.id,
      buyerId: buyer1.id,
      priceIdr: 950000.00,
      conditionSnapshot: 'Used - Good',
      previousHash: block0Hash,
      currentHash: block1Hash,
    },
  });

  // 7. Seed 2 Initial PAM Feedbacks
  console.log('📝 Seeding 2 initial PAM Feedbacks...');
  await prisma.pamFeedback.createMany({
    data: [
      {
        clientId: 'c0000001-0000-0000-0000-000000000001',
        userId: buyer1.id,
        studentName: 'Santosa Adhi Nugroho',
        studentNim: '123210088',
        impressionText: 'Materi perkuliahan Pemrograman Aplikasi Mobile sangat relevan dengan industri nyata. Pengalaman membangun arsitektur C2C marketplace dengan offline-first SQLite/Hive dan enkripsi kriptografi sangat menantang dan memuaskan.',
        suggestionText: 'Diharapkan penambahan sesi workshop mendalam mengenai optimasi performa widget rendering dan integrasi state management berskala besar.',
        rating: 5,
        updatedAt: new Date(),
      },
      {
        clientId: 'c0000002-0000-0000-0000-000000000002',
        userId: seller1.id,
        studentName: 'Archie Pradipta',
        studentNim: '123210099',
        impressionText: 'Dosen pengampu sangat suportif dalam membimbing implementasi fitur mutakhir seperti sensor hardware accelerometer, gyroscope, serta integrasi Gemini AI pada aplikasi mobile.',
        suggestionText: 'Waktu pengerjaan proyek akhir dapat diperpanjang beberapa hari agar pengujian end-to-end multi-device lebih komprehensif.',
        rating: 5,
        updatedAt: new Date(),
      },
    ],
  });

  console.log('✨ Database seeding completed successfully!');
}

main()
  .catch((e) => {
    console.error('❌ Seeding failed:', e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
