import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  console.log('🌱 Mulai seeding database...');

  // Bersihkan data lama (urutan sesuai relasi foreign key)
  await prisma.saran_kesan.deleteMany();
  await prisma.log_ai.deleteMany();
  await prisma.wishlist.deleteMany();
  await prisma.sertifikat.deleteMany();
  await prisma.lelang.deleteMany();
  await prisma.transaksi.deleteMany();
  await prisma.produk.deleteMany();
  await prisma.drop_off_center.deleteMany();
  await prisma.user.deleteMany();

  // ===== USERS =====
  const buyer1 = await prisma.user.create({
    data: {
      nama: 'Budi Santoso',
      email: 'budi@example.com',
      password_hash: 'password123',
      no_telepon: '081234567801',
      role: 'BUYER',
    },
  });

  const buyer2 = await prisma.user.create({
    data: {
      nama: 'Siti Rahayu',
      email: 'siti@example.com',
      password_hash: 'password123',
      no_telepon: '081234567802',
      role: 'BUYER',
    },
  });

  const seller1 = await prisma.user.create({
    data: {
      nama: 'Andi Wijaya',
      email: 'andi@example.com',
      password_hash: 'password123',
      no_telepon: '081234567803',
      role: 'SELLER',
    },
  });

  const seller2 = await prisma.user.create({
    data: {
      nama: 'Dewi Lestari',
      email: 'dewi@example.com',
      password_hash: 'password123',
      no_telepon: '081234567804',
      role: 'SELLER',
    },
  });

  const authenticator1 = await prisma.user.create({
    data: {
      nama: 'Rudi Hartono',
      email: 'rudi@example.com',
      password_hash: 'password123',
      no_telepon: '081234567805',
      role: 'AUTHENTICATOR',
    },
  });

  console.log('✅ Users dibuat');

  // ===== DROP OFF CENTER =====
  const doc1 = await prisma.drop_off_center.create({
    data: {
      nama_tempat: 'Hearts Collection Store - Jakarta',
      koordinat_gps: '-6.2088, 106.8456',
    },
  });

  await prisma.drop_off_center.create({
    data: {
      nama_tempat: 'Hearts Collection Store - Bandung',
      koordinat_gps: '-6.9175, 107.6191',
    },
  });

  await prisma.drop_off_center.create({
    data: {
      nama_tempat: 'Hearts Collection Store - Surabaya',
      koordinat_gps: '-7.2575, 112.7521',
    },
  });

  console.log('✅ Drop Off Center dibuat');

  // ===== PRODUK =====
  const produk1 = await prisma.produk.create({
    data: {
      nama_barang: 'Rolex Submariner Vintage',
      harga_asli: 150000000,
      status_kurasi: 'APPROVED',
      foto_360: 'https://example.com/rolex-submariner-360',
      id_seller: seller1.id_user,
    },
  });

  const produk2 = await prisma.produk.create({
    data: {
      nama_barang: 'Hermes Birkin Bag Limited',
      harga_asli: 250000000,
      status_kurasi: 'APPROVED',
      foto_360: 'https://example.com/hermes-birkin-360',
      id_seller: seller1.id_user,
    },
  });

  const produk3 = await prisma.produk.create({
    data: {
      nama_barang: 'Louis Vuitton Keepall 55',
      harga_asli: 45000000,
      status_kurasi: 'PENDING',
      foto_360: 'https://example.com/lv-keepall-360',
      id_seller: seller2.id_user,
    },
  });

  const produk4 = await prisma.produk.create({
    data: {
      nama_barang: 'Gucci Marmont Shoulder Bag',
      harga_asli: 32000000,
      status_kurasi: 'APPROVED',
      foto_360: 'https://example.com/gucci-marmont-360',
      id_seller: seller2.id_user,
    },
  });

  console.log('✅ Produk dibuat');

  // ===== LELANG =====
  const lelang1 = await prisma.lelang.create({
    data: {
      id_produk: produk1.id_produk,
      id_buyer_tertinggi: buyer1.id_user,
      harga_bid: 155000000,
      waktu_tutup_tz: new Date(Date.now() + 7 * 24 * 60 * 60 * 1000),
    },
  });

  await prisma.lelang.create({
    data: {
      id_produk: produk2.id_produk,
      id_buyer_tertinggi: buyer2.id_user,
      harga_bid: 260000000,
      waktu_tutup_tz: new Date(Date.now() + 3 * 24 * 60 * 60 * 1000),
    },
  });

  console.log('✅ Lelang dibuat');

  // ===== SERTIFIKAT =====
  await prisma.sertifikat.create({
    data: {
      id_produk: produk1.id_produk,
      id_authenticator: authenticator1.id_user,
      hash_kripto: 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2',
    },
  });

  await prisma.sertifikat.create({
    data: {
      id_produk: produk4.id_produk,
      id_authenticator: authenticator1.id_user,
      hash_kripto: 'f6e5d4c3b2a1f6e5d4c3b2a1f6e5d4c3b2a1f6e5',
    },
  });

  console.log('✅ Sertifikat dibuat');

  // ===== TRANSAKSI =====
  await prisma.transaksi.create({
    data: {
      id_buyer: buyer1.id_user,
      id_produk: produk4.id_produk,
      total_harga: 32000000,
      mata_uang: 'IDR',
      status: 'SUCCESS',
    },
  });

  await prisma.transaksi.create({
    data: {
      id_buyer: buyer2.id_user,
      id_produk: produk3.id_produk,
      total_harga: 45000000,
      mata_uang: 'IDR',
      status: 'PENDING',
    },
  });

  console.log('✅ Transaksi dibuat');

  // ===== WISHLIST =====
  await prisma.wishlist.create({
    data: {
      id_user: buyer1.id_user,
      id_produk: produk2.id_produk,
    },
  });

  await prisma.wishlist.create({
    data: {
      id_user: buyer1.id_user,
      id_produk: produk3.id_produk,
    },
  });

  await prisma.wishlist.create({
    data: {
      id_user: buyer2.id_user,
      id_produk: produk1.id_produk,
    },
  });

  console.log('✅ Wishlist dibuat');

  // ===== LOG AI =====
  await prisma.log_ai.create({
    data: {
      id_user: buyer1.id_user,
      pesan_prompt: 'Apakah jam tangan Rolex ini asli?',
      respon_ai: 'Berdasarkan analisis, jam tangan ini memiliki sertifikat keaslian yang valid.',
    },
  });

  await prisma.log_ai.create({
    data: {
      id_user: buyer2.id_user,
      pesan_prompt: 'Rekomendasi tas branded untuk hadiah',
      respon_ai: 'Kami merekomendasikan Hermes Birkin Bag atau Gucci Marmont.',
    },
  });

  console.log('✅ Log AI dibuat');

  // ===== SARAN KESAN =====
  await prisma.saran_kesan.create({
    data: {
      id_user: buyer1.id_user,
      isi_saran: 'Pelayanan sangat baik, barang original semua!',
      rating: 5,
    },
  });

  await prisma.saran_kesan.create({
    data: {
      id_user: buyer2.id_user,
      isi_saran: 'Proses kurasi agak lama, semoga dipercepat.',
      rating: 4,
    },
  });

  console.log('✅ Saran Kesan dibuat');

  console.log('🎉 Seeding selesai!');
}

main()
  .catch((e) => {
    console.error('❌ Seeding gagal:', e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
