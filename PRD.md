# PRD.md — Hearts Collective (C2C Preloved Fashion Marketplace)
> **Document Version:** 2.0 (Self-Contained AI Coding Agent Blueprint)  
> **Target Stack:** Flutter (Android/iOS) + Node.js (Express) + PostgreSQL + Prisma ORM + Hive (AES-256 Local DB)  
> **Strict Architectural Rule:** ZERO FIREBASE (Do NOT use Firebase Auth, Firestore, FCM, or Firebase Storage).

---

## 0. AI Coding Agent Operating Rules (READ FIRST)
1. **Work One Milestone Per Session:** Jangan mengerjakan seluruh milestone sekaligus. Fokus pada satu milestone yang diminta pengguna, selesaikan hingga memenuhi *Acceptance Criteria* milestone tersebut, lalu berhenti dan tunggu konfirmasi.
2. **Schema Lock:** Dilarang mengubah `prisma/schema.prisma` di luar yang tertulis pada Bagian 3 dokumen ini tanpa persetujuan eksplisit pengguna.
3. **Dependency Lock:** Gunakan hanya *package* yang terdaftar pada Bagian 7. Jangan menambahkan *library* eksternal baru tanpa izin.
4. **Commit Granularity:** Lakukan *git commit* yang bersih untuk setiap fitur atau grup endpoint yang selesai dikerjakan.
5. **No Hallucinated Assumptions:** Jika menemukan ambiguitas pada alur bisnis atau konfigurasi *environment*, tanyakan terlebih dahulu kepada pengguna sebelum menulis kode.
6. **Scope Prioritization (MVP vs Polish):**
   - **[CORE-MVP] (Wajib jalan 100% tanpa bug):** Auth (`bcrypt` + Session + Biometric), Katalog C2C, Offline `Hive` (Wishlist, Cart, PAM Feedback), Escrow *Hearts Pay* + `WalletTransaction`, Konversi 4 Mata Uang & 4 Zona Waktu, SHA-256 Hash Chain + Relist, 2 Sensor (Shake & Tilt), LBS Map, AI Gemini, Mini-Game + Voucher, Local Notification, 5 Tab Bottom Nav.
   - **[POLISH] (Dikerjakan setelah Core MVP stabil):** Animasi partikel lanjutan pada mini-game, *shimmer loading skeleton*, dan filter kombinasi multi-tag kompleks.
7. **Academic Honesty & Technical Disclaimer:**
   - Fitur **Blockchain** pada aplikasi ini adalah **Centralized Cryptographic Hash Chain (SHA-256)** di atas PostgreSQL untuk mendemonstrasikan konsep *immutability* dan *auditability* riwayat kepemilikan barang (*Digital Garment Passport*), bukan jaringan *peer-to-peer* terdesentralisasi (Web3).
   - Fitur **Hearts Pay** adalah **Simulasi In-App Escrow & Ledger** untuk menguji transaksi atomik C2C tanpa integrasi *payment gateway* perbankan nyata.

---

## 1. System Architecture & Directory Structure

```text
hearts-collective/
├── PRD.md
├── backend/                        # Node.js + Express + Prisma ORM
│   ├── .env
│   ├── .env.example
│   ├── package.json
│   ├── uploads/                    # Static directory for Multer images (products & avatars)
│   ├── prisma/
│   │   ├── schema.prisma           # PostgreSQL relational schema with indexes & constraints
│   │   └── seed.js                 # Mandatory demo seeder (users, products, timed drops, genesis blocks)
│   └── src/
│       ├── index.js                # Express app entry, Helmet, CORS, Static /uploads, Error Handler
│       ├── config/
│       │   ├── prisma.js           # PrismaClient singleton
│       │   └── gemini.js           # @google/genai initialization using process.env.GEMINI_MODEL
│       ├── constants/
│       │   └── cod_spots.js        # Static list of verified Safe COD Spots (lat, lng, name, address)
│       ├── middlewares/
│       │   ├── auth.middleware.js  # Validates Bearer JWT + verifies SHA-256 tokenHash in user_sessions
│       │   ├── rateLimit.middleware.js # express-rate-limit for Auth, AI, and Game endpoints
│       │   ├── validate.middleware.js  # Zod request schema validation wrapper
│       │   └── upload.middleware.js    # Multer config (max 2MB, jpg/jpeg/png/webp)
│       ├── utils/
│       │   ├── response.util.js    # Standardized JSON response helper
│       │   ├── blockchain.util.js  # Deterministic SHA-256 hash builder & chain verifier
│       │   └── haversine.util.js   # Distance calculation in kilometers
│       └── routes/
│           ├── auth.routes.js
│           ├── user.routes.js
│           ├── product.routes.js
│           ├── order.routes.js
│           ├── blockchain.routes.js
│           ├── ai.routes.js
│           ├── game.routes.js
│           ├── util.routes.js
│           └── pam.routes.js
│
└── mobile/                         # Flutter Multiplatform App (Android & iOS)
    ├── pubspec.yaml
    └── lib/
        ├── main.dart               # App bootstrap, timezone init, Hive AES-256 init, Notification init
        ├── core/
        │   ├── theme/
        │   │   └── app_theme.dart  # Design System colors, typography, card & button styles
        │   ├── constants/
        │   │   └── api_constants.dart # Base URL (10.0.2.2 for Android Emulator), default FX fallback
        │   ├── services/
        │   │   ├── api_service.dart            # HTTP/Dio client with Bearer token & error parser
        │   │   ├── hive_service.dart           # Encrypted Hive box manager (Map/JSON based, no codegen)
        │   │   ├── sync_service.dart           # connectivity_plus listener for offline-to-online sync
        │   │   ├── biometric_service.dart      # local_auth fingerprint/face authentication
        │   │   ├── notification_service.dart   # flutter_local_notifications scheduler & trigger
        │   │   └── location_service.dart       # geolocator permission & current position handler
        │   └── utils/
        │       ├── currency_converter.dart     # Real-time conversion for IDR, USD, GBP, EUR
        │       └── time_converter.dart         # timezone package converter (WIB, WITA, WIT, Europe/London)
        ├── providers/              # Provider state management (Auth, Catalog, Cart, Wallet, PAM)
        ├── widgets/                # Reusable UI components (ProductCard, HologramPassportCard, etc.)
        └── screens/
            ├── auth/               # LoginScreen, RegisterScreen, BiometricLockScreen
            ├── main_nav_screen.dart# 5-Tab Persistent BottomNavigationBar
            ├── catalog/            # ExploreScreen, ProductDetailScreen (Gyroscope Tilt), CheckoutSheet
            ├── hub/                # HubScreen (LBS Radar Map, Shake Roulette, AI Stylist, Vintage Mystery Vault)
            ├── sell/               # SellProductScreen (Image Compress, AI Generator, Timed Drop Picker)
            ├── feedback/           # PamFeedbackScreen (Offline Hive CRUD + PostgreSQL Last-Write-Wins Sync)
            └── profile/            # ProfileScreen (Avatar, Hearts Pay Ledger, Wishlist, Orders/Relist, Logout)
```

---

## 2. Design System & UI/UX Per-Screen Specification

### 2.1 Visual Design System (`lib/core/theme/app_theme.dart`) — Single Source of Truth: `DESIGN.md`
Seluruh desain visual, warna, tipografi, dan gaya komponen antarmuka aplikasi **wajib merujuk secara ketat ke `DESIGN.md`** (*Vestiaire Collective Aesthetic — A refined luxury resale system balancing editorial serif elegance with restrained utility*).

- **Filosofi & Layout:**
  - **Karakter Visual:** Premium, editorial, tenang (*restrained*), bersih seperti galeri seni/katalog mewah, mengedepankan *whitespace* yang lapang tanpa dekorasi berlebihan.
  - **Elevasi & Kedalaman:** Mayoritas permukaan berkarakter datar (*predominantly flat*). Tidak menggunakan *drop shadow* tebal. Pemisahan visual mengandalkan kontras warna, ruang kosong (*spacing*), dan garis tepi tipis (*1px border* `#E5E7EB`).

- **Color Palette (dari `DESIGN.md`):**
  - `Primary`: `#1E1E1E` (Deep Near-Black — teks utama, logo, tombol aksi utama / *high-contrast CTA*).
  - `Secondary`: `#6B6B6B` (Muted Graphite Gray — teks pendukung, *utility copy*, navigasi sekunder).
  - `Tertiary / Accent`: `#DB2124` (Vivid Sale Red — aksen terbatas untuk penekanan promosi, badge drop/countdown, badge status diskon, tautan aktif).
  - `Neutral`: `#FFFFFF` (Warna dasar halaman, kartu/card, modal dialog, dan kontainer konten utama).
  - `Surface`: `#F5F5F2` (Soft Off-White / Alabaster — latar belakang halaman dan seksi kontainer lembut).
  - `On-Surface`: `#1E1E1E` (Warna teks default di atas latar terang).
  - `Border`: `#E5E7EB` (Garis tepi netral tipis untuk kartu, pemisah, dan input).
  - `Muted`: `#F1F1EE` (Abu-abu hangat pucat untuk banner promosi dan latar section halus).
  - `Error / Alert`: `#DB2124` (Error, status peringatan kegagalan/tampered).
  - `Semantic Status`: Success `#166534` (Verified Blockchain / Completed), Warning `#B45309` (In Escrow), Error `#DB2124` (Tampered / Sold Out).

- **Typography System (dari `DESIGN.md`):**
  - **Editorial Headlines / Title Display:** `Albra-Regular` (atau fallback: `Playfair Display` / Serif elegan).
    - `headline-display`: 40px, regular (w400), line-height 46px.
    - `headline-lg`: 32px, regular (w400), line-height 38px.
    - `headline-md`: 28px, regular (w400), line-height 34px.
    - `headline-sm`: 24px, regular (w400), line-height 29px.
  - **Body, UI Controls & Labels:** `HelveticaNowText` (atau fallback: `Inter` / `Helvetica Neue` / `Roboto`).
    - `body-lg`: 18px, regular (w400), line-height 27px.
    - `body-md`: 16px, regular (w400), line-height 24px.
    - `body-sm`: 14px, regular (w400), line-height 20px.
    - `label-lg`: 16px, medium (w500), line-height 24px.
    - `label-md`: 14px, medium (w500), line-height 20px.
    - `label-sm`: 12px, medium (w500), line-height 16px.
    - `caption`: 12px, regular (w400), line-height 16px.
  - **Monospace Technical:** `JetBrains Mono` / Monospace (untuk Hash SHA-256 Blockchain, Kode Voucher, Nilai Kurs, Jam & Hitung Mundur).

- **Shape & Spacing Tokens (dari `DESIGN.md`):**
  - **Spacing:** `xs: 2px`, `sm: 10px`, `md: 20px`, `lg: 24px`, `xl: 38px`.
  - **Rounded (Corner Radius):**
    - `none`: 0px (banner promosi, modal dialog dasar).
    - `sm`: 4px (badge kecil, chip).
    - `md`: 8px (kartu produk / card containers).
    - `lg`: 24px (tombol utama & sekunder / action buttons).
    - `xl`: 32px (elemen rounded besar).
    - `full`: 9999px (kolom input pencarian / search pill, tag melingkar).

- **Komponen Spesifik (dari `DESIGN.md`):**
  - **Primary Button (`button-primary`):** Latar `#1E1E1E`, teks `#FFFFFF`, tinggi 48px, radius 24px (`rounded.lg`), padding 12px 24px, font `label-md` (14px w500). Saat ditekan/hover: aksen `#DB2124`.
  - **Secondary Button (`button-secondary`):** Latar `#FFFFFF`, teks `#1E1E1E`, border `1px solid #E5E7EB`, tinggi 48px, radius 24px (`rounded.lg`), padding 12px 24px.
  - **Link Button (`button-link`):** Teks `#1E1E1E`, tanpa background/border, font `body-md` (16px w400).
  - **Card (`card`):** Latar `#FFFFFF`, teks `#1E1E1E`, border `1px solid #E5E7EB`, radius 8px (`rounded.md`), padding 16px, elevasi datar (*flat elevation* tanpa shadow berlebih).
  - **Input (`input`):** Latar `#FFFFFF`, teks `#1E1E1E`, border `1px solid #E5E7EB`, radius 9999px (`rounded.full` / pill shape), tinggi 48px, padding 12px 16px.
  - **Banner (`banner`):** Latar `#F1F1EE` (Muted), teks `#1E1E1E`, sudut tegak (`rounded.none` 0px), padding 24px.
  - **Modal / Bottom Sheet (`modal`):** Latar `#FFFFFF`, teks `#1E1E1E`, sudut tegas atau lengkung lembut minimalis, padding 32px, batas visual jelas.

- **Global States (Wajib ada di setiap layar):**
  - **Offline Mode Banner:** Menggunakan container banner `#F1F1EE` (Muted) dengan teks `#1E1E1E` dan garis indikator aksen `#DB2124` tipis di bagian paling atas layar (`"Mode Offline — Menampilkan data lokal dari Hive"`) yang muncul otomatis saat `connectivity_plus` mendeteksi tidak ada koneksi internet.
  - **Loading, Empty, & Error States:** Menggunakan *flat skeleton placeholder* bernuansa `#F1F1EE`, tipografi tenang, pesan kosong berkelas, dan tombol `"Coba Lagi"` bergaya `button-secondary`.

### 2.2 Screen-by-Screen Specification & API Mapping

#### A. Auth Screens (`LoginScreen`, `RegisterScreen`, `BiometricLockScreen`)
- **Komponen Utama:** Input email/username, password (dengan toggle *visibility*), tombol *Login*, tombol *"Masuk dengan Sidik Jari / Biometrik"* (muncul jika `auth_pref_box.get('biometric_enabled') == true` dan token tersimpan di `flutter_secure_storage`).
- **API Dipanggil:** `POST /api/auth/register`, `POST /api/auth/login`, `GET /api/users/me`.

#### B. Tab 1 — `ExploreScreen` & `ProductDetailScreen`
- **`ExploreScreen`:**
  - *Top Bar:* Dropdown pemilih mata uang aktif (`IDR | USD | GBP | EUR`) + indikator status jaringan.
  - *Search & Filter Row:* `TextField` pencarian dengan *debounce* 400ms + `ChoiceChip` Kategori (`All, Tops, Outerwear, Pants, Footwear, Archive`), Ukuran (`S, M, L, XL`), dan Urutan (`Terbaru, Termurah, Terdekat`).
  - *Carousel "Timed Vintage Drop":* Kartu horizontal khusus produk dengan `isTimedDrop == true`. Menampilkan hitung mundur *real-time* yang disinkronkan dengan waktu server (`GET /api/utils/server-time`) serta menampilkan jadwal rilis secara serentak dalam **4 zona waktu: WIB, WITA, WIT, dan London**. Produk *Timed Drop* **tetap terlihat di katalog sebelum waktu rilis**, namun tombol belinya terkunci (`"Belum Rilis — Klik Remind Me"`).
  - *Product Grid:* Grid 2 kolom berisi foto (`CachedNetworkImage`), badge kondisi (`Mint 99%`), jarak LBS (`2.4 km`), harga dalam mata uang terpilih, dan tombol ikon hati (*Wishlist* — langsung disimpan ke `wishlist_cart_box` Hive).
- **`ProductDetailScreen`:**
  - *Interactive Tilt Image Inspector (Sensor Gyroscope):* Foto produk di bagian atas dapat bergeser sudut pandangnya (*parallax pan*) saat ponsel dimiringkan ke kiri/kanan/atas/bawah menggunakan `gyroscopeEventStream()`.
  - *Cross-Border Price & Time Panel:* Menampilkan perbandingan harga barang di 4 mata uang sekaligus (`IDR, USD, GBP, EUR`) dan jam rilis di 4 zona waktu (`WIB, WITA, WIT, London`).
  - *Digital Garment Passport Card (Blockchain + Gyroscope Hologram):* Kartu sertifikat keaslian yang menampilkan daftar rantai blok (`Block #0 Genesis` $\rightarrow$ `Block #1` $\rightarrow$ dst.) lengkap dengan `previousHash` dan `currentHash` berfont *monospace*. Saat ponsel dimiringkan, `LinearGradient` transparan di atas kartu bergeser menciptakan efek kilau stiker hologram. Terdapat tombol **"Verify Chain Integrity"** yang memanggil `GET /api/blockchain/:productId/verify`.
  - *Bottom Action Bar:* Tombol `"Remind Drop"` (memicu jadwal `flutter_local_notifications` 5 menit sebelum drop), `"Tambah ke Keranjang Offline (Hive)"`, dan `"Beli Sekarang via Hearts Pay"` (membuka `CheckoutBottomSheet` dengan opsi biometrik & input kode voucher mini-game).

#### C. Tab 2 — `HubScreen` (4 Sub-Tab Inovasi)
- **Sub-Tab 1: LBS Thrift Radar & Safe COD Map (`flutter_map`):**
  - Menampilkan peta OpenStreetMap berpusat di koordinat GPS pengguna (`geolocator`).
  - Menampilkan *Marker Hitam/Dark* (`#1E1E1E`) untuk posisi pengguna, *Marker Merah Aksen* (`#DB2124`) untuk lokasi barang preloved di sekitar (klik marker memunculkan mini-card produk & jarak km Haversine), dan *Marker Hijau Perisai* (`#166534`) untuk titik temu **Safe COD Spot** (diambil dari `GET /api/utils/cod-spots`).
- **Sub-Tab 2: Shake-to-Thrift Roulette (Sensor Accelerometer):**
  - Menampilkan visual mesin *roulette* / gantungan baju interaktif dan indikator kekuatan guncangan ($m/s^2$). Saat pengguna menggoyangkan ponsel ($\ge 15\text{ m/s}^2$, *debounce* 1500ms), aplikasi memanggil `GET /api/products/random-roulette` dan memunculkan *modal card* produk *Hidden Gem*.
- **Sub-Tab 3: AI Personal Thrift Stylist Chatbot (Gemini LLM):**
  - Antarmuka *chat bubble* tempat pembeli mengetik pertanyaan gaya busana. Memanggil `POST /api/ai/stylist-chat` dan menampilkan balasan teks AI beserta kartu produk katalog yang direkomendasikan (bisa langsung diklik ke halaman detail).
- **Sub-Tab 4: Mini-Game Imersif "Vintage Mystery Vault / Gacha Unboxing":**
  - Permainan pembuka brankas arsip vintage (*Mystery Vault Unboxing*) menggantikan game tangkap kotak 2D yang membosankan.
  - Saat menekan *"Buka Brankas Vault"*, aplikasi memanggil `POST /api/game/start` untuk validasi kuota 1 tiket harian WIB dan mengambil `gameSessionToken`.
  - **Mekanisme Interaksi Hibrida (Gyro & Touch Dial):** Pemain memutar kenop brankas kombinasi (*safe dial*) dengan sensor Gyroscope (memiringkan HP) atau gesture putaran jari pada dial layar dengan efek suara *click* getaran haptik presisi.
  - **Animasi Unboxing & Rarity Tier Drops:** Saat kombinasi terbuka, brankas memancarkan kilau partikel dengan 3 tingkatan hadiah acak:
    1. *Common Drop (Peluang 60%):* Voucher Diskon Rp 10.000.
    2. *Rare Drop (Peluang 30%):* Voucher Diskon Rp 25.000 + Kupon Bebas Ongkir.
    3. *Grail / Ultra-Rare Drop (Peluang 10%):* Voucher Diskon 25% + Badge Profil Eksklusif "Grail Hunter".
  - Klaim hadiah mengirimkan `{ gameSessionToken, rarityTier }` ke `POST /api/game/claim-reward` dan memicu notifikasi lokal perayaan.

#### D. Tab 3 — `SellProductScreen`
- **Komponen Utama:** Pemilih foto kamera/galeri (`image_picker` + kompresi `flutter_image_compress` $\le 500\text{ KB}$), input Judul, Kategori, Ukuran, Kondisi, Brand, dan tombol **"✨ Generate Deskripsi & Harga dengan AI"** (`POST /api/ai/generate-listing`).
- **Timed Drop Scheduler:** *Switch* `"Jadikan Exclusive Timed Vintage Drop"`. Jika aktif, penjual memilih tanggal & jam rilis, lalu layar otomatis menampilkan pratinjau konversi jam tayang tersebut dalam **WIB, WITA, WIT, dan London**.
- **Submit:** Memanggil `POST /api/products` (otomatis mencetak *Genesis Block #0* SHA-256).

#### E. Tab 4 — `PamFeedbackScreen` (Evaluasi Mata Kuliah PAM)
- **Komponen Utama:** Kartu profil anggota kelompok pengembang, formulir input Nama Mahasiswa, NIM, Kesan, Saran, dan Rating Bintang (1–5), serta daftar riwayat evaluasi.
- **Mekanisme Offline-First:** Setiap input langsung disimpan ke `pam_and_game_box` di Hive dengan `clientId` (UUID v4) dan `updatedAt` (ISO-8601 UTC). Tombol *"Sinkronkan ke Server"* (atau otomatis saat internet menyala via `sync_service.dart`) mengirim data ke `POST /api/pam-feedback`.

#### F. Tab 5 — `ProfileScreen`
- **Komponen Utama:**
  - *Header:* Foto profil bundar (klik untuk unggah foto baru via `PUT /api/users/profile`), nama lengkap, `@username`.
  - *Hearts Pay Escrow Card:* Menampilkan `walletBalance`, tombol **"Simulasi Top-Up Saldo"** (`POST /api/users/wallet/topup`), dan tombol **"Riwayat Mutasi Saldo"** (`GET /api/users/wallet/transactions`).
  - *Security Section:* `SwitchListTile` untuk mengaktifkan/menonaktifkan **Login Biometrik**.
  - *Tabs Internal:*
    1. **Wishlist & Cart Offline (Hive):** Menampilkan barang yang disimpan di `wishlist_cart_box` (tetap bisa dibuka saat *Airplane Mode*).
    2. **Pesanan Pembeli (`Buyer Orders`):** Daftar pesanan dengan tombol **"Konfirmasi Barang Diterima"** (jika `PAID_IN_ESCROW`), **"Batalkan & Refund"** (jika `PAID_IN_ESCROW`), atau **"Jual Kembali / One-Click Relist"** (jika `COMPLETED`).
    3. **Barang Jualan Saya (`Seller Listings`):** Daftar barang yang dijual oleh pengguna.
  - *Footer:* Tombol merah tegas **"LOGOUT"** (`POST /api/auth/logout`).

---

## 3. Revised Database Schema (`backend/prisma/schema.prisma`)

Skema ini telah dilengkapi tabel audit `WalletTransaction`, relasi voucher ke `Order`, validasi unik blok `@@unique([productId, blockIndex])`, penyimpanan `tokenHash` sesi, `clientId` untuk sinkronisasi offline PAM, serta indeks performa (`@@index`):

```prisma
generator client {
  provider = "prisma-client-js"
}

datasource db {
  provider = "postgresql"
  url      = env("DATABASE_URL")
}

model User {
  id                 String              @id @default(uuid()) @db.Uuid
  fullName           String              @map("full_name") @db.VarChar(120)
  username           String              @unique @db.VarChar(60)
  email              String              @unique @db.VarChar(120)
  passwordHash       String              @map("password_hash")
  avatarUrl          String?             @map("avatar_url")
  walletBalance      Decimal             @default(0.00) @map("wallet_balance") @db.Decimal(15, 2)
  biometricEnabled   Boolean             @default(false) @map("biometric_enabled")
  latitude           Float?
  longitude          Float?
  createdAt          DateTime            @default(now()) @map("created_at")

  sessions           UserSession[]
  walletTransactions WalletTransaction[]
  products           Product[]           @relation("SellerProducts")
  ordersBought       Order[]             @relation("BuyerOrders")
  ordersSold         Order[]             @relation("SellerOrders")
  gameSessions       GameSession[]
  gameRewards        GameReward[]
  pamFeedbacks       PamFeedback[]

  @@map("users")
}

model UserSession {
  id         String   @id @default(uuid()) @db.Uuid
  userId     String   @map("user_id") @db.Uuid
  tokenHash  String   @unique @map("token_hash") @db.VarChar(64) // SHA-256 hash of JWT, never store raw JWT
  deviceName String?  @map("device_name") @db.VarChar(100)
  ipAddress  String?  @map("ip_address") @db.VarChar(45)
  isRevoked  Boolean  @default(false) @map("is_revoked")
  expiresAt  DateTime @map("expires_at")
  createdAt  DateTime @default(now()) @map("created_at")

  user       User     @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@index([userId, isRevoked])
  @@map("user_sessions")
}

model WalletTransaction {
  id           String   @id @default(uuid()) @db.Uuid
  userId       String   @map("user_id") @db.Uuid
  orderId      String?  @map("order_id") @db.Uuid
  type         String   @db.VarChar(30) // TOPUP, ESCROW_HOLD, ESCROW_RELEASE, ESCROW_REFUND
  amountIdr    Decimal  @map("amount_idr") @db.Decimal(15, 2) // Positive for credit, Negative for debit
  balanceAfter Decimal  @map("balance_after") @db.Decimal(15, 2)
  description  String   @db.VarChar(255)
  createdAt    DateTime @default(now()) @map("created_at")

  user         User     @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@index([userId, createdAt])
  @@map("wallet_transactions")
}

model Product {
  id              String             @id @default(uuid()) @db.Uuid
  sellerId        String             @map("seller_id") @db.Uuid
  title           String             @db.VarChar(150)
  description     String
  category        String             @db.VarChar(50) // Tops, Outerwear, Pants, Footwear, Archive
  size            String             @db.VarChar(20) // S, M, L, XL
  conditionRating String             @map("condition_rating") @db.VarChar(30)
  priceIdr        Decimal            @map("price_idr") @db.Decimal(15, 2)
  imageUrl        String             @map("image_url")
  styleTags       String[]           @map("style_tags")
  isTimedDrop     Boolean            @default(false) @map("is_timed_drop")
  dropTimeUtc     DateTime?          @map("drop_time_utc")
  latitude        Float?
  longitude       Float?
  status          String             @default("AVAILABLE") @db.VarChar(20) // AVAILABLE, IN_ESCROW, SOLD
  createdAt       DateTime           @default(now()) @map("created_at")

  seller          User               @relation("SellerProducts", fields: [sellerId], references: [id])
  orders          Order[]
  blockchain      BlockchainLedger[]

  @@index([status, category])
  @@index([sellerId])
  @@map("products")
}

model Order {
  id           String      @id @default(uuid()) @db.Uuid
  productId    String      @map("product_id") @db.Uuid
  buyerId      String      @map("buyer_id") @db.Uuid
  sellerId     String      @map("seller_id") @db.Uuid
  gameRewardId String?     @map("game_reward_id") @db.Uuid
  amountIdr    Decimal     @map("amount_idr") @db.Decimal(15, 2)   // Original product price at checkout
  discountIdr  Decimal     @default(0.00) @map("discount_idr") @db.Decimal(15, 2)
  netPaidIdr   Decimal     @map("net_paid_idr") @db.Decimal(15, 2) // amountIdr - discountIdr
  currencyUsed String      @default("IDR") @map("currency_used") @db.VarChar(10)
  status       String      @default("PAID_IN_ESCROW") @db.VarChar(30) // PAID_IN_ESCROW, COMPLETED, CANCELLED
  createdAt    DateTime    @default(now()) @map("created_at")
  completedAt  DateTime?   @map("completed_at")

  product      Product     @relation(fields: [productId], references: [id])
  buyer        User        @relation("BuyerOrders", fields: [buyerId], references: [id])
  seller       User        @relation("SellerOrders", fields: [sellerId], references: [id])
  gameReward   GameReward? @relation(fields: [gameRewardId], references: [id])

  @@index([buyerId, status])
  @@index([sellerId, status])
  @@index([productId])
  @@map("orders")
}

model BlockchainLedger {
  id                String   @id @default(uuid()) @db.Uuid
  productId         String   @map("product_id") @db.Uuid
  blockIndex        Int      @map("block_index")
  timestamp         DateTime // MUST be set explicitly in JS code (new Date(timestampIso)), NOT @default(now())
  sellerId          String   @map("seller_id") @db.Uuid
  buyerId           String?  @map("buyer_id") @db.Uuid
  priceIdr          Decimal  @map("price_idr") @db.Decimal(15, 2)
  conditionSnapshot String   @map("condition_snapshot") @db.VarChar(30)
  previousHash      String   @map("previous_hash") @db.VarChar(64)
  currentHash       String   @unique @map("current_hash") @db.VarChar(64)

  product           Product  @relation(fields: [productId], references: [id], onDelete: Cascade)

  @@unique([productId, blockIndex])
  @@index([productId])
  @@map("blockchain_ledgers")
}

model GameSession {
  id          String    @id @default(uuid()) @db.Uuid
  userId      String    @map("user_id") @db.Uuid
  startedAt   DateTime  @default(now()) @map("started_at")
  expiresAt   DateTime  @map("expires_at")
  isUsed      Boolean   @default(false) @map("is_used")

  user        User      @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@index([userId, isUsed])
  @@map("game_sessions")
}

model GameReward {
  id             String   @id @default(uuid()) @db.Uuid
  userId         String   @map("user_id") @db.Uuid
  score          Int
  voucherCode    String   @unique @map("voucher_code") @db.VarChar(40)
  discountAmount Decimal  @map("discount_amount") @db.Decimal(15, 2)
  isClaimed      Boolean  @default(false) @map("is_claimed")
  claimedDayWib  String   @map("claimed_day_wib") @db.VarChar(10) // Format: "YYYY-MM-DD" in Asia/Jakarta
  playedAt       DateTime @default(now()) @map("played_at")

  user           User     @relation(fields: [userId], references: [id], onDelete: Cascade)
  orders         Order[]

  @@index([userId, claimedDayWib])
  @@map("game_rewards")
}

model PamFeedback {
  id             String   @id @default(uuid()) @db.Uuid
  clientId       String   @unique @map("client_id") @db.Uuid // Generated by Flutter Hive for idempotent sync
  userId         String   @map("user_id") @db.Uuid
  studentName    String   @map("student_name") @db.VarChar(120)
  studentNim     String   @map("student_nim") @db.VarChar(30)
  impressionText String   @map("impression_text")
  suggestionText String   @map("suggestion_text")
  rating         Int      // Validated 1..5 in Zod & PostgreSQL
  updatedAt      DateTime @map("updated_at") // Explicitly passed from client or server for Last-Write-Wins

  user           User     @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@index([userId])
  @@map("pam_feedbacks")
}

// ==========================================
// MILESTONE 6: REAL C2C EXTENSION MODELS
// ==========================================

model UserAddress {
  id           String   @id @default(uuid()) @db.Uuid
  userId       String   @map("user_id") @db.Uuid
  label        String   @db.VarChar(50) // Rumah, Kantor, Kos
  recipient    String   @db.VarChar(120)
  phone        String   @db.VarChar(25)
  province     String   @db.VarChar(100)
  city         String   @db.VarChar(100)
  district     String   @db.VarChar(100)
  postalCode   String   @map("postal_code") @db.VarChar(10)
  street       String
  isDefault    Boolean  @default(false) @map("is_default")
  createdAt    DateTime @default(now()) @map("created_at")

  user         User     @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@index([userId])
  @@map("user_addresses")
}

model ChatConversation {
  id           String        @id @default(uuid()) @db.Uuid
  productId    String?       @map("product_id") @db.Uuid
  buyerId      String        @map("buyer_id") @db.Uuid
  sellerId     String        @map("seller_id") @db.Uuid
  lastMessage  String?       @map("last_message")
  lastSenderId String?       @map("last_sender_id") @db.Uuid
  updatedAt    DateTime      @updatedAt @map("updated_at")
  createdAt    DateTime      @default(now()) @map("created_at")

  product      Product?      @relation(fields: [productId], references: [id], onDelete: SetNull)
  buyer        User          @relation("BuyerConversations", fields: [buyerId], references: [id])
  seller       User          @relation("SellerConversations", fields: [sellerId], references: [id])
  messages     ChatMessage[]

  @@unique([buyerId, sellerId, productId])
  @@index([buyerId])
  @@index([sellerId])
  @@map("chat_conversations")
}

model ChatMessage {
  id             String           @id @default(uuid()) @db.Uuid
  conversationId String           @map("conversation_id") @db.Uuid
  senderId       String           @map("sender_id") @db.Uuid
  messageType    String           @default("TEXT") @map("message_type") @db.VarChar(20) // TEXT, OFFER, IMAGE
  content        String
  offerPriceIdr  Decimal?         @map("offer_price_idr") @db.Decimal(15, 2)
  offerStatus    String?          @map("offer_status") @db.VarChar(20) // PENDING, ACCEPTED, DECLINED
  isRead         Boolean          @default(false) @map("is_read")
  createdAt      DateTime         @default(now()) @map("created_at")

  conversation   ChatConversation @relation(fields: [conversationId], references: [id], onDelete: Cascade)
  sender         User             @relation(fields: [senderId], references: [id])

  @@index([conversationId, createdAt])
  @@map("chat_messages")
}

model ProductReview {
  id          String   @id @default(uuid()) @db.Uuid
  orderId     String   @unique @map("order_id") @db.Uuid
  productId   String   @map("product_id") @db.Uuid
  reviewerId  String   @map("reviewer_id") @db.Uuid
  sellerId    String   @map("seller_id") @db.Uuid
  rating      Int      // 1 to 5
  comment     String
  createdAt   DateTime @default(now()) @map("created_at")

  order       Order    @relation(fields: [orderId], references: [id], onDelete: Cascade)
  product     Product  @relation(fields: [productId], references: [id])
  reviewer    User     @relation("BuyerReviews", fields: [reviewerId], references: [id])
  seller      User     @relation("SellerReviews", fields: [sellerId], references: [id])

  @@index([sellerId])
  @@index([productId])
  @@map("product_reviews")
}
```

---

## 4. Deep-Dive Business Logic & Edge-Case Rules

### 4.1 Deterministic SHA-256 Hash Chain & Relist Rules
1. **Valid JavaScript Hash Calculation (`src/utils/blockchain.util.js`):**
   ```javascript
   const crypto = require('crypto');

   function calculateBlockHash({
     blockIndex,
     timestampIso,
     productId,
     sellerId,
     buyerId,
     priceIdr,
     conditionSnapshot,
     previousHash,
   }) {
     const payload = [
       blockIndex,
       timestampIso,
       productId,
       sellerId,
       buyerId || 'GENESIS',
       Number(priceIdr).toFixed(2),
       conditionSnapshot,
       previousHash,
     ].join('|');

     return crypto.createHash('sha256').update(payload).digest('hex');
   }
   ```
2. **Strict Timestamp Precision Rule:**
   - **JANGAN** menggunakan `@default(now())` pada kolom `BlockchainLedger.timestamp`.
   - Saat membuat blok baru di Node.js, buat objek waktu satu kali:
     ```javascript
     const now = new Date();
     const timestampIso = now.toISOString();
     ```
   - Gunakan `timestampIso` untuk menghitung `currentHash`, dan simpan `timestamp: now` ke Prisma. Saat melakukan verifikasi di `GET /api/blockchain/:productId/verify`, konversi nilai `block.timestamp.toISOString()` dari database untuk dihitung ulang. Karena keduanya berbasis milidetik UTC (`toISOString()`), nilai hash dijamin 100% identik.
3. **Kapan Blok Dicetak? (Genesis vs Complete vs Relist):**
   - **Saat Upload Produk Baru (`POST /api/products`):** Mencetak **`Block #0` (Genesis Block)** dengan `previousHash = "0".repeat(64)` dan `buyerId = null`.
   - **Saat Pesanan Selesai (`POST /api/orders/:id/complete`):** Mencetak **`Block #(n+1)` (Ownership Transfer Block)** dengan `sellerId = order.sellerId`, `buyerId = order.buyerId`, `priceIdr = order.amountIdr`, dan `previousHash = lastBlock.currentHash`.
   - **Saat Jual Kembali / Relist (`POST /api/products/:id/relist`):** **TIDAK mencetak blok baru saat baru ditayangkan.** Endpoint *Relist* memvalidasi bahwa pengguna yang meminta adalah `buyerId` pada pesanan `COMPLETED` terakhir untuk `productId` tersebut, lalu mengubah `product.sellerId = req.user.id`, memperbarui `priceIdr` & `conditionRating`, dan mengubah `product.status = 'AVAILABLE'`. Blok baru (`Block #2`, dst.) baru akan dicetak ketika barang hasil *Relist* tersebut berhasil dibeli dan diselesaikan (`COMPLETED`) oleh pembeli berikutnya.

### 4.2 Detailed Escrow State Machine & Anti-Race Condition
1. **Valid State Transitions:**
   - `Product.status`: `AVAILABLE` $\rightarrow$ `IN_ESCROW` (saat checkout) $\rightarrow$ `SOLD` (saat order complete) $\rightarrow$ `AVAILABLE` (jika order dibatalkan/refund ATAU jika pembeli melakukan *One-Click Relist*).
   - `Order.status`: `PAID_IN_ESCROW` $\rightarrow$ `COMPLETED` (final) ATAU `PAID_IN_ESCROW` $\rightarrow$ `CANCELLED` (final).
2. **Checkout & Anti-Race Condition (`POST /api/orders/checkout`):**
   Seluruh langkah berikut **WAJIB** dieksekusi di dalam satu blok `await prisma.$transaction(async (tx) => { ... })`:
   - Ambil data produk. Pastikan `sellerId !== req.user.id` (penjual tidak boleh membeli barangnya sendiri).
   - Jika `product.isTimedDrop === true` dan `new Date() < new Date(product.dropTimeUtc)`, lempar error `400 DROP_NOT_STARTED`.
   - **Atomic Lock untuk Mencegah Race Condition:**
     ```javascript
     const lockResult = await tx.product.updateMany({
       where: { id: productId, status: 'AVAILABLE' },
       data: { status: 'IN_ESCROW' },
     });
     if (lockResult.count !== 1) {
       throw new ApiError(409, 'PRODUCT_UNAVAILABLE', 'Barang sudah dibeli atau sedang dalam proses checkout pengguna lain.');
     }
     ```
   - Jika `voucherCode` disertakan, cari di `GameReward` dengan `where: { voucherCode, userId: req.user.id, isClaimed: false }`. Hitung diskon: `discountIdr = Math.min(Number(reward.discountAmount), Number(product.priceIdr) * 0.25)`. Tandai voucher `isClaimed: true`.
   - Hitung `netPaidIdr = Number(product.priceIdr) - discountIdr`.
   - Cek saldo pembeli (`buyer.walletBalance >= netPaidIdr`). Jika kurang, lempar error `400 INSUFFICIENT_BALANCE`.
   - Kurangi `walletBalance` pembeli sebesar `netPaidIdr`, catat mutasi di `WalletTransaction` dengan `type: 'ESCROW_HOLD'`, `amountIdr: -netPaidIdr`, dan buat baris `Order` baru berstatus `PAID_IN_ESCROW`.
3. **Penyelesaian Pesanan & Pencairan Dana (`POST /api/orders/:id/complete`):**
   - **Siapa yang Berhak:** Hanya **Pembeli (`order.buyerId === req.user.id`)** yang berhak menekan konfirmasi barang diterima, dan status pesanan harus `PAID_IN_ESCROW`.
   - **Alur Transaksi (`$transaction`):**
     1. Ubah `Order.status` menjadi `COMPLETED` dan isi `completedAt: new Date()`.
     2. Ubah `Product.status` menjadi `SOLD`.
     3. Tambahkan dana ke `walletBalance` **Penjual (`order.sellerId`)** sebesar `order.amountIdr` (subsidi diskon voucher mini-game ditanggung oleh platform/simulasi agar penjual tetap menerima harga penuh sesuai kesepakatan, dan harga di blok Blockchain tetap konsisten dengan `amountIdr`).
     4. Catat mutasi di `WalletTransaction` milik penjual dengan `type: 'ESCROW_RELEASE'`, `amountIdr: +order.amountIdr`.
     5. Ambil blok terakhir produk di `BlockchainLedger`, lalu cetak `Block #(lastBlock.blockIndex + 1)`.
4. **Pembatalan & Refund (`POST /api/orders/:id/cancel`):**
   - **Siapa yang Berhak:** Pembeli (`order.buyerId`) **ATAU** Penjual (`order.sellerId`), selama `Order.status === 'PAID_IN_ESCROW'`.
   - **Alur Transaksi (`$transaction`):**
     1. Ubah `Order.status` menjadi `CANCELLED`.
     2. Ubah `Product.status` kembali menjadi `AVAILABLE`.
     3. Kembalikan dana ke `walletBalance` Pembeli sebesar `order.netPaidIdr`.
     4. Catat mutasi di `WalletTransaction` milik pembeli dengan `type: 'ESCROW_REFUND'`, `amountIdr: +order.netPaidIdr`.
     5. Jika pesanan menggunakan `gameRewardId`, kembalikan status voucher tersebut menjadi `isClaimed: false`.

### 4.3 Mini-Game Server-Side Anti-Exploit Rules
1. **Start Session (`POST /api/game/start`):** Server membuat baris di tabel `GameSession` dengan `startedAt = now()`, `expiresAt = now() + 120 seconds`, dan mengembalikan `gameSessionId`.
2. **Claim Validation (`POST /api/game/claim-reward`):**
   - Validasi bahwa `gameSessionId` milik pengguna tersebut, `isUsed === false`, dan `now() <= expiresAt`.
   - **Duration Check:** Selisih `now() - session.startedAt` wajib **minimal 25 detik** (karena durasi game adalah 30 detik; jika klaim masuk dalam 2 detik, tolak sebagai *speed-hack/direct API call* `400 INVALID_GAME_DURATION`).
   - **Score Cap Check:** Skor wajib berada di rentang `100 <= score <= 600` (batas teoretis maksimum dalam 30 detik). Jika `score > 600`, tolak dengan `400 IMPOSSIBLE_SCORE`.
   - **Daily Quota Check (WIB Timezone Locked):** Hitung tanggal hari ini dalam zona waktu `Asia/Jakarta` (`claimedDayWib`, contoh: `"2026-10-15"`). Hitung jumlah baris di `GameReward` untuk `userId` dan `claimedDayWib` tersebut. Jika sudah $\ge 3$, tolak dengan `429 DAILY_VOUCHER_LIMIT_REACHED`.
   - Tandai `GameSession.isUsed = true` dan terbitkan kode voucher unik (misal: `THRIFT-15K-XXXX`).

### 4.4 Offline Hive Architecture & PAM Sync Conflict Resolution
1. **Zero-Codegen Encrypted Hive Setup (`lib/core/services/hive_service.dart`):**
   - **JANGAN** menggunakan `hive_generator` / `build_runner` agar proses *build* tidak terhambat konflik versi. Simpan seluruh entitas di Hive sebagai `Map<String, dynamic>` (hasil serialisasi JSON standar).
   - Saat aplikasi pertama kali dijalankan, periksa apakah kunci `'hive_aes_key'` sudah ada di `flutter_secure_storage`. Jika belum, buat kunci 32-byte dengan `final key = Hive.generateSecureKey();` dan simpan sebagai string `base64UrlEncode(key)` di `flutter_secure_storage`.
   - Buka seluruh box (`auth_pref_box`, `wishlist_cart_box`, `catalog_cache_box`, `pam_and_game_box`) menggunakan `encryptionCipher: HiveAesCipher(keyBytes)`.
2. **PAM Feedback Offline Sync (`Last-Write-Wins`):**
   - Setiap item Saran & Kesan PAM yang dibuat di Flutter memiliki `clientId` (UUID v4 yang dibuat di klien) dan `updatedAt` (timestamp UTC).
   - Ketika `connectivity_plus` mendeteksi koneksi internet pulih (atau saat pengguna menekan tombol Sync), aplikasi mengirimkan array item dari `pam_and_game_box` ke `POST /api/pam-feedback/sync`.
   - Di server Node.js, untuk setiap item: cari berdasarkan `clientId`. Jika belum ada, lakukan `create`. Jika sudah ada, bandingkan `incoming.updatedAt > existing.updatedAt`; jika lebih baru, lakukan `update` (*Last-Write-Wins*).

---

## 5. Complete REST API Contract (21 Endpoints)

### 5.1 Standardized JSON Envelope
Seluruh endpoint **WAJIB** mengembalikan format JSON seragam berikut:
- **Success Response (`200` / `201`):**
  ```json
  {
    "success": true,
    "data": { ... },
    "error": null
  }
  ```
- **Error Response (`400` / `401` / `403` / `404` / `409` / `429` / `500`):**
  ```json
  {
    "success": false,
    "data": null,
    "error": {
      "code": "MACHINE_READABLE_CODE",
      "message": "Pesan penjelasan dalam Bahasa Indonesia yang jelas untuk ditampilkan di UI."
    }
  }
  ```

### 5.2 Endpoint Specification Table

| # | Method & Path | Auth | Request Body / Query Params | Success Response `data` Shape | Error Codes |
| :- | :--- | :--- | :--- | :--- | :--- |
| 1 | `POST /api/auth/register` | Public | `{ fullName, username, email, password }` | `{ user: { id, fullName, username, email, walletBalance }, token }` | `400 VALIDATION_ERROR`, `409 USER_EXISTS` |
| 2 | `POST /api/auth/login` | Public | `{ identifier, password, deviceName? }` (`identifier` bisa email/username) | `{ user: { id, fullName, username, email, avatarUrl, walletBalance, biometricEnabled }, token }` | `401 INVALID_CREDENTIALS`, `429 TOO_MANY_ATTEMPTS` |
| 3 | `POST /api/auth/logout` | Bearer | `{}` | `{ revoked: true }` | `401 UNAUTHORIZED` |
| 4 | `GET /api/users/me` | Bearer | - | `{ id, fullName, username, email, avatarUrl, walletBalance, biometricEnabled, latitude, longitude }` | `401 SESSION_REVOKED` |
| 5 | `PUT /api/users/profile` | Bearer | `multipart/form-data`: `fullName?`, `biometricEnabled?`, `latitude?`, `longitude?`, `avatar? (File)` | `{ user: { ...updatedUser } }` | `400 INVALID_FILE` |
| 6 | `POST /api/users/wallet/topup` | Bearer | `{ amountIdr }` (min: 10000, max: 10000000) | `{ walletBalance, transaction: { id, type: "TOPUP", amountIdr, balanceAfter } }` | `400 INVALID_AMOUNT` |
| 7 | `GET /api/users/wallet/transactions` | Bearer | - | `{ transactions: [{ id, type, amountIdr, balanceAfter, description, createdAt }] }` | `401 UNAUTHORIZED` |
| 8 | `GET /api/products` | Public | Query: `?search=&category=&size=&sort=latest\|cheapest\|nearest&lat=&lng=` | `{ serverTimeUtc, products: [{ id, title, priceIdr, category, size, conditionRating, imageUrl, styleTags, isTimedDrop, dropTimeUtc, status, distanceKm, seller: { id, username, avatarUrl } }] }` | - |
| 9 | `GET /api/products/random-roulette` | Bearer | - | `{ product: { ...singleAvailableProduct } }` | `404 NO_AVAILABLE_PRODUCT` |
| 10 | `GET /api/products/:id` | Public | - | `{ product: { ...detail, seller, blockchain: [ ...blocks ] } }` | `404 PRODUCT_NOT_FOUND` |
| 11 | `POST /api/products` | Bearer | `multipart/form-data`: `title, description, category, size, conditionRating, priceIdr, styleTags (JSON array), isTimedDrop, dropTimeUtc?, latitude?, longitude?, image (File)` | `{ product: { ...created }, genesisBlock: { blockIndex: 0, currentHash, timestamp } }` | `400 VALIDATION_ERROR` |
| 12 | `POST /api/products/:id/relist` | Bearer | `{ priceIdr, conditionRating, description? }` | `{ product: { id, status: "AVAILABLE", sellerId, priceIdr } }` | `403 NOT_LAST_BUYER`, `409 ALREADY_ACTIVE` |
| 13 | `POST /api/products/sync-cart` | Bearer | `{ productIds: ["uuid1", "uuid2"] }` | `{ statuses: { "uuid1": "AVAILABLE", "uuid2": "SOLD" } }` | `400 VALIDATION_ERROR` |
| 14 | `GET /api/orders/my-orders` | Bearer | Query: `?role=buyer\|seller` | `{ orders: [{ id, status, amountIdr, discountIdr, netPaidIdr, createdAt, completedAt, product, buyer, seller }] }` | `401 UNAUTHORIZED` |
| 15 | `POST /api/orders/checkout` | Bearer | `{ productId, voucherCode?, currencyUsed? }` | `{ order: { id, status: "PAID_IN_ESCROW", amountIdr, discountIdr, netPaidIdr }, walletBalance }` | `400 DROP_NOT_STARTED`, `400 INSUFFICIENT_BALANCE`, `409 PRODUCT_UNAVAILABLE` |
| 16 | `POST /api/orders/:id/complete` | Bearer | `{}` | `{ order: { id, status: "COMPLETED" }, newBlock: { blockIndex, previousHash, currentHash, timestamp } }` | `403 FORBIDDEN_NOT_BUYER`, `409 INVALID_ORDER_STATUS` |
| 17 | `POST /api/orders/:id/cancel` | Bearer | `{ reason? }` | `{ order: { id, status: "CANCELLED" }, refundedAmountIdr, walletBalance }` | `403 FORBIDDEN`, `409 INVALID_ORDER_STATUS` |
| 18 | `GET /api/blockchain/:productId/verify` | Public | - | `{ productId, isValid: true\|false, status: "VERIFIED"\|"TAMPERED", totalBlocks, chain: [{ blockIndex, timestamp, sellerId, buyerId, priceIdr, previousHash, currentHash, recomputedHash, isBlockValid }] }` | `404 PRODUCT_NOT_FOUND` |
| 19 | `POST /api/ai/generate-listing` | Bearer | `{ title, category, size, conditionRating, brand? }` | `{ description, suggestedPriceIdr, styleTags: ["Y2K", "Streetwear", ...] }` | `429 AI_RATE_LIMIT` |
| 20 | `POST /api/ai/stylist-chat` | Bearer | `{ message }` | `{ reply, recommendedProducts: [{ id, title, priceIdr, imageUrl, category }] }` | `429 AI_RATE_LIMIT` |
| 21 | `POST /api/game/start` & `POST /api/game/claim-reward` | Bearer | Start: `{}` <br> Claim: `{ gameSessionId, score }` | Start: `{ gameSessionId, expiresAt }` <br> Claim: `{ reward: { id, voucherCode, discountAmount, claimedDayWib } }` | `400 INVALID_GAME_DURATION`, `400 IMPOSSIBLE_SCORE`, `429 DAILY_VOUCHER_LIMIT_REACHED` |
| 22 | `GET /api/utils/meta` | Public | - | `{ serverTimeUtc, fxRates: { IDR: 1, USD: 0.000064, GBP: 0.000050, EUR: 0.000059 }, codSpots: [{ id, name, address, latitude, longitude }] }` | - |
| 23 | `GET /api/pam-feedback` & `POST /api/pam-feedback/sync` | Bearer | Sync Body: `{ items: [{ clientId, studentName, studentNim, impressionText, suggestionText, rating, updatedAt }] }` | `{ syncedCount, feedbacks: [{ id, clientId, studentName, studentNim, impressionText, suggestionText, rating, updatedAt }] }` | `400 VALIDATION_ERROR` |

---

## 6. Gemini AI Structured Output & Fallback Specification

1. **Security & Model Configuration:**
   - API Key Gemini **HANYA** boleh berada di `backend/.env` (`GEMINI_API_KEY`). Aplikasi Flutter dilarang keras memanggil Gemini API secara langsung.
   - Gunakan variabel `process.env.GEMINI_MODEL` (default: `gemini-2.5-flash`).
2. **Structured JSON Output (`responseSchema`):**
   - Untuk `POST /api/ai/generate-listing` dan `POST /api/ai/stylist-chat`, gunakan `config: { responseMimeType: "application/json", responseSchema: ... }` pada SDK `@google/genai` agar output dijamin berupa JSON valid yang tidak merusak *parser* Flutter.
3. **Timeout & Graceful Fallback (Mandatory for Demo Reliability):**
   - Bungkus panggilan Gemini API dengan `Promise.race` berbatas waktu **8 detik**.
   - Jika kuota API habis, kunci belum diisi, atau koneksi *timeout*, **JANGAN mengembalikan error 500 ke Flutter**. Kembalikan respons *fallback* deterministik yang cerdas berdasarkan kategori & judul barang (beserta flag `"isFallback": true`) agar demonstrasi di depan dosen tetap berjalan mulus tanpa macet.

---

## 7. Required Packages, Environment Variables, & Platform Setup

### 7.1 Backend Packages (`backend/package.json`)
- **Dependencies:** `express`, `cors`, `helmet`, `dotenv`, `bcrypt`, `jsonwebtoken`, `zod`, `express-rate-limit`, `multer`, `@prisma/client`, `@google/genai`
- **DevDependencies:** `prisma`, `nodemon`

### 7.2 Mobile Packages (`mobile/pubspec.yaml`)
- **Core & State:** `provider`, `http`, `intl`, `uuid`, `path_provider`, `cached_network_image`
- **Local DB & Security:** `hive`, `hive_flutter`, `flutter_secure_storage`, `local_auth`
- **Timezone, Sensors & LBS:** `timezone`, `sensors_plus`, `geolocator`, `flutter_map`, `latlong2`
- **Media, Connectivity & Notifications:** `image_picker`, `flutter_image_compress`, `flutter_local_notifications`, `connectivity_plus`

### 7.3 Backend `.env.example`
```env
PORT=3000
BASE_URL=[http://10.0.2.2:3000](http://10.0.2.2:3000)
DATABASE_URL="postgresql://postgres:postgres@localhost:5432/hearts_collective?schema=public"
JWT_SECRET="replace-with-64-char-random-hex-secret-for-hearts-collective"
JWT_EXPIRES_IN="7d"
GEMINI_API_KEY="your-gemini-api-key-here"
GEMINI_MODEL="gemini-2.5-flash"
```
> **Catatan Penting Emulator vs Physical Device:**
> - Pada **Android Emulator**, `10.0.2.2` mengarah ke `localhost` laptop.
> - Pada **iOS Simulator**, gunakan `http://127.0.0.1:3000`.
> - Pada **HP Fisik (kabel USB / Wi-Fi LAN)**, ganti dengan IP LAN laptop (contoh: `http://192.168.1.10:3000`).

### 7.4 Android & iOS Platform Permissions
1. **Android (`android/app/src/main/AndroidManifest.xml`):**
   - Tambahkan izin di atas `<application>`:
     ```xml
     <uses-permission android:name="android.permission.INTERNET"/>
     <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
     <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
     <uses-permission android:name="android.permission.USE_BIOMETRIC"/>
     <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
     ```
   - Pada tag `<application>`, tambahkan `android:usesCleartextTraffic="true"` (agar HTTP lokal saat development tidak diblokir Android).
   - Pastikan `MainActivity.kt` meng-extend `FlutterFragmentActivity` (syarat wajib package `local_auth` agar dialog sidik jari tidak *crash*).
2. **iOS (`ios/Runner/Info.plist`):**
   - Tambahkan `NSLocationWhenInUseUsageDescription`, `NSFaceIDUsageDescription`, `NSCameraUsageDescription`, dan `NSPhotoLibraryUsageDescription`.

---

## 8. Milestones & Acceptance Criteria (Definition of Done)

### Milestone 1: Database Schema, Blockchain Engine, & Demo Seeder
- **Prompt untuk Agent:** *"Baca `PRD.md`. Kerjakan Milestone 1: inisialisasi `backend/`, konfigurasi `prisma/schema.prisma`, buat `src/utils/blockchain.util.js`, `src/constants/cod_spots.js`, dan `prisma/seed.js`."*
- **Acceptance Criteria (Selesai jika):**
  1. Perintah `npx prisma migrate dev --name init` berhasil membuat 9 tabel beserta index dan unique constraint tanpa error.
  2. Perintah `npx prisma db seed` berhasil mengisi:
     - 3 akun pengguna (`seller1@hearts.id`, `buyer1@hearts.id`, `curator.london@hearts.id`) dengan password hash `bcrypt` (`password123`) dan saldo awal `Hearts Pay` Rp2.500.000.
     - 8 produk preloved (6 berstatus `AVAILABLE` reguler, 1 `Timed Vintage Drop` yang rilis 15 menit dari sekarang, dan 1 barang yang sudah memiliki rantai `Block #0` $\rightarrow$ `Block #1` $\rightarrow$ di-*Relist* kembali).
     - 5 titik *Safe COD Spot* dan 2 data awal *Saran & Kesan PAM*.

### Milestone 2: Complete REST API (Auth, Escrow, Relist, AI, & Game)
- **Prompt untuk Agent:** *"Baca `PRD.md`. Kerjakan Milestone 2: implementasikan seluruh endpoint REST API di `backend/src/` sesuai Bagian 4, 5, dan 6."*
- **Acceptance Criteria (Selesai jika):**
  1. Server berjalan di `npm run dev` dan lolos uji skenario berikut:
     - Login mengembalikan JWT dan menyimpan `tokenHash` SHA-256 di `user_sessions`; Logout mengubah `isRevoked = true` dan menolak request berikutnya (`401`).
     - Checkout memotong saldo di dalam `$transaction`, mencatat `ESCROW_HOLD` di `wallet_transactions`, dan menolak pembelian kedua pada produk yang sama (`409 PRODUCT_UNAVAILABLE`).
     - Complete order mencairkan dana ke penjual (`ESCROW_RELEASE`) dan mencetak `Block #1` yang lolos verifikasi `GET /api/blockchain/:productId/verify` (`status: "VERIFIED"`).
     - Mengubah 1 angka pada kolom `price_idr` di tabel `blockchain_ledgers` secara manual menyebabkan endpoint verify mengembalikan `isValid: false, status: "TAMPERED"`.

### Milestone 3: Flutter Core, Encrypted Hive, Biometric Auth, & 5-Tab Shell
- **Prompt untuk Agent:** *"Baca `PRD.md` dan pedoman desain `DESIGN.md`. Kerjakan Milestone 3: inisialisasi Flutter di `mobile/`, buat Design System `app_theme.dart` (sesuai spesifikasi token warna, tipografi, dan komponen `DESIGN.md`), `hive_service.dart` (AES-256 tanpa codegen), `biometric_service.dart`, layar Login/Register, dan kerangka 5 Tab `BottomNavigationBar`."*
- **Acceptance Criteria (Selesai jika):**
  1. `flutter analyze` bebas dari *error* kompilasi dan `MainActivity` sudah berupa `FlutterFragmentActivity`.
  2. Pengguna dapat Login, mengaktifkan toggle Biometrik, menutup aplikasi, dan masuk kembali menggunakan sensor Biometrik.
  3. Saat Wi-Fi/Data dimatikan, *Offline Mode Banner* muncul di atas layar tanpa membuat aplikasi *crash*.

### Milestone 4: C2C Catalog, 4 Currencies, 4 Timezones, Escrow, & Relist UI
- **Prompt untuk Agent:** *"Baca `PRD.md`. Kerjakan Milestone 4: implementasikan Tab 1 (Explore, Detail, Checkout), Tab 3 (+ Sell), dan manajemen pesanan/Escrow/Relist di Tab 5."*
- **Acceptance Criteria (Selesai jika):**
  1. Mengubah *currency selector* (`IDR, USD, GBP, EUR`) secara instan mengubah seluruh harga di katalog dan halaman detail.
  2. Produk *Timed Vintage Drop* menampilkan waktu rilis akurat dalam **WIB, WITA, WIT, dan London** (menggunakan paket `timezone` `Europe/London`) serta menolak *checkout* sebelum waktu rilis tiba.
  3. Menambah produk ke *Wishlist* dan *Cart* tetap dapat dilihat dan dihapus saat perangkat dalam *Airplane Mode* (dibaca dari `Hive`).
  4. Alur penuh *Top-Up* $\rightarrow$ *Checkout Escrow* $\rightarrow$ *Complete* (atau *Cancel/Refund*) $\rightarrow$ *One-Click Relist* berjalan dari UI Flutter hingga memperbarui kartu *Digital Garment Passport*.

### Milestone 5: 2 Sensors, LBS Map, AI Gemini, Mini-Game, Notifications, & PAM Tab
- **Prompt untuk Agent:** *"Baca `PRD.md`. Kerjakan Milestone 5: implementasikan Tab 2 (LBS Map, Shake Roulette, AI Stylist, Mini-Game Thrift Catch), efek Gyroscope pada Detail/Passport, Local Notifications, dan Tab 4 (Saran & Kesan PAM)."*
- **Acceptance Criteria (Selesai jika):**
  1. **Sensor 1 & 2:** Menggoyangkan HP di *Shake Roulette* memunculkan produk acak; memiringkan HP di halaman detail menggeser gambar & kilau hologram pada kartu *Blockchain*.
  2. **LBS Map:** Peta OpenStreetMap menampilkan lokasi pengguna, marker penjual dengan jarak km *Haversine*, dan marker *Safe COD Spot*.
  3. **AI & LLM:** Tombol *Generate AI* di Tab 3 mengisi deskripsi & *tags* otomatis; *AI Stylist* di Tab 2 membalas konsultasi *outfit* beserta rekomendasi produk katalog.
  4. **Mini-Game & Notifikasi:** Bermain 30 detik dan mengklaim skor $\ge 100$ menghasilkan voucher diskon valid yang memunculkan notifikasi di *status bar* HP dan memotong harga saat *checkout*.
  5. **Tab 4 (PAM) & Tab 5 (Profil):** Input *Saran & Kesan PAM* tersimpan di Hive saat *offline* dan tersinkronisasi ke PostgreSQL saat *online*; ganti foto profil dan tombol *Logout* berfungsi sempurna.

---

## 9. Functional Requirements Master Index & Milestone Traceability (FR-01 to FR-41)

Tabel referensi mandiri (*self-contained*) ini memastikan setiap kode **FR-01 s.d. FR-41** dari dokumen akademik SRS terpetakan langsung ke komponen teknis dan *Milestone* di dalam `PRD.md` ini:

| Kode FR | Nama Kebutuhan Fungsional | Endpoint / Komponen Teknis Terkait | Target Milestone |
| :--- | :--- | :--- | :--- |
| **FR-01** | Registrasi Akun dengan Enkripsi Bcrypt | `POST /api/auth/register` (`bcrypt` cost 10) | M2 (API) & M3 (UI) |
| **FR-02** | Login Kredensial & Pencatatan Sesi Server | `POST /api/auth/login` + Tabel `user_sessions` (`tokenHash`) | M2 (API) & M3 (UI) |
| **FR-03** | Penyimpanan Sesi Terenkripsi di Perangkat | `flutter_secure_storage` (JWT & Kunci AES Hive) | M3 |
| **FR-04** | Otentikasi Biometrik (Fingerprint & Face ID) | `local_auth` (`BiometricService` saat buka app & checkout) | M3 & M4 |
| **FR-05** | Logout & Pencabutan Sesi Server | `POST /api/auth/logout` (`isRevoked = true` + hapus storage) | M2 (API) & M3 (UI) |
| **FR-06** | Manajemen Wishlist & Keranjang Luring via Hive | `wishlist_cart_box` (`HiveAesCipher` AES-256) | M3 (Init) & M4 (UI) |
| **FR-07** | Singgahan Katalog, Kurs, & Riwayat Pencarian | `catalog_cache_box` (Cache 20 produk, kurs, & keyword) | M3 (Init) & M4 (UI) |
| **FR-08** | Sinkronisasi Otomatis Data Lokal ke Server | `sync_service.dart` (`connectivity_plus` listener) | M4 & M5 |
| **FR-09** | Resolusi Konflik Sinkronisasi Keranjang Belanja | `POST /api/products/sync-cart` (Tandai `SOLD OUT` di Hive) | M2 (API) & M4 (UI) |
| **FR-10** | Pembuatan Listing Produk Preloved Baru | `POST /api/products` (`SellProductScreen`) | M2 (API) & M4 (UI) |
| **FR-11** | Kompresi & Pengunggahan Berkas Gambar | `flutter_image_compress` ($\le 500\text{ KB}$) + `multer` `/uploads` | M2 (API) & M4 (UI) |
| **FR-12** | Pencarian Kata Kunci Langsung (Full-Text Search) | `GET /api/products?search=` + Debounce 400ms | M2 (API) & M4 (UI) |
| **FR-13** | Pemilihan & Penyaringan Berlapis (Multi-Filter) | `GET /api/products?category=&size=&sort=` | M2 (API) & M4 (UI) |
| **FR-14** | Dompet Internal & Simulasi Isi Saldo (Hearts Pay) | `POST /api/users/wallet/topup` + `WalletTransaction` | M2 (API) & M4 (UI) |
| **FR-15** | Checkout Pesanan & Penahanan Dana Escrow | `POST /api/orders/checkout` (`ESCROW_HOLD`) | M2 (API) & M4 (UI) |
| **FR-16** | Penguncian Waktu Server & Anti-Pembelian Ganda | Validasi `dropTimeUtc` + `prisma.$transaction` (`updateMany`) | M2 (API) & M4 (UI) |
| **FR-17** | Konfirmasi Penerimaan Barang & Pencairan Dana | `POST /api/orders/:id/complete` (`ESCROW_RELEASE`) | M2 (API) & M4 (UI) |
| **FR-18** | Pembatalan Pesanan & Pengembalian Dana Otomatis | `POST /api/orders/:id/cancel` (`ESCROW_REFUND`) | M2 (API) & M4 (UI) |
| **FR-19** | Penjualan Kembali Satu Klik (One-Click Relist) | `POST /api/products/:id/relist` (`productId` tetap) | M2 (API) & M4 (UI) |
| **FR-20** | Konversi Mata Uang Terpadu (IDR, USD, GBP, EUR) | `GET /api/utils/meta` + `currency_converter.dart` | M3 (Util) & M4 (UI) |
| **FR-21** | Konversi Zona Waktu Timed Drop (WIB, WITA, WIT, London) | Paket `timezone` (`Asia/Jakarta`, `Makassar`, `Jayapura`, `Europe/London`) | M3 (Util) & M4 (UI) |
| **FR-22** | Kalkulator Simulasi Lelang & Kurasi Lintas Negara | `CrossBorderCalculatorSheet` (Simulasi 4 Kurs & 4 Waktu) | M4 |
| **FR-23** | Sensor Accelerometer: Shake-to-Thrift Roulette | `accelerometerEventStream` ($\ge 15\text{ m/s}^2$) + `GET /api/products/random-roulette` | M2 (API) & M5 (UI) |
| **FR-24** | Sensor Gyroscope: Tilt-to-Inspect & Hologram | `gyroscopeEventStream` pada foto detail & kartu Passport | M4 |
| **FR-25** | Deteksi Koordinat GPS & Jarak Haversine | `geolocator` + `haversine.util.js` (`distanceKm`) | M1/M2 & M5 (UI) |
| **FR-26** | Peta Interaktif Radar Penjual & Titik Temu COD | `flutter_map` (OpenStreetMap) + `cod_spots.js` | M1/M2 & M5 (UI) |
| **FR-27** | Pembuatan Deskripsi Otomatis Penjual (AI Generator) | `POST /api/ai/generate-listing` (`@google/genai` + fallback) | M2 (API) & M4 (UI) |
| **FR-28** | Asisten Konsultasi Busana (AI Personal Stylist) | `POST /api/ai/stylist-chat` (Konteks katalog + Gemini) | M2 (API) & M5 (UI) |
| **FR-29** | Pencetakan Blok Awal Produk (Genesis Block #0) | `createGenesisBlockData` saat `POST /api/products` | M1/M2 & M4 (UI) |
| **FR-30** | Pencetakan Blok Perpindahan Kepemilikan (Block #n) | Dicetak saat `POST /api/orders/:id/complete` | M2 (API) & M4 (UI) |
| **FR-31** | Verifikasi Integritas Rantai Blok (Verify Chain) | `GET /api/blockchain/:productId/verify` (`VERIFIED`/`TAMPERED`) | M1/M2 & M4 (UI) |
| **FR-32** | Vintage Mystery Vault / Gacha Unboxing Game | Gyro/Touch dial combo + 3 Tier Rarity Drop di Tab 2 | M5 |
| **FR-33** | Penukaran Hadiah Mystery Vault (Voucher & Badge) | `POST /api/game/start` & `POST /api/game/claim-reward` | M2 (API) & M5 (UI) |
| **FR-34** | Pembatasan Kuota Vault Harian & Anti-Exploit | 1 Tiket Vault / Hari WIB, Verifikasi Token Sesi Server | M2 (API) & M5 (UI) |
| **FR-35** | Notifikasi Pengingat Jadwal Timed Vintage Drop | `NotificationService.scheduleDropNotification` (-5 menit) | M3 (Init) & M4 (UI) |
| **FR-36** | Notifikasi Transaksi Escrow & Sertifikat Blockchain | `NotificationService.showInstantNotification` | M3 (Init), M4, & M5 |
| **FR-37** | Bilah Navigasi Bawah (Bottom Navigation Bar) 5 Menu | `MainNavScreen` (Explore, Hub, Jual, Saran PAM, Profil) | M3 |
| **FR-38** | Manajemen Profil Pengguna Bergambar | `PUT /api/users/profile` + `ProfileScreen` | M2, M3, & M4 |
| **FR-39** | Pengelolaan Saran & Kesan Mata Kuliah PAM | `pam_and_game_box` Hive + `POST /api/pam-feedback/sync` | M2 (API) & M5 (UI) |
| **FR-40** | Indikator Status Jaringan Daring & Luring | `ConnectivityProvider` + Global Offline Banner | M3 |
| **FR-41** | Riwayat Transaksi & Kartu Digital Garment Passport | `HologramPassportCard` di Detail Produk & Riwayat Pesanan | M4 |
| **FR-42** | Registrasi No. HP & Verifikasi OTP Pop-up Instan | `POST /api/auth/otp/send` + Local Push Notification + Zod Phone Regex | M6 |
| **FR-43** | Verifikasi Identitas Penjual (KYC KTP) via Gemini AI | `POST /api/users/kyc/verify` (AI OCR KTP) + Centang Biru Penjual | M6 |
| **FR-44** | Pemulihan Akun & Lupa Kata Sandi via OTP | `POST /api/auth/password/reset` (Verifikasi OTP 6 digit) | M6 |
| **FR-45** | Manajemen Perubahan Kata Sandi Akun | `POST /api/auth/change-password` (Verifikasi kata sandi lama & hashing baru) | M6 |
| **FR-46** | In-App C2C Chat Engine Langsung Pembeli-Penjual | `GET/POST /api/chat` + Tabel `conversations` & `messages` | M6 |
| **FR-47** | Negosiasi & Tawar Harga Produk (Make an Offer) | Endpoint tawaran harga di chat + tombol "Terima/Tolak" penjual | M6 |
| **FR-48** | Buku Alamat Terintegrasi API Wilayah Indonesia | Free Open API Emsifa (Provinsi, Kota, Kecamatan) + Kode Pos | M6 |
| **FR-49** | Kurir Logistik Multi-Opsi & Estimasi Ongkir Jarak | Kalkulasi JNE, SiCepat, atau COD Lokal pada `CheckoutSheet` | M6 |
| **FR-50** | Siklus Pengiriman Resi & Status Lengkap Escrow | Transisi `PAID_IN_ESCROW` $\to$ `SHIPPED` (Input Resi) $\to$ `COMPLETED` | M6 |
| **FR-51** | Payment Gateway Simulator (QRIS Scannable & VA) | Integrasi QRServer API + Virtual Account BCA/Mandiri + Timer 15m | M6 |
| **FR-52** | Pusat Resolusi Komplain & Pembekuan Escrow | Tombol `Ajukan Sengketa` saat barang cacat $\to$ Status `DISPUTED` | M6 |
| **FR-53** | Ulasan & Reputasi Bintang Transaksi C2C | Rating 1-5 bintang + komentar ulasan penjual pasca pesanan selesai | M6 |
| **FR-54** | Animasi Roda Putar Roulette Hibrida & Haptic | Wheel of Fortune grafis + haptic tick + tombol putar manual | M6 |
| **FR-55** | Shader Hologram 3D Reflektif Garment Passport | Transformasi matriks 3D & efek foil gradien saat HP dimiringkan | M6 |
| **FR-56** | Notifikasi Penurunan Harga (Price Drop Alert) | Push notification otomatis ke semua akun yang me-wishlist produk | M6 |
| **FR-57** | Tawar Balik (Counter-Offer) & Filter Lowball | Penjual tawar balik + auto-decline tawaran di bawah ambang batas | M6 |
| **FR-58** | Beli Borongan Hemat Ongkir (Bundle & Save) | Multi-item checkout dari 1 seller: 1x ongkir + diskon kombo 10% | M6 |
| **FR-59** | Bukti Pengepakan Sebelum Kirim (Packing Proof) | Wajib unggah 1 foto paket terbungkus sebelum input nomor resi | M6 |
| **FR-60** | Mode Libur Toko Penjual (Seller Vacation Mode) | Sakelar profil: bekukan tombol checkout sementara + pengumuman | M6 |

---

## 10. Milestone 6: Real-World C2C Marketplace Maturity & Trust Architecture (FR-42 to FR-60)

Bagian ini mendefinisikan spesifikasi detail dari **19 Kebutuhan Fungsional Lanjutan (FR-42 s.d. FR-60)** yang mengangkat aplikasi dari prototype akademik menjadi **Marketplace C2C Nyata** berstandar industri dengan pilar *Trust, Safety, Communication, dan Humanized Experience*.

### 10.1 Pilar Kepercayaan & Identitas (Trust & Identity)
- **FR-42 (Registrasi No. HP & OTP Push Simulator):**
  - Input form pendaftaran mewajibkan nomor ponsel berformat Indonesia (`+62` atau `08...`).
  - Saat pendaftaran, backend men-generate 6-digit cryptographic OTP acak dengan masa berlaku 5 menit.
  - Untuk kenyamanan uji coba di perangkat fisik tanpa biaya SMS gateway berbayar, OTP ditembakkan langsung ke layar ponsel penguji via `NotificationService.showInstantNotification` ("*Kode OTP Verifikasi Hearts Collective Anda: XXXXXX*").
- **FR-43 (Verifikasi Seller KYC via Gemini AI Vision):**
  - Penjual dapat mengunggah foto kartu identitas (KTP/Passport) di tab Profil.
  - Backend memanggil Google Gemini Vision (`@google/genai`) untuk mengekstrak dan memverifikasi keabsahan dokumen (deteksi NIK dan nama).
  - Akun yang terverifikasi mendapatkan **Trust Badge "Centang Biru / Verified Seller"** di profil dan kartu katalog produk.
- **FR-44 (Lupa Kata Sandi & Pemulihan Akun via OTP):**
  - Alur reset password di LoginScreen: Masukkan email/no HP/username $\to$ terima OTP $\to$ input kata sandi baru $\to$ perbarui hash bcrypt di database.
- **FR-45 (Manajemen Perubahan Kata Sandi Akun):**
  - Pengguna terautentikasi dapat mengubah kata sandi lama secara mandiri melalui menu profil dengan proteksi verifikasi `bcrypt.compare` dan pembaharuan hash kata sandi baru.

### 10.2 Pilar Komunikasi & Transaksi C2C (Communication & Negotiation)
- **FR-46 (In-App C2C Chat Engine):**
  - Pembeli dapat mengetuk tombol *"Tanya Penjual"* di `ProductDetailScreen` untuk langsung membuka ruang percakapan dengan penjual barang tersebut.
  - Riwayat obrolan tersimpan persisten di PostgreSQL (`ChatConversation` & `ChatMessage`).
  - Menampilkan ringkasan kartu produk di bagian atas obrolan (*pinned product preview*), timestamp pesan, dan badge jumlah pesan belum dibaca.
- **FR-47 (Fitur Tawar Menawar Harga / Make an Offer):**
  - Di dalam ruang obrolan, pembeli dapat mengirimkan tawaran harga resmi (misal: Produk Rp 500.000 ditawar Rp 420.000).
  - Penjual memiliki tombol aksi interaktif: *"Terima Tawaran"* atau *"Tolak"*.
  - Jika diterima, status pesanan dapat langsung diarahkan ke *Checkout Sheet* dengan harga diskon yang telah disepakati.

### 10.3 Pilar Logistik & Pengiriman Manusiawi (Logistics & Shipping)
- **FR-48 (Buku Alamat Terintegrasi API Wilayah Indonesia):**
  - Mengintegrasikan API Publik terbuka bebas biaya (`https://emsifa.github.io/api-wilayah-indonesia/`).
  - Pembeli memilih Provinsi $\to$ Kabupaten/Kota $\to$ Kecamatan secara bertingkat, lalu memasukkan alamat jalan detail dan kode pos.
  - Alamat pengiriman tersimpan di database dan otomatis terpilih saat checkout.
- **FR-49 (Kurir Logistik Multi-Opsi & Dynamic Shipping Cost):**
  - Pada `CheckoutSheet`, pembeli dapat memilih jenis pengiriman:
    1. *Reguler (JNE / SiCepat)*: Estimasi 2-3 hari.
    2. *Instant / Same-Day (GoSend / GrabExpress)*: Untuk seller dalam satu kota.
    3. *Safe COD / Local Pickup*: Gratis ongkir, bertransaksi di Safe COD Spot terverifikasi LBS.
  - Ongkos kirim otomatis ditambahkan ke total kalkulasi pembayaran escrow.
- **FR-50 (Siklus Pengiriman Resi & Lifecycle Escrow Lengkap):**
  - Transisi status transaksi diperjelas menjadi 4 tahap aman:
    1. `PAID_IN_ESCROW`: Pembeli telah membayar, dana ditahan di Hearts Pay Escrow.
    2. `SHIPPED`: Penjual menginput nomor resi pengiriman kurir (misal: `JNE-8829104921`).
    3. `COMPLETED`: Pembeli menerima barang dan menekan *"Konfirmasi Terima Barang"*, dana escrow dicairkan ke saldo penjual (`ESCROW_RELEASE`) dan Blok Kepemilikan Blockchain dicetak.
    4. `DISPUTED`: Pembeli melaporkan barang tidak sesuai sebelum batas waktu konfirmasi.

### 10.4 Pilar Transparansi Finansial & Perlindungan Pembeli
- **FR-51 (Payment Gateway Simulator dengan Scannable QRIS & Virtual Account):**
  - Alur Top-Up dompet Hearts Pay tidak lagi otomatis masuk begitu saja, melainkan memunculkan antarmuka simulator payment gateway:
    - *QRIS Dinamis*: Dihasilkan via API QRServer publik dengan payload nominal asli yang dapat di-scan aplikasi e-wallet.
    - *Virtual Account (BCA / Mandiri / BRI)*: Menampilkan nomor VA 16-digit unik dengan tombol copy clipboard dan batas waktu pembayaran 15 menit.
    - Tombol *"Simulasikan Pembayaran Berhasil"* untuk menguji alur verifikasi webhook.
- **FR-52 (Pusat Resolusi Sengketa / Dispute Management):**
  - Jika barang yang diterima rusak, palsu, atau tidak terkirim, pembeli dapat mengetuk *"Ajukan Komplain"*.
  - Status pesanan berubah menjadi `DISPUTED`, dana escrow otomatis dibekukan dan tidak dapat dicairkan penjual sampai ada kesepakatan solusi (retur atau refund otomatis `ESCROW_REFUND`).
- **FR-53 (Sistem Ulasan & Reputasi Bintang C2C):**
  - Setelah pesanan berstatus `COMPLETED`, pembeli dapat memberikan rating 1-5 bintang beserta foto dan ulasan testimoni kondisi preloved.
  - Skor reputasi toko penjual (misal: ⭐ 4.9 / 5.0) ditampilkan secara transparan di profil penjual dan halaman produk.

### 10.5 Pilar Ergonomi Sensor & Estetika Gamifikasi
- **FR-54 (Animasi Roda Putar Roulette Hibrida & Haptic Feedback):**
  - Fitur Thrift Roulette kini menampilkan visual roda keberuntungan (*Wheel of Fortune*) yang berputar mulus.
  - Pengguna memiliki dua opsi: menggoyang ponsel (*shake sensor*) ATAU menekan tombol *"Putar Roda"* secara manual.
  - Terdapat efek haptic vibration (getaran mikro) di setiap putaran sektor roda.
- **FR-55 (Hologram Paspor Digital 3D Reflektif):**
  - Kartu *Digital Garment Passport* dilengkapi shader gradien holografik yang merespons perubahan sudut kemiringan ponsel via sensor giroskop secara dinamis, menciptakan ilusi optik stiker otentikasi mewah anti-pemalsuan.

### 10.6 Pilar Kedewasaan Ekosistem C2C Nyata (Maturity & Retention)
- **FR-56 (Price Drop Alert ke Pemegang Wishlist):**
  - Di pasar preloved, pembeli kerap menyimpan pakaian incaran di Wishlist sambil menunggu penjual menurunkan harga.
  - Ketika penjual mengedit harga jual barang menjadi lebih murah (`newPrice < oldPrice`), backend otomatis memicu notifikasi push instan (`NotificationService.showInstantNotification`) kepada seluruh pengguna yang menyimpan produk tersebut di `wishlist_cart_box`: *"🔥 Penurunan Harga! [Judul Barang] turun harga menjadi [Harga Baru]!"*.
- **FR-57 (Fitur Tawar Balik / Counter-Offer & Auto-Decline Lowball):**
  - Di ruang obrolan C2C, penjual tidak hanya memiliki opsi menerima atau menolak tawaran pembeli, tetapi dapat mengirimkan **Tawar Balik (Counter-Offer)** secara resmi (misal: Tawaran Rp 400.000 ditawar balik menjadi Rp 430.000).
  - Penjual juga dapat mengaktifkan proteksi filter *Auto-Decline Lowball* di form produk: tawaran yang berada di bawah ambang batas (misal: $<70\%$ harga asli) otomatis ditolak sistem dengan pesan ramah agar penjual tidak diganggu oleh tawaran tidak realistis.
- **FR-58 (Beli Borongan Hemat Ongkir / Bundle & Save):**
  - Pembeli yang menambahkan lebih dari satu item pakaian dari penjual yang sama ke dalam keranjang dapat melakukan checkout sekaligus (*Bundle Checkout*).
  - Sistem otomatis menggabungkan pengiriman menjadi 1 kali ongkir tunggal (bukan dihitung terpisah per item) serta memberikan diskon apresiasi borongan otomatis sebesar 10% dari total belanjaan.
- **FR-59 (Bukti Pengepakan Sebelum Pengiriman / Packing Proof Safeguard):**
  - Untuk memitigasi sengketa klaim sepihak *"barang rusak saat sampai padahal kurir yang membanting"* atau tuduhan barang cacat dari awal, penjual diwajibkan mengunggah 1 foto bukti paket yang sudah dibungkus rapi dengan nomor resi tertempel sebelum status pesanan dapat dipindahkan ke `SHIPPED`.
  - Foto bukti pengepakan ini tersimpan aman di pesanan dan dapat diakses bersama oleh pembeli dan pusat resolusi sengketa.
- **FR-60 (Mode Libur Toko Penjual / Seller Vacation Mode):**
  - Karena penjual C2C adalah individu perorangan yang bisa memiliki kesibukan pribadi (ujian, liburan, sakit), penjual dapat mengaktifkan toggle *"Mode Libur"* di profil.
  - Saat aktif, tombol *Checkout* dan *Tawar Harga* pada seluruh barang milik penjual tersebut dinonaktifkan sementara dengan spanduk informasi: *"Penjual sedang libur sementara dan akan kembali melayani pesanan segera"*. Listing tetap dapat dilihat dan di-wishlist oleh calon pembeli.

---

## 11. Milestone 6 Extended: Complete Marketplace Polish & Production Grade (FR-61 to FR-70)

### 11.1 Functional Requirements (FR-61 to FR-70)
- **FR-61 (Multi-Image Product Gallery & Interactive Full-Screen Pinch-to-Zoom):**
  - Penjual dapat mengunggah hingga 5 foto pakaian (Tampak Depan, Belakang, Tag/Label Keaslian, dan Detail Minus/Cacat).
  - Skema database `Product` mendukung array string foto `imageUrls String[]` dengan fallback kompatibilitas ke `imageUrl`.
  - Di halaman detail produk, gambar ditampilkan dalam format carousel slider horizontal dengan dot indicator pagination.
  - Mengetuk gambar membuka interactive fullscreen image viewer berlatar hitam pekat dengan gestur *pinch-to-zoom*, *pan*, *double-tap to reset*, dan swipe antar foto secara mulus.
- **FR-62 (Sanitasi Katalog, Sold Out Masking, & Self-Purchase Lock):**
  - Query eksplorasi katalog (`GET /api/products`) secara bawaan memfilter hanya barang dengan `status: 'AVAILABLE'`.
  - Jika produk berstatus `IN_ESCROW` atau `SOLD` dibuka via tautan langsung/riwayat, antarmuka wajib menampilkan overlay gelap dan badge tegas *"TERJUAL / SOLD OUT"*.
  - Validasi ketat mencegah penjual membeli barang dagangannya sendiri (`sellerId !== buyerId`). Tombol "Beli Sekarang" diganti menjadi tombol *"Kelola Barang Jualan Anda"*.
- **FR-63 (Etalase Penjual & Manajemen Penuh Barang Dagangan / My Listings CRUD):**
  - Menu khusus *"Barang Jualan Saya"* yang dapat diakses langsung dari Tab Profil.
  - Menampilkan daftar produk yang diunggah pengguna dengan 3 filter status: *Aktif (Tersedia)*, *Sedang Dalam Transaksi (In Escrow)*, dan *Terjual (Sold)*.
  - Penjual dapat melakukan aksi edit harga & deskripsi (`PUT /api/products/:id`) atau tarik/hapus listing (`DELETE /api/products/:id` — hanya berlaku jika status masih `AVAILABLE`).
- **FR-64 (Edit Profil Lengkap & Buku Alamat Mandiri / Address Book):**
  - Dialog modal *"Ubah Profil"* di `profile_screen.dart` untuk memperbarui Nama Lengkap, Nomor WhatsApp, dan Bio profil pengguna (`PUT /api/users/profile`).
  - Halaman manajemen *"Daftar Alamat Saya"* mandiri di Profil, memungkinkan pengguna menambah, mengubah, menghapus, dan memilih alamat pengiriman utama.
- **FR-65 (Interactive Courier Tracking Timeline & Auto-Release Escrow Timer):**
  - Mengetuk nomor resi pengiriman (oleh pembeli maupun penjual) membuka bottom sheet *"Status Pelacakan Kurir Interaktif"* dengan visual step indicator tahapan logistik (*Drop Point* -> *Sorting Hub* -> *Kurir Mengantar* -> *Paket Diterima*).
  - Penghitung waktu mundur otomatis (*Auto-Release Countdown* 2x24 jam): Jika pesanan sudah berstatus `SHIPPED` dan pembeli tidak mengajukan komplain dalam 48 jam, sistem otomatis mencairkan dana escrow ke dompet penjual.
- **FR-66 (Peta LBS Radar Visual dengan Radius Transparan):**
  - Peta OpenStreetMap di Tab Hub dilengkapi layer `CircleLayer` berwarna biru transparan (`Color(0x331D9BF0)`) dengan garis tepi halus di sekeliling koordinat GPS pengguna.
  - Pilihan jangkauan radius interaktif (5 km, 10 km, 25 km, atau Semua Area).
  - Marker titik lokasi pengguna memiliki efek animasi berdenyut (*pulsing blue dot*).
- **FR-67 (Tarik Saldo Dompet Hearts Pay / Wallet Withdrawal):**
  - Penjual yang telah mengumpulkan saldo Hearts Pay dapat mencairkan dana ke Rekening Bank (BCA, Mandiri, BRI, BNI) atau E-Wallet (GoPay, OVO).
  - Backend mencatat mutasi debit `type: 'WITHDRAWAL'` dengan nomor rekening tujuan dan mengurangi saldo penjual secara real-time.
- **FR-68 (Layanan Otentikasi & Verifikasi Kode OTP Instan):**
  - Backend menghasilkan kode OTP numerik 6-digit aman secara kriptografis (`crypto.randomInt`) dengan masa berlaku 5 menit yang terisolasi per nomor HP/email/username dan tujuan penggunaan (Registrasi atau Pemulihan Akun).
  - Terintegrasi langsung dengan Flutter Local Notifications di perangkat seluler untuk pengujian dan verifikasi instan.
- **FR-69 (Pusat Notifikasi Terpadu / Notification Center):**
  - Ikon Lonceng di AppBar dengan penanda lencana merah angka belum dibaca (*unread count badge*).
  - Notifikasi terarsip rapi ke dalam 3 tab: *Transaksi* (Status Escrow, Resi Diinput, Dana Cair), *Tawaran & Chat* (Nego Masuk), dan *Promo/Drop* (Penurunan Harga di Wishlist).
- **FR-70 (Stabilisasi Wheel of Fortune & Jaminan Pop-up Hadiah):**
  - Perbaikan alur putaran roda roulette agar tidak pernah terjadi deadlock atau dialog gagal muncul.
  - Jika katalog online sedang kosong atau terjadi timeout jaringan, sistem otomatis beralih ke kurasi lokal (*offline fallback*) sehingga modal kartu pemenang selalu muncul di akhir putaran.

### 11.2 Non-Functional Requirements (NFR-11 to NFR-13)
- **NFR-11 (Media Optimization & Memory Safety):** Penanganan galeri multi-foto di perangkat Android RAM rendah wajib menggunakan memory-efficient thumbnail caching dan dispose controller otomatis untuk mencegah out-of-memory crash (OOM).
- **NFR-12 (Concurrency & Atomic Transaction Safety):** Seluruh transaksi pemesanan dan checkout multi-item wajib diisolasi menggunakan `prisma.$transaction` dengan tingkat isolasi serializable agar tidak ada 2 pembeli yang bisa men-checkout item pakaian yang sama secara bersamaan.
- **NFR-13 (OTP Verification Security & SLA):** Validasi kode OTP wajib memverifikasi kesesuaian target, masa kedaluwarsa 5 menit, dan status pemakaian (`isUsed`), serta langsung menganulir kode-kode sebelumnya untuk target dan tujuan yang sama guna mencegah replay attack.


