# PRD.md — Hearts Collective (C2C Preloved Fashion Marketplace)
> **Document Version:** 3.0 (FR/NFR disinkronkan dengan implementasi aktual)  
> **Target Stack:** Flutter (Android/iOS) + Node.js (Express) + PostgreSQL + Prisma ORM + Hive (AES-256 Local DB) + Cloudinary + Google Gemini  
> **Strict Architectural Rule:** ZERO FIREBASE (Do NOT use Firebase Auth, Firestore, FCM, or Firebase Storage).
>
> **Catatan versi 3.0:** Bagian 9–11 adalah sumber kebenaran kebutuhan fungsional (FR-01–FR-81) dan non-fungsional (NFR-01–NFR-13). Bagian 1–8 masih menggambarkan arsitektur awal; lihat Lampiran 12.6 untuk selisihnya.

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

## 9. Functional Requirements Master Index (FR-01 s.d. FR-81)

Tabel referensi mandiri ini memetakan setiap FR ke komponen teknis, bukti implementasi di repositori, dan statusnya pada kode saat ini. Status yang dipakai:

- **Implementasi** — berjalan penuh dari UI sampai database.
- **Sebagian** — berjalan, tetapi cakupannya lebih sempit daripada klaim awal (lihat catatan).
- **Dihapus** — tidak lagi ada di kode dan digantikan fitur lain (lihat Lampiran 12.2).

Milestone merujuk pada Bagian 8 (M1–M5) dan milestone lanjutan (M6 = kedewasaan marketplace, M7 = lelang, admin, dan hardening).

### 9.1 Pilar Autentikasi, Identitas & Keamanan Akun (FR-01 – FR-08)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-01** | Registrasi Akun dengan Verifikasi OTP | `POST /api/auth/otp/send`, `POST /api/auth/register` (`otpCode` wajib) | `auth.routes.js`, tabel `otp_codes`, `register_screen.dart` | Implementasi | M6 |
| **FR-02** | Login Kredensial & Pencatatan Sesi Server | `POST /api/auth/login` (`identifier` = email/username/phone) | `user_sessions.token_hash` (SHA-256), `auth.middleware.js` | Implementasi | M2 |
| **FR-03** | Penyimpanan Sesi Terenkripsi di Perangkat | `flutter_secure_storage` (JWT + kunci AES Hive) | `hive_service.dart`, `auth_provider.dart` | Implementasi | M3 |
| **FR-04** | Otentikasi Biometrik (Fingerprint / Face ID) | `local_auth` saat buka aplikasi & otorisasi checkout | `biometric_service.dart`, `checkout_sheet.dart` | Implementasi | M3 |
| **FR-05** | Logout & Pencabutan Sesi Server | `POST /api/auth/logout` (`isRevoked = true`) | `auth.routes.js`, pembersihan box Hive per user | Implementasi | M2 |
| **FR-06** | Pemulihan Akun & Lupa Kata Sandi via OTP | `POST /api/auth/password/reset` (OTP `purpose = RESET_PASSWORD`) | `forgot_password_sheet.dart`, OTP 6 digit berlaku 5 menit | Implementasi | M6 |
| **FR-07** | Perubahan Kata Sandi Mandiri | `POST /api/auth/change-password` (`bcrypt.compare` sandi lama) | `change_password_sheet.dart` | Implementasi | M6 |
| **FR-08** | Verifikasi Identitas Penjual (KYC) via Gemini Vision | `POST /api/users/kyc/verify`, dokumen disimpan privat di Cloudinary | `kyc_sheet.dart`, `kycDocumentPublicId`, badge centang biru di katalog | Implementasi | M6 |

### 9.2 Pilar Profil, Alamat & Reputasi (FR-09 – FR-12)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-09** | Manajemen Profil Bergambar (Nama, Avatar, WhatsApp, Bio) | `PUT /api/users/profile` (multipart `avatar`) | `edit_profile_dialog.dart`, transformasi Cloudinary 400×400 face-crop | Implementasi | M6 |
| **FR-10** | Mode Libur Toko Penjual (Vacation Mode) | `PUT /api/users/profile` (`isVacationMode`, `vacationMessage`) + guard checkout & tawar | `order.routes.js` (checkout, bundle), `chat.routes.js` (offer), banner di detail produk | Implementasi | M6 |
| **FR-11** | Buku Alamat Terintegrasi API Wilayah Indonesia | `GET/POST/PUT/DELETE /api/users/addresses`, `PUT /api/users/addresses/:id/primary` | `address_service.dart` (Emsifa), model `UserAddress`, `address_management_screen.dart` | Implementasi | M6 |
| **FR-12** | Profil Publik Penjual & Reputasi | `GET /api/users/:id/public-profile`, `GET /api/users/:id/reviews` | `public_profile_screen.dart`, agregasi rating + `completedSales` + `buyerRiskFlag` | Implementasi | M7 |

### 9.3 Pilar Katalog, AI, Lokasi & Sensor (FR-13 – FR-27)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-13** | Pembuatan Listing Preloved + Genesis Block | `POST /api/products` (maks 5 foto `images`) | `sell_product_screen.dart`, `createGenesisBlockData` → `Block #0` | Implementasi | M4 |
| **FR-14** | Kompresi & Unggah Media | `flutter_image_compress` quality 75, `multer` batas 2MB, Cloudinary transform per field | `image_compress_util.dart`, `upload.middleware.js`, `config/cloudinary.js` | Sebagian (lihat 12.2) | M4 |
| **FR-15** | Galeri Multi-Foto + Pinch-to-Zoom | `PageView` + dot indicator + `InteractiveViewer` fullscreen | `product_detail_screen.dart` | Implementasi | M6 |
| **FR-16** | Pencarian Kata Kunci Multi-Kata | `GET /api/products?search=` (setiap token wajib muncul di title/description/styleTags) | `search_screen.dart`, `search_suggestions.dart`, riwayat di `catalog_cache_box` | Implementasi | M4 |
| **FR-17** | Penyaringan Berlapis & Pengurutan | `GET /api/products?category=&size=&sort=latest\|cheapest\|nearest` | `filter_sheet.dart`, `constants/productSizes.js`, grup ukuran per kategori | Implementasi | M4 |
| **FR-18** | AI Generator Deskripsi & Tag Listing | `POST /api/ai/generate-listing` | `ai.routes.js`, fallback deterministik bila Gemini gagal | Implementasi | M4 |
| **FR-19** | AI Estimasi Harga Berbasis Komparasi Katalog | `POST /api/ai/price-estimate` | `pricing.service.js` (median comparable, LLM hanya narasi) | Implementasi | M7 |
| **FR-20** | Pencarian Visual dengan Foto | `POST /api/ai/visual-search` (image embedding + cosine similarity) | `visualSearch.service.js`, `visual_search_screen.dart`, script `ai:index-embeddings` | Implementasi | M7 |
| **FR-21** | Sanitasi Katalog, Sold-Out Masking & Self-Purchase Lock | Filter default `status = AVAILABLE`, overlay `TERJUAL`, validasi `sellerId !== buyerId` | `product.routes.js`, `product_detail_screen.dart` | Implementasi | M6 |
| **FR-22** | Etalase & CRUD Barang Jualan | `GET /api/products/my-listings`, `PUT/DELETE /api/products/:id` | `my_listings_screen.dart`, `edit_listing_dialog.dart`, filter Aktif/In Escrow/Terjual | Implementasi | M6 |
| **FR-23** | Konversi 4 Mata Uang (Kurs Live) | `GET /api/utils/meta` (`fxRates`) | `currency_converter.dart`, cache kurs 30 menit dari `open.er-api.com` + fallback statis | Implementasi | M4 |
| **FR-24** | Konversi 4 Zona Waktu & Kalkulator Lintas Negara | Paket `timezone` (`Asia/Jakarta`, `Asia/Makassar`, `Asia/Jayapura`, `Europe/London`) | `time_converter.dart`, `cross_border_sheet.dart` | Implementasi | M4 |
| **FR-25** | Sensor Gyroscope: Tilt-to-Inspect & Hologram 3D | `gyroscopeEventStream()` pada foto & `Digital Garment Passport` | `product_detail_screen.dart` (Matrix4 + shader foil + fallback gesture) | Implementasi | M4/M6 |
| **FR-26** | Deteksi GPS, Jarak Haversine, Peta Radius & Titik COD | `geolocator`, `GET /api/products?lat=&lng=`, `GET /api/utils/safe-cod-spots` | `lbs_map_view.dart` (`CircleLayer` radius 5/10/25 km + pulsing dot), `haversine.util.js` | Implementasi | M5/M6 |
| **FR-27** | Timed Vintage Drop, Countdown & Remind Me | `isTimedDrop` + `dropTimeUtc`, validasi `DROP_NOT_STARTED` saat checkout | `countdown_text.dart`, `NotificationService.scheduleDropNotification` (−5 menit) | Implementasi | M4 |

### 9.4 Pilar Lelang C2C (FR-28 – FR-35)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-28** | Pengajuan Barang ke Sesi Lelang | `POST /api/products` (`saleMode = AUCTION`) → `POST /api/products/:id/request-auction` | `sell_product_screen.dart`, `auction_request_sheet.dart`, `Auction.status = PENDING` | Implementasi | M7 |
| **FR-29** | Review Admin, Penetapan Rare, Jadwal & Resubmit | `PATCH /api/admin/auctions/:id` (`approve`/`reject`/`update`), `POST /api/auctions/:id/resubmit` | `auction.service.js` (`MAX_AUCTION_RESUBMITS = 3`), `admin_auction_form_sheet.dart` | Implementasi | M7 |
| **FR-30** | Penawaran Publik (Bid) dengan Hold Dana | `POST /api/auctions/:id/bids` | `AuctionBid`, mutasi `AUCTION_HOLD` di `wallet_transactions`, `bid_sheet.dart` | Implementasi | M7 |
| **FR-31** | Anti-Sniping Extension | Bid masuk ≤ 2 menit sebelum tutup memperpanjang 2 menit | `auction.service.js` (`ANTI_SNIPING_WINDOW_MS`, `ANTI_SNIPING_EXTENSION_MS`) | Implementasi | M7 |
| **FR-32** | Penutupan Lelang & Batas Pembayaran | `finalizeAuction` → `PENDING_PAYMENT` + `paymentDeadlineUtc` 24 jam | `auction.service.js`, scheduler 30 detik | Implementasi | M7 |
| **FR-33** | Blacklist Pemenang Gagal Bayar | `expirePendingPayment` (`auctionDefaultCount`, `isAuctionBlacklisted`) | Blokir bid berikutnya → `AUCTION_BLACKLISTED`, penalti tampil di profil publik | Implementasi | M7 |
| **FR-34** | Checkout Pemenang Lelang ke Escrow | `POST /api/auctions/:id/checkout` | `auction_detail_screen.dart`, membuat `Order` + `ESCROW_HOLD` | Implementasi | M7 |
| **FR-35** | Riwayat Lelang & Riwayat Bid Pengguna | `GET /api/auctions/my-auctions`, `GET /api/auctions/my-bids` | `my_auctions_screen.dart`, `my_bids_tab.dart` | Implementasi | M7 |

### 9.5 Pilar Hearts Pay, Escrow & Blockchain (FR-36 – FR-46)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-36** | Simulasi Isi Saldo Dompet | `POST /api/users/wallet/topup` (Rp10.000 – Rp10.000.000) | `topup_sheet.dart`, mutasi `TOPUP` | Implementasi | M4 |
| **FR-37** | Penarikan Saldo ke Bank / E-Wallet | `POST /api/users/wallet/withdraw` (`BANK`/`EWALLET`) | `withdraw_sheet.dart`, mutasi `WITHDRAWAL` | Implementasi | M6 |
| **FR-38** | Riwayat Mutasi Saldo | `GET /api/users/wallet/transactions` | `ledger_transactions_sheet.dart`, model `WalletTransaction` | Implementasi | M4 |
| **FR-39** | Checkout Escrow & Anti-Race Condition | `POST /api/orders/checkout` di dalam `prisma.$transaction` + atomic `updateMany` | `order.routes.js`, `checkout_sheet.dart`, error `409 PRODUCT_UNAVAILABLE` | Implementasi | M4 |
| **FR-40** | Penukaran Voucher Mini-Game saat Checkout | `voucherCode` / `offerId` pada checkout | Validasi `GameReward.isClaimed`, diskon maksimum 25% harga produk | Implementasi | M5 |
| **FR-41** | Konfirmasi Terima, Pencairan Dana & Blok Kepemilikan Baru | `POST /api/orders/:id/complete` | Mutasi `ESCROW_RELEASE`, cetak `Block #(n+1)` | Implementasi | M4 |
| **FR-42** | Pembatalan Pesanan & Refund Otomatis | `POST /api/orders/:id/cancel` | Mutasi `ESCROW_REFUND`, voucher dikembalikan `isClaimed = false` | Implementasi | M4 |
| **FR-43** | Penjualan Kembali Satu Klik (Relist) | `POST /api/products/:id/relist` | `relist_dialog.dart`, validasi `NOT_LAST_BUYER` | Implementasi | M4 |
| **FR-44** | Checkout Borongan Hemat Ongkir (Bundle & Save) | `POST /api/orders/bundle-checkout` (minimal 2 produk satu penjual) | `bundle_checkout_sheet.dart`, `bundleId` + `bundleDiscountIdr` 10% | Implementasi | M6 |
| **FR-45** | Ongkir Multi-Kurir & Service Fee COD | `courierName`, `shippingCostIdr`, `serviceFeeIdr` pada checkout | `checkout_sheet.dart` (`CourierOption`: Reguler, Instant, Cargo, Safe COD), fee COD Rp5.000 | Sebagian (lihat 12.2) | M6 |
| **FR-46** | Verifikasi Integritas Rantai SHA-256 | `GET /api/blockchain/:productId/verify` | `blockchain.util.js`, status `VERIFIED` / `TAMPERED`, tombol di kartu Passport | Implementasi | M4 |

### 9.6 Pilar Logistik, Pengiriman & Safe COD (FR-47 – FR-54)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-47** | Input Resi + Bukti Pengepakan Wajib | `POST /api/orders/:id/ship` (multipart `packingProof` + `trackingNumber`) | `my_orders_sheet.dart`, `Order.packingProofUrl` | Implementasi | M6 |
| **FR-48** | Timeline Pelacakan Kurir Interaktif | `trackingEvents` (JSON) dari `GET /api/orders/my-orders` | `courier_tracking_sheet.dart`, `Order.trackingEvents` | Implementasi | M6 |
| **FR-49** | Auto-Release Escrow 48 Jam & Batas Konfirmasi 3 Hari | Scheduler `orderScheduler` (60 detik) + `orderRules.util.js` | `AUTO_RELEASE_MS = 48 jam`, `ORDER_DEADLINE_MS = 3 hari` | Implementasi | M6 |
| **FR-50** | Checkout Safe COD di Titik Terverifikasi | `POST /api/orders/checkout` (`fulfillmentMethod = COD`, `codSpotId`) | `checkout_sheet.dart` (mode COD), model `SafeCodSpot` | Implementasi | M7 |
| **FR-51** | QR Pembayaran COD Internal + Pemindaian | `POST /api/orders/:id/cod/scan`, `POST /api/orders/:id/cod/qr-scan` | `codPaymentToken` berlaku 5 menit, `mobile_scanner`, `qr_flutter` | Implementasi | M7 |
| **FR-52** | Penjadwalan Pertemuan COD | `POST /api/orders/:id/cod/meetup`, `POST /api/orders/:id/cod/meetup/accept` | `codMeetupAt`, `codMeetupStatus` | Implementasi | M7 |
| **FR-53** | Bukti Serah Terima & Konfirmasi Penjual | `POST /api/orders/:id/cod/proof`, `POST /api/orders/:id/cod/confirm` | `codProofUrl`, transisi `COD_PAID → COD_PROOF_UPLOADED → COMPLETED` | Implementasi | M7 |
| **FR-54** | Pelaporan Pembeli Tidak Hadir (No-Show) | `POST /api/orders/:id/cod/report-no-show` | `buyerNoShow`, `buyerRiskFlag`, tampil sebagai peringatan di profil publik | Implementasi | M7 |

### 9.7 Pilar Sengketa & Ulasan (FR-55 – FR-57)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-55** | Pengajuan Komplain & Pembekuan Escrow | `POST /api/orders/:id/dispute` | `Order.disputeReason`, `disputedAt`, `DISPUTED` | Implementasi | M6 |
| **FR-56** | Resolusi Sengketa (Refund / Release) | `POST /api/orders/:id/resolve-dispute`, `POST /api/admin/orders/:id/resolve` | `disputeResolution`, mutasi refund/cair, tab Sengketa admin | Implementasi | M6/M7 |
| **FR-57** | Ulasan Bintang C2C + Reputasi | `POST /api/orders/:id/review` (multipart `photo`), `GET /api/users/:id/reviews` | Model `Review` (`photoUrl`), agregasi rating di profil & detail produk | Implementasi | M6 |

### 9.8 Pilar Komunikasi & Negosiasi (FR-58 – FR-60)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-58** | Chat C2C Pembeli–Penjual | `GET/POST /api/chat/conversations`, `GET/POST /api/chat/conversations/:id/messages` | `chat_screen.dart`, `conversation_list_screen.dart`, `ChatConversation` + `ChatMessage` | Implementasi | M6 |
| **FR-59** | Tawar Harga (Make an Offer) | `POST /api/chat/conversations/:id/offer` | `messageType = OFFER`, `offerPriceIdr`, `offerStatus = PENDING` | Implementasi | M6 |
| **FR-60** | Tawar Balik, Terima & Tolak Tawaran | `PATCH /api/chat/messages/:messageId/offer-action` | Aksi `ACCEPT` / `DECLINE` / `COUNTER`, status `COUNTERED` | Sebagian (lihat 12.2) | M6 |

### 9.9 Pilar Gamifikasi & Asisten AI (FR-61 – FR-65)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-61** | Mini-Game Mystery Vault (Gyro/Touch Dial, 3 Tier) | `POST /api/game/start`, `POST /api/game/claim-reward` | `mini_game_view.dart`, tier COMMON/RARE/GRAIL, badge Grail Hunter | Implementasi | M5 |
| **FR-62** | Pembatasan Kuota & Anti-Exploit Klaim | `GET /api/game/status`, validasi durasi ≥ 25 detik, skor ≤ 600, kuota per hari WIB | `game.routes.js` (`claimedDayWib`), `HiveService` simpan voucher klaim | Implementasi (revisi: 1 tiket/hari) | M5 |
| **FR-63** | Mini-Game Kedua: Style Studio Challenge | `POST /api/game/style-reward` | `style_challenge_game.dart`, voucher `STYLE-10K-XXXX` | Implementasi | M7 |
| **FR-64** | AI Personal Stylist Chatbot | `POST /api/ai/stylist-chat` | `ai_stylist_view.dart`, rekomendasi produk katalog + fallback deterministik | Implementasi | M5 |
| **FR-65** | Notifikasi Perayaan Hadiah | `NotificationService.showInstantNotification` | Dipanggil setelah klaim voucher Vault/Style Studio | Implementasi | M5 |

### 9.10 Pilar Notifikasi (FR-66 – FR-68)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-66** | Pengingat Jadwal Timed Drop | `NotificationService.scheduleDropNotification` (−5 menit) | `home_screen.dart`, `product_detail_screen.dart`, `flutter_local_notifications` | Implementasi | M4 |
| **FR-67** | Notifikasi Transaksi & Sertifikat Blockchain | `showInstantNotification` + `createNotification` di backend | Pesanan dibuat/dikirim/selesai, blok baru terbit, sengketa | Implementasi | M4/M6 |
| **FR-68** | Pusat Notifikasi Terpadu 3 Kategori | `GET /api/users/notifications`, `PATCH /api/users/notifications/:id/read` | Model `Notification`, `notification_provider.dart`, `notification_center_screen.dart`, badge unread | Implementasi | M6 |

### 9.11 Pilar Offline-First & Sinkronisasi (FR-69 – FR-72)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-69** | Wishlist & Keranjang Luring Terenkripsi | `wishlist_cart_box` (`HiveAesCipher` AES-256, kunci di secure storage) | `hive_service.dart`, `wishlist_tab.dart`, `cart_sheet.dart` | Implementasi | M3/M4 |
| **FR-70** | Singgahan Katalog, Kurs & Riwayat Pencarian | `catalog_cache_box` | `catalog_provider.dart`, `search_suggestions.dart` | Implementasi | M3 |
| **FR-71** | Sinkronisasi Otomatis Saat Koneksi Pulih | `sync_service.dart` (`connectivity_plus` listener) | `SyncService.syncAll` dipanggil `ConnectivityProvider` | Implementasi | M4 |
| **FR-72** | Resolusi Konflik Keranjang & PAM (Last-Write-Wins) | `POST /api/products/sync-cart`, `POST /api/pam-feedback/sync` | Penandaan `SOLD` di Hive, perbandingan `updatedAt` per `clientId` | Implementasi | M4/M5 |

### 9.12 Pilar Administrasi Platform (FR-73 – FR-78)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-73** | Dashboard Ringkasan Operasional | `GET /api/admin/stats` | `admin_dashboard_screen.dart` tab Ringkasan: GMV, lelang per status, user, KYC tertunda | Implementasi | M7 |
| **FR-74** | Review & Penjadwalan Lelang oleh Admin | `GET /api/admin/auctions`, `PATCH /api/admin/auctions/:id`, `POST /api/admin/auctions/:id/close`, `/cancel` | Tab Lelang, `admin_auction_form_sheet.dart` | Implementasi | M7 |
| **FR-75** | Monitoring Escrow & Ekspor CSV | `GET /api/admin/escrow`, `GET /api/admin/escrow.csv` | Tab Escrow, unduh laporan keuangan | Implementasi | M7 |
| **FR-76** | Pengelolaan Safe COD Spot | `GET/POST /api/admin/safe-cod-spots`, `PATCH /api/admin/safe-cod-spots/:id` | Tab Safe COD, model `SafeCodSpot` | Implementasi | M7 |
| **FR-77** | Manajemen Pengguna (Role, Blacklist, KYC) | `GET /api/admin/users`, `PATCH /api/admin/users/:id` | Tab Pengguna, `role` (`USER`/`ADMIN`), blacklist lelang | Implementasi | M7 |
| **FR-78** | Pusat Sengketa Terpusat | `GET /api/admin/orders/disputes`, `POST /api/admin/orders/:id/resolve` | Tab Sengketa, refund atau pencairan dana | Implementasi | M7 |

### 9.13 Pilar Evaluasi PAM & Shell Navigasi (FR-79 – FR-81)

| Kode | Kebutuhan Fungsional | Endpoint / Komponen Teknis | Bukti Implementasi | Status | Milestone |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **FR-79** | Saran & Kesan Mata Kuliah PAM (Offline-First) | `pam_and_game_box` + `GET /api/pam-feedback` + `POST /api/pam-feedback/sync` | `pam_feedback_view.dart`, `pam_feedback_tab.dart`, `feedback_edit_dialog.dart` | Implementasi | M5 |
| **FR-80** | Navigasi Bawah 5 Tab + Baris Fitur Unik | `MainNavScreen` (Home, Wishlist, Jual, Saran, Profil) + `HubFeatureRow` | `main_nav_screen.dart`, `hub_feature_row.dart`, `hub_feature_pages.dart` | Implementasi (revisi: lihat 12.2) | M3/M7 |
| **FR-81** | Indikator Jaringan & State Kosong/Loading/Error | `ConnectivityProvider`, `OfflineBanner`, komponen `app_ui.dart` | Banner offline global, `BrandedLoader`, tombol "Coba Lagi" | Implementasi | M3 |

---

## 10. Rincian Aturan Bisnis & Edge Case (Hanya Fitur yang Berubah)

Bagian ini menggantikan narasi lama yang sudah tidak sesuai. Aturan inti escrow dasar (Bagian 4.1–4.3) tetap berlaku, dengan tambahan berikut.

### 10.1 State Machine Sesi Lelang (`auction.service.js`)
1. `PENDING` — pengajuan penjual menunggu review admin. Status ini **disembunyikan** dari endpoint publik.
2. `SCHEDULED` — disetujui admin: `startingPriceIdr`, `bidIncrementIdr`, `startsAtUtc`, `endsAtUtc` terisi. Produk wajib bertanda `isRare = true`.
3. `ACTIVE` — boleh bid. Minimal bid berikutnya = `currentBidIdr + bidIncrementIdr` (atau harga awal bila belum ada bid). Dana penawar ditahan sebagai `AUCTION_HOLD`; bid yang kalah dikembalikan (`AUCTION_REFUND`).
4. `PENDING_PAYMENT` — lelang ditutup, pemenang ditetapkan, `paymentDeadlineUtc = now + 24 jam` (dapat dioverride `AUCTION_PAYMENT_WINDOW_MS`). Produk menjadi `IN_ESCROW`.
5. `SETTLED` — pemenang menyelesaikan checkout; `Order` terhubung lewat `Order.auctionId`.
6. `EXPIRED` — tidak ada bid hingga waktu tutup. Produk kembali `AVAILABLE`.
7. `CANCELLED` — ditolak admin (`rejectionCode`) atau dibatalkan. Produk kembali `AVAILABLE`.

Aturan tambahan:
- **Anti-sniping:** bid yang masuk ≤ 2 menit sebelum `endsAtUtc` memindahkan `endsAtUtc` menjadi `now + 2 menit` (maksimum tidak dibatasi, dihitung per perpanjangan).
- **Resubmit:** hanya untuk produk `isRare = true` dan `AVAILABLE`, maksimum **3 kali** (`MAX_AUCTION_RESUBMITS`), hanya jika status `EXPIRED` atau `CANCELLED` dengan `rejectionCode` kosong / `PRICE_NOT_SUITABLE`.
- **Produk terkunci lelang:** selama status `PENDING`, `SCHEDULED`, `ACTIVE`, atau `PENDING_PAYMENT`, produk tidak bisa dibeli reguler maupun ditawar lewat chat (`409 AUCTION_LOCKED`).
- **Penalti pemenang:** gagal bayar dalam 24 jam menaikkan `auctionDefaultCount`, mengisi `isAuctionBlacklisted`, dan memblokir bid berikutnya.

### 10.2 Siklus Hidup Pesanan (Pengganti Bagian 4.2)
Transisi status divalidasi terpusat di `orderTransition.util.js`:

```text
PAID_IN_ESCROW ─→ SHIPPED ─→ DELIVERED_PENDING_CONFIRMATION ─→ COMPLETED
      │                │                    │
      ├─→ COD_PAID ─→ COD_PROOF_UPLOADED ───┘
      │
      └─→ DISPUTED ─→ COMPLETED | CANCELLED
      └─→ CANCELLED
```

- `SHIPPED` hanya sah bila `packingProof` dan `trackingNumber` terisi (`FR-47`).
- `onlineDeadlineAt` = `createdAt + 3 hari`; lewat batas tersebut order dibatalkan dan dana direfund oleh `orderScheduler`.
- `deliveredAt` + 48 jam tanpa komplain → auto-release ke penjual (`isAutoReleaseDue`).
- `DISPUTED` membekukan dana; hanya pembeli/pelanggar terkait atau admin yang dapat menyelesaikan.

### 10.3 Safe COD End-to-End (`FR-50` – `FR-54`)
1. Checkout `fulfillmentMethod = COD` mewajibkan `codSpotId` valid dan menambah `serviceFeeIdr = 5000`.
2. Transaksi COD dibuat dengan `codPaymentToken` (64 karakter) dan `codDeadlineAt`; QR ditampilkan penjual dan **kedaluwarsa 5 menit** setelah `codQrDisplayedAt` (`COD_QR_TTL_MS`).
3. Pembeli memindai QR (kamera `mobile_scanner` atau input token manual) → status `COD_PAID`.
4. Pertemuan dijadwalkan via `codMeetupAt` + `codMeetupStatus` (`PROPOSED` → `ACCEPTED`).
5. Bukti serah terima diunggah (`codProofUrl`) → `COD_PROOF_UPLOADED`; penjual mengonfirmasi → `COMPLETED` dan dana cair.
6. Pembeli tidak hadir dilaporkan → `buyerNoShow = true`, `buyerRiskFlag = true`, tampil sebagai peringatan pada profil publik.

### 10.4 Negosiasi Harga (`FR-59` – `FR-60`)
- Tawaran dikirim sebagai pesan `messageType = OFFER` dengan `offerStatus = PENDING`.
- Pihak lawan (bukan pengirim) memilih `ACCEPT`, `DECLINE`, atau `COUNTER` (wajib menyertakan `counterPriceIdr`).
- Tawaran `ACCEPTED` mengunci harga nego: checkout dapat mengirim `offerId`, dan backend memakai harga tawaran sebagai `amountIdr`.
- Penjual yang mengaktifkan **Mode Libur** otomatis menolak tawaran baru (`409` dengan pesan mode libur).
- **Tidak ada** filter auto-decline lowball (lihat Lampiran 12.2).

### 10.5 Offline & Sinkronisasi (Revisi Bagian 4.4)
- Empat box terenkripsi AES-256: `auth_pref_box`, `wishlist_cart_box`, `catalog_cache_box`, `pam_and_game_box`.
- `SyncService.syncAll(userId)` dipicu `connectivity_plus` saat koneksi pulih: (1) sinkronisasi konflik keranjang, (2) sinkronisasi PAM.
- PAM memakai `clientId` (UUID v4) + `updatedAt`; server menerapkan *Last-Write-Wins* per `clientId`.
- Voucher hasil game, badge, dan notifikasi lokal disimpan di `pam_and_game_box` per `userId`, dan dibersihkan saat logout.

### 10.6 Anti-Exploit Mini-Game (Revisi Bagian 4.3)
- Kuota sekarang **1 reward per hari** (WIB), bukan 3. `GET /api/game/status` mengembalikan `canPlayToday`.
- Klaim tetap memvalidasi: sesi milik pengguna, `isUsed = false`, belum kedaluwarsa, durasi ≥ 25 detik, dan `score` ≤ 600.
- `POST /api/game/style-reward` mengembalikan reward yang sama bila pengguna sudah klaim hari itu (idempoten, bukan error).
- Kode voucher: `THRIFT-*` untuk Vault, `STYLE-10K-*` untuk Style Studio.

### 10.7 Batasan AI (Revisi Bagian 6)
- Tiga kapabilitas: `generate-listing`, `price-estimate`, `stylist-chat`, plus `visual-search`.
- **Harga tidak pernah dikarang LLM.** `pricing.service.js` menghitung median dari minimal 3 produk pembanding (kemiripan ≥ 0.5, kelipatan Rp10.000); LLM hanya menarasikan hasil.
- `visual-search` memakai embedding Gemini dan kemiripan kosinus terhadap indeks yang dibangun `npm run ai:index-embeddings`.
- Semua jalur memiliki fallback deterministik bila Gemini gagal atau kuota habis; Flutter tidak pernah menerima `500` karena AI.

### 10.8 Admin & Otorisasi
- Role disimpan di `User.role` (`USER` | `ADMIN`). `admin@hearts.id` adalah akun demo admin.
- Seluruh endpoint `/api/admin/*` hanya untuk `ADMIN`; endpoint lelang publik tetap dapat diakses tanpa login, sedangkan bid/checkout memerlukan Bearer token.
- Aksi admin yang mengubah uang (resolve sengketa, tutup lelang) selalu dicatat sebagai mutasi `WalletTransaction`.

---

## 11. Non-Functional Requirements (NFR-01 – NFR-13)

| Kode | Kategori | Requirement Terukur | Bukti / Parameter di Kode |
| :--- | :--- | :--- | :--- |
| **NFR-01** | Performance — API | Respons API baca (katalog, detail, riwayat) < 500 ms pada database demo; batas keras timeout klien 15 detik | `api_service.dart` (`_timeoutDuration = 15s`) |
| **NFR-02** | Performance — Unggah Media | Unggah multipart selesai < 35 detik; kompresi klien quality 75 sebelum kirim; server menolak berkas > 2 MB | `api_service.dart` (25s/35s), `image_compress_util.dart`, `upload.middleware.js` |
| **NFR-03** | Performance — Mobile & Memori | Tidak ada OOM saat membuka galeri 5 foto: thumbnail ter-cache, `PageController`/`AnimationController` di-dispose | `cached_network_image`, `product_detail_screen.dart` (`dispose`), `lbs_map_view.dart` |
| **NFR-04** | Security — Kredensial & Sesi | Password di-hash `bcrypt` cost 10; JWT kedaluwarsa 7 hari; server hanya menyimpan `tokenHash` SHA-256; logout langsung mencabut sesi | `bcrypt.hash(..., 10)`, `JWT_EXPIRES_IN=7d`, `auth.middleware.js` |
| **NFR-05** | Security — OTP | OTP 6 digit kriptografis (`crypto.randomInt`), berlaku 5 menit, sekali pakai (`isUsed`), terisolasi per target + purpose; kode lama dianulir | `otp_codes`, `POST /api/auth/otp/send` |
| **NFR-06** | Security — Rate Limiting | Auth maksimum 20 percobaan / 15 menit (produksi); AI 15 / 5 menit; visual search 40 / 5 menit; respons `429` dengan kode mesin | `rateLimit.middleware.js` |
| **NFR-07** | Security — Validasi & Media | Semua body divalidasi Zod; hanya `jpg/jpeg/png/webp`; maksimum 5 foto per listing; dokumen KYC disimpan privat dan URL-nya tidak pernah dikirim ke klien | `validate.middleware.js`, `product.routes.js`, `uploadKyc`, `user.routes.js` (`kycDocumentUrl: null`) |
| **NFR-08** | Concurrency & Atomicity | Checkout tunggal, checkout borongan, lelang, sengketa, dan pencairan dana wajib berada dalam satu `prisma.$transaction`; penguncian produk memakai `updateMany` bersyarat `status = AVAILABLE` | `order.routes.js`, `auction.service.js` (`lockAuction` dengan row lock) |
| **NFR-09** | Data Integrity & Auditability | Rantai blok deterministik SHA-256, `@@unique([productId, blockIndex])`, `currentHash` unik; verifikasi ulang menghasilkan `TAMPERED` bila satu kolom diubah | `blockchain.util.js`, `GET /api/blockchain/:productId/verify` |
| **NFR-10** | Availability & Graceful Degradation | Kegagalan Gemini, kurs, atau koneksi tidak menghasilkan halaman kosong: AI fallback deterministik, kurs fallback statis, banner offline, tombol "Coba Lagi" | `config/gemini.js`, `util.routes.js` (`DEFAULT_FX_RATES`), `offline_banner.dart` |
| **NFR-11** | Reliability — Scheduler & SLA | Sinkronisasi lelang tiap 30 detik; sapuan order tiap 60 detik; auto-release 48 jam; batas bayar lelang 24 jam; QR COD 5 menit; batas konfirmasi order 3 hari | `auctionScheduler.js`, `orderScheduler.js`, `orderRules.util.js` |
| **NFR-12** | Portability & Compatibility | Berjalan di Android & iOS; backend Node.js 20, Flutter SDK 3.13; mendukung emulator (`10.0.2.2`), HP fisik (`adb reverse`), dan Render (`https://hearts-api.onrender.com`); `usesCleartextTraffic` hanya untuk dev | `package.json` (`engines`), `pubspec.yaml`, `api_constants.dart`, `README.md` |
| **NFR-13** | Maintainability, Usability & Academic Honesty | Envelope JSON seragam (`success/data/error`), struktur route–service–middleware, indeks pada relasi panas, 3 script verifikasi/evaluasi; UI memakai token `DESIGN.md`, Bahasa Indonesia, target sentuh ≥ 44 px; escrow adalah simulasi in-app, hash chain bukan Web3, zero Firebase; data KTP diminimalkan | `response.util.js`, `schema.prisma` (`@@index`), `scripts/`, `app_theme.dart`, Bagian 0.7 |

---

## 12. Lampiran: Riwayat Perubahan PRD (v2.0 → v3.0)

### 12.1 Ringkasan
- **10 fitur baru** masuk daftar FR (lelang, admin, Safe COD, visual search, price estimate, notification center, lifecycle escrow lanjutan, Style Studio, profil publik, Cloudinary).
- **5 FR lama dihapus**, **3 FR digabung**, **4 FR direvisi cakupannya**.
- Penomoran disusun ulang per pilar sehingga **FR-01 – FR-81** berurutan tanpa lubang.
- **NFR dilengkapi** dari 3 item (NFR-11–13) menjadi **NFR-01 – NFR-13**.

### 12.2 FR yang Dihapus / Diganti

| FR lama | Nama lama | Alasan teknis | Pengganti |
| :--- | :--- | :--- | :--- |
| **FR-23** | Sensor Accelerometer: Shake-to-Thrift Roulette | `shake_roulette_view.dart` tidak lagi di-import layar mana pun; tidak ada rute UI yang memanggilnya | Digabung ke gamifikasi `FR-61` (Mystery Vault memakai gyroscope + dial sentuh) |
| **FR-54** | Animasi Roda Putar Roulette Hibrida & Haptic | Tidak ada roda putar di kode saat ini; file roulette tidak terpakai | Digabung ke `FR-61` |
| **FR-70** | Stabilisasi Wheel of Fortune | Objek yang distabilkan sudah tidak ada | Dihapus tanpa pengganti |
| **FR-56** | Notifikasi Penurunan Harga (Price Drop Alert) | Wishlist disimpan lokal di Hive, tidak ada tabel wishlist di PostgreSQL dan tidak ada endpoint notifikasi massal | Dihapus. Bila dibutuhkan, perlu tabel `wishlist` server + job notifikasi |
| **FR-51** | Payment Gateway Simulator (QRIS & Virtual Account) | Top-up masih simulasi langsung tanpa gateway; QR yang ada adalah token pembayaran COD internal, bukan QRIS/VA | Diganti `FR-50` – `FR-53` (Safe COD dengan QR internal) |

### 12.3 FR yang Direvisi Cakupannya

| FR baru | Nama | Perubahan dari versi lama |
| :--- | :--- | :--- |
| **FR-14** | Kompresi & Unggah Media | Klaim lama "≤ 500 KB" tidak diterapkan sebagai batas keras. Nyatanya: kompresi quality 75, batas server 2 MB, transformasi Cloudinary per field. |
| **FR-45** | Ongkir Multi-Kurir & Service Fee | Klaim lama "estimasi ongkir dinamis berbasis jarak" tidak ada. Nyatanya tarif tetap per opsi kurir yang dipilih pembeli, ditambah service fee COD Rp5.000. |
| **FR-60** | Tawar Balik & Terima/Tolak | Klaim lama "auto-decline lowball di bawah 70% harga" tidak ada field maupun endpoint-nya. Yang berjalan: counter-offer, accept, decline. |
| **FR-62** | Kuota & Anti-Exploit Game | Klaim lama 3 voucher per hari; implementasi saat ini **1 reward per hari** (WIB). |
| **FR-80** | Navigasi 5 Tab | Tab Hub dihapus dari bottom nav. Sekarang: Home, Wishlist, Jual, Saran, Profil; fitur Hub dipindah ke baris "Fitur Unik" di Home. |

### 12.4 FR yang Digabung
- **FR-01 + FR-42 + FR-68** → **FR-01**: registrasi kini mewajibkan verifikasi OTP, sehingga tiga FR terpisah menjadi satu alur.
- **FR-15 + FR-16** → **FR-39 + FR-27**: penguncian waktu drop dan anti-race condition kini satu alur di dalam checkout, bukan dua mekanisme terpisah.
- **FR-30 + FR-41** → **FR-41**: pencetakan blok kepemilikan dan kartu Passport tidak dipisah lagi; blok baru selalu memicu pembaruan kartu.

### 12.5 Pemetaan Nomor Lama ke Nomor Baru

| Lama | Baru | Lama | Baru | Lama | Baru |
| :--- | :--- | :--- | :--- | :--- | :--- |
| FR-01 | FR-01 | FR-25 | FR-26 | FR-49 | FR-45 (sebagian) |
| FR-02 | FR-02 | FR-26 | FR-26 | FR-50 | FR-47 |
| FR-03 | FR-03 | FR-27 | FR-18 | FR-51 | Dihapus |
| FR-04 | FR-04 | FR-28 | FR-64 | FR-52 | FR-55 |
| FR-05 | FR-05 | FR-29 | FR-13 | FR-53 | FR-57 |
| FR-06 | FR-69 | FR-30 | FR-41 | FR-54 | Dihapus |
| FR-07 | FR-70 | FR-31 | FR-46 | FR-55 | FR-25 |
| FR-08 | FR-71 | FR-32 | FR-61 | FR-56 | Dihapus |
| FR-09 | FR-72 | FR-33 | FR-61 | FR-57 | FR-60 (sebagian) |
| FR-10 | FR-13 | FR-34 | FR-62 | FR-58 | FR-44 |
| FR-11 | FR-14 | FR-35 | FR-66 | FR-59 | FR-47 |
| FR-12 | FR-16 | FR-36 | FR-67 | FR-60 | FR-10 |
| FR-13 | FR-17 | FR-37 | FR-80 | FR-61 | FR-15 |
| FR-14 | FR-36 | FR-38 | FR-09 | FR-62 | FR-21 |
| FR-15 | FR-39 | FR-39 | FR-79 | FR-63 | FR-22 |
| FR-16 | FR-27 + FR-39 | FR-40 | FR-81 | FR-64 | FR-09 + FR-11 |
| FR-17 | FR-41 | FR-41 | FR-25 + FR-46 | FR-65 | FR-48 + FR-49 |
| FR-18 | FR-42 | FR-42 | FR-01 | FR-66 | FR-26 |
| FR-19 | FR-43 | FR-43 | FR-08 | FR-67 | FR-37 |
| FR-20 | FR-23 | FR-44 | FR-06 | FR-68 | FR-01 + FR-06 |
| FR-21 | FR-24 | FR-45 | FR-07 | FR-69 | FR-68 |
| FR-22 | FR-24 | FR-46 | FR-58 | FR-70 | Dihapus |
| FR-23 | Dihapus | FR-47 | FR-59 | — | — |
| FR-24 | FR-25 | FR-48 | FR-11 | — | — |

### 12.6 Catatan Konsistensi Dokumen
Bagian 1–8 dokumen ini masih menggambarkan arsitektur awal (9 grup route, `multer/uploads` lokal, 23 endpoint, tanpa lelang dan admin). Kondisi aktual: **12 grup route** (`/auth`, `/users`, `/products`, `/orders`, `/blockchain`, `/ai`, `/game`, `/utils`, `/pam-feedback`, `/chat`, `/auctions`, `/admin`) dan **18 model Prisma** (`User`, `UserSession`, `WalletTransaction`, `Product`, `Auction`, `AuctionBid`, `Order`, `SafeCodSpot`, `Notification`, `UserAddress`, `BlockchainLedger`, `GameSession`, `GameReward`, `PamFeedback`, `OtpCode`, `ChatConversation`, `ChatMessage`, `Review`). Bagian 9–11 pada dokumen ini adalah sumber kebenaran untuk kebutuhan fungsional dan non-fungsional.
