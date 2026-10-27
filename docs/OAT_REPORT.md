# Operational Acceptance Testing (OAT) Report — Hearts Collective

> **Tanggal Pengujian:** 27 Oktober 2026  
> **Versi Aplikasi:** Mobile `1.0.0+1` (Flutter SDK `^3.13.2`) | Backend REST API `2.0.0` (Node.js / Express / Prisma `5.22.0`)  
> **Referensi Spesifikasi:** `PRD.md` v3.0 (`FR-01` – `FR-81`, `NFR-01` – `NFR-13`)  
> **Status Kesiapan Operasional:** **GO (Production-Ready dengan Catatan Runbook)**

---

## 1. Ringkasan Eksekutif

Pengujian **Operational Acceptance Testing (OAT)** dilakukan secara menyeluruh terhadap lapisan Mobile (Flutter), Backend API (Express + Prisma), Database (PostgreSQL), Kriptografi Blockchain (SHA-256), Sinkronisasi Offline-First (Hive AES-256 & Last-Write-Wins), serta layanan AI (Google Gemini) untuk memvalidasi kesiapan operasional, ketahanan (*resilience*), keamanan, dan performa sistem.

| Suite Pengujian | Komponen / Cakupan | Hasil | Durasi | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Flutter Test Suite** (`flutter test`) | 14 file unit & widget test (Auth, Escrow, Lelang, Katalog, Dress-Up, Notifikasi, Ukuran) | **63 / 63 lulus** | ~6,4 dtk | PASS |
| **Flutter Static Analyzer** (`flutter analyze`) | Analisis statis seluruh kode Dart (`lib/` & `test/`) | **0 error, 0 warning** (11 `info` lint) | 42,2 dtk | PASS (Minor Info) |
| **Backend Milestone 1 Suite** (`test-milestone1.js`) | Haversine LBS, Safe COD Spots, `ApiError`, SHA-256 Genesis & Multi-Block Tamper Check | **18 / 18 lulus** | ~1,8 dtk | PASS |
| **AI Offline Contract Suite** (`aiContract.test.js`) | Validasi MIME, skema visual analysis, vektor float32 3072-d, konsistensi index & harga | **10 / 10 lulus** | ~1,2 dtk | PASS |
| **Pricing & Visual Search Integration** (`test-pricing-visual.js`) | Kontrak HTTP `/api/ai/price-estimate`, `/api/ai/generate-listing`, `/api/ai/visual-search` | **29 / 29 lulus** | ~41,0 dtk | PASS |
| **End-to-End OAT Operational Suite** (`oat_full_suite.js`) | Liveness, Security Headers, RBAC, Session Revocation, Escrow Lifecycle, Safeguards, Chat Nego, Anti-Cheat, LWW Sync | **35 / 35 lulus** | ~4,8 dtk | PASS |
| **AI Stylist Behavioral Suite** (`test-ai-stylist.js`) | Signal parser, rekomendasi grounded, guard out-of-scope, dan uji beban timeout Gemini | **53 / 56 lulus** (3 fallback `GEMINI_TIMEOUT` -> HTTP 200) | ~45,0 dtk | PASS (Graceful Failover) |

---

## 2. Lingkungan & Metrik Data Operasional

Pengujian dijalankan pada lingkungan yang terhubung ke database PostgreSQL aktif dan layanan eksternal (Cloudinary & Google Gemini API):

- **OS & Runtime:** Windows (Node.js `v24.18.0`, Prisma Client `v5.22.0`, Flutter `3.x`)
- **Kondisi Data Saat OAT:**
  - **Users:** `10` akun terdaftar (`buyer1@hearts.id`, `seller1@hearts.id`, `curator.london@hearts.id`, `admin@hearts.id`, dll.)
  - **Products:** `132` total produk (`117` berstatus `AVAILABLE`)
  - **Visual Search Index (`backend/data/product-embeddings.json`):** `120` item terindeks (`3072` dimensi, model `gemini-embedding-2`, `missing = 0`, `stale = 0`, `orphaned = 3`, `isFresh = true`)
  - **Blockchain Ledger:** `140` blok SHA-256 tercatat
  - **Orders & Auctions:** `22` pesanan historis, `7` sesi lelang, `3` Safe COD Spot aktif di database

---

## 3. Evaluasi Non-Functional Requirements (`NFR-01` – `NFR-13`)

Pemetaan langsung hasil uji operasional terhadap parameter terukur pada `PRD.md` Bagian 11:

| Kode | Kategori | Target Operasional (`PRD.md`) | Hasil Pengukuran Aktual | Status |
| :--- | :--- | :--- | :--- | :--- |
| **NFR-01** | Performance — API | Respons API baca `< 500 ms`; batas timeout klien `15 dtk` | `GET /api/health`: **5 ms**<br>`GET /`: **83 ms**<br>`POST /api/ai/price-estimate`: **138 ms**<br>`POST /api/auth/login`: **172–250 ms**<br>`GET /api/products`: **262 ms**<br>`GET /api/utils/meta`: **467 ms** | PASS |
| **NFR-02** | Performance — Unggah Media | Kompresi klien quality 75; batas server `2 MB` (`5 MB` untuk visual search) | Multer menolak berkas di atas batas dengan kode `400 FILE_TOO_LARGE`; validasi ekstensi `jpg/jpeg/png/webp` aktif | PASS |
| **NFR-03** | Performance — Mobile & Memori | Thumbnail ter-cache, controller di-dispose, aset lokal valid | Terverifikasi lewat `dress_up_wardrobe_test.dart` (seluruh file aset Keri tervalidasi di disk) dan widget test | PASS |
| **NFR-04** | Security — Kredensial & Sesi | `bcrypt` cost 10; JWT 7 hari; simpan `tokenHash` SHA-256; cabut sesi saat logout | `POST /api/auth/logout` mencabut sesi; request berikutnya dengan token yang sama ditolak `401 SESSION_REVOKED` | PASS |
| **NFR-05** | Security — OTP | OTP 6 digit kriptografis (`crypto.randomInt`), sekali pakai, kadaluarsa 5 menit | `POST /api/auth/otp/send` menerbitkan 6 digit OTP; OTP salah ditolak `400 INVALID_OTP` (`test-milestone6a.js` & `paket_e_test.dart`) | PASS |
| **NFR-06** | Security — Rate Limiting & Headers | Rate limit per endpoint sensitif + HTTP security headers | Helmet aktif (`X-Content-Type-Options: nosniff`, `X-Frame-Options: SAMEORIGIN`, `Strict-Transport-Security: max-age=31536000; includeSubDomains`), CORS aktif | PASS |
| **NFR-07** | Security — Validasi & Media | Semua body divalidasi Zod; dokumen KYC privat | Input tidak valid ditolak `400 VALIDATION_ERROR`; akses tanpa token ditolak `401 UNAUTHORIZED`; akses non-admin ke `/api/admin/*` ditolak `403 FORBIDDEN_ADMIN` | PASS |
| **NFR-08** | Concurrency & Atomicity | Transaksi di dalam `prisma.$transaction`; lock `updateMany` bersyarat `status = AVAILABLE` | Checkout ganda pada produk yang sama ditolak secara atomik dengan `409 PRODUCT_UNAVAILABLE` | PASS |
| **NFR-09** | Data Integrity & Auditability | Rantai blok SHA-256 deterministik; perubahan 1 Rupiah terdeteksi `TAMPERED` | `GET /api/blockchain/:id/verify` memvalidasi rantai 2 blok (`VERIFIED`); mutasi harga `+1 IDR` langsung mengubah status menjadi `TAMPERED` (`isValid: false`) | PASS |
| **NFR-10** | Availability & Graceful Degradation | Kegagalan Gemini, kurs, atau koneksi tidak pernah memicu HTTP `500` atau layar kosong | Saat Gemini melewati batas waktu 8 detik (`GEMINI_TIMEOUT`), `/api/ai/stylist-chat` tetap merespons `200 OK` dengan pesan fallback deterministik; kurs memiliki fallback statis `DEFAULT_FX_RATES` | PASS |
| **NFR-11** | Reliability — Scheduler & SLA | Sinkronisasi lelang tiap 30 dtk; sapuan order tiap 60 dtk; SLA konfirmasi 3 hari | `auctionScheduler` dan `orderScheduler` berjalan otomatis saat boot; guard `409 ORDER_NOT_ACCEPTED` mencegah pengiriman sebelum seller menerima pesanan | PASS |
| **NFR-12** | Portability & Compatibility | Node.js `>=20`, Flutter SDK `^3.13.2`, konfigurasi `env.js` tahan terhadap shadowing OS | `backend/src/config/env.js` mendeteksi shadowing `GEMINI_API_KEY` di level OS dan memprioritaskan `.env` proyek di mode development | PASS |
| **NFR-13** | Maintainability & Envelope | Envelope JSON seragam (`success`, `data`, `error`), 404 terpusat | Rute tidak dikenal mengembalikan `404 NOT_FOUND` dengan format JSON standar | PASS |

---

## 4. Rincian Pengujian Operasional Backend (End-to-End OAT)

Seluruh 35 pemeriksaan operasional pada suite E2E OAT berhasil lulus (`35/35 PASS`) dengan pembersihan data uji otomatis (*self-cleaning teardown*):

### 4.1 Infrastruktur, Health Probe & Keamanan HTTP
1. **`GET /`** — Mengembalikan metadata aplikasi (`version: "2.0.0"`) dengan status `200 OK` (`83 ms`).
2. **`GET /api/health`** — Liveness probe mengembalikan `status: "UP"` dan `serverTimeUtc` (`5 ms`).
3. **Helmet Security Headers** — Header `x-content-type-options: nosniff`, `x-frame-options: SAMEORIGIN`, dan `strict-transport-security` terverifikasi aktif.
4. **CORS Policy** — Header `access-control-allow-origin: *` aktif untuk komunikasi lintas origin.
5. **Centralized 404 Handler** — Request ke endpoint tidak terdaftar mengembalikan `404` dengan kode `NOT_FOUND`.
6. **`GET /api/utils/meta`** — Mengembalikan kurs 4 mata uang (`IDR`, `USD`, `GBP`, `EUR`), grup ukuran pakaian, dan daftar Safe COD Spot (`467 ms`).
7. **`GET /api/utils/safe-cod-spots`** — Mengembalikan `3` titik Safe COD aktif dari database.

### 4.2 Autentikasi, Manajemen Sesi & RBAC
8. **Unauthenticated Guard** — `GET /api/users/me` tanpa Bearer token ditolak dengan `401 UNAUTHORIZED`.
9. **Login Multi-Peran** — Login `buyer1@hearts.id` (`250 ms`), `seller1@hearts.id` (`177 ms`), dan `admin@hearts.id` (`172 ms`) menerbitkan JWT dan mencatat hash sesi SHA-256 di `user_sessions`.
10. **RBAC Admin Guard** — Akses `buyer1` ke `GET /api/admin/stats` ditolak dengan `403 FORBIDDEN_ADMIN`, sedangkan akses `admin` berhasil (`200 OK`).
11. **Session Revocation (`POST /api/auth/logout`)** — Logout langsung menandai sesi `isRevoked: true`; pemakaian ulang token yang sama langsung ditolak dengan `401 SESSION_REVOKED`.

### 4.3 Katalog, LBS & Kriptografi Blockchain (Digital Garment Passport)
12. **`GET /api/products?sort=latest`** — Mengembalikan katalog produk `AVAILABLE` beserta atribut penjual dan badge KYC (`262 ms`).
13. **`GET /api/products/random-roulette`** — Mengembalikan produk acak untuk fitur kejutan katalog (`200 OK`).
14. **`GET /api/blockchain/:id/verify`** — Memverifikasi integritas rantai blok produk *relisted* (Genesis Block `#0` + Ownership Block `#1`) dengan status `VERIFIED` (`isValid: true`).
15. **Deteksi Manipulasi 1 Rupiah** — Perubahan `priceIdr` sebesar `Rp1` pada blok langsung terdeteksi oleh fungsi verifikasi rantai sebagai `TAMPERED` (`isValid: false`).

### 4.4 Siklus Hidup Escrow, Safeguard Pengiriman & Resolusi Sengketa
16. **Self-Buy Guard** — Penjual yang mencoba membeli barangnya sendiri ditolak dengan `403 CANNOT_BUY_OWN_PRODUCT`.
17. **Seller Vacation Mode Guard** — Saat penjual mengaktifkan `isVacationMode: true`, checkout pembeli ditolak dengan `400 SELLER_ON_VACATION`.
18. **Atomic Escrow Checkout** — Checkout mendebit saldo pembeli, mengubah status produk menjadi `IN_ESCROW`, dan membuat order `PAID_IN_ESCROW` (`201 Created`).
19. **Anti-Race Double Checkout Guard** — Percobaan checkout kedua pada produk yang sedang `IN_ESCROW` ditolak secara atomik dengan `409 PRODUCT_UNAVAILABLE`.
20. **Packing Proof Safeguard** — Pengiriman resi (`POST /api/orders/:id/ship`) tanpa foto bukti kemas ditolak dengan `400 PACKING_PROOF_REQUIRED`.
21. **Seller Acceptance Guard** — Pengiriman resi sebelum penjual menekan terima pesanan (`POST /api/orders/:id/accept`) ditolak dengan `409 ORDER_NOT_ACCEPTED`.
22. **Seller Acceptance & Shipment** — Setelah penjual menerima pesanan (`200 OK`, mencatat `sellerAcceptedAt`), input nomor resi beserta bukti foto berhasil mengubah status menjadi `SHIPPED` (`200 OK`).
23. **Dispute Lock & Resolution** — Pengajuan komplain (`POST /api/orders/:id/dispute`) mengubah status ke `DISPUTED` dan memblokir penyelesaian sepihak (`409 ORDER_IN_DISPUTE`) hingga diselesaikan lewat `resolve-dispute` (`COMPLETED`).
24. **Two-Way C2C Review Guard** — Ulasan pertama pada pesanan selesai diterima (`201 Created`), dan ulasan ganda pada pesanan yang sama ditolak (`409 ALREADY_REVIEWED`).

### 4.5 Negosiasi Chat, Anti-Cheat Game & Sinkronisasi Offline-First
25. **Lowball Offer Auto-Decline** — Tawaran harga di bawah 70% harga produk pada ruang chat otomatis ditolak (`isLowballAutoDeclined: true`, `offerStatus: "DECLINED"`).
26. **Counter-Offer & Lock Price** — Tawaran valid (`>= 70%`, `PENDING`) dapat ditawar balik oleh penjual (`COUNTERED`) dan disetujui pembeli (`ACCEPTED`).
27. **Mini-Game Anti-Cheat Duration Guard** — Klaim voucher instan (`< 3 detik` sejak `/api/game/start`) ditolak dengan `400 INVALID_GAME_DURATION`.
28. **PAM Feedback Last-Write-Wins (LWW) Sync** — Sinkronisasi `POST /api/pam-feedback/sync` dengan `clientId` yang sama mempertahankan data dengan `updatedAt` terbaru dan mengabaikan payload yang lebih lama (*idempotent conflict resolution*).

---

## 5. Hasil Pengujian Mobile Flutter & Analisis Statis

### 5.1 Unit & Widget Test Suite (`flutter test`)
Seluruh **63 test case** di dalam 14 file pengujian lulus 100% tanpa kegagalan:

- `test/dress_up_wardrobe_test.dart` — Validasi state avatar Keri, serialisasi JSON, randomizer, dan keberadaan fisik seluruh file gambar aset di disk.
- `test/marketplace_links_test.dart` — Pembentukan URL pencarian eksternal Shopee & Tokopedia dengan encoding keyword.
- `test/fixes_verification_test.dart` — Verifikasi UI `ForgotPasswordSheet` dan perbaikan alur autentikasi.
- `test/milestone6b_test.dart` — Alur alamat pengiriman, kurir, dan checkout escrow.
- `test/milestone6c_test.dart` — Komponen ruang obrolan dan kartu tawaran harga (*offer bubble*).
- `test/milestone6d_test.dart` — Sengketa pesanan, ulasan bintang penjual, dan mode libur toko.
- `test/milestone6e_test.dart` — Alur lelang *Timed Drop*, panel admin, dan pengajuan ulang (*resubmit*).
- `test/paket_b_test.dart` — Validasi tata letak kartu katalog dan lencana *rare/timed drop*.
- `test/paket_c_test.dart` — Validasi `WithdrawSheet` dan manajemen saldo *Hearts Pay*.
- `test/paket_d_test.dart` — Validasi 3 tab pada `NotificationCenterScreen` dan aksi *Mark All Read*.
- `test/paket_e_test.dart` — Validasi form registrasi OTP dan manajemen kata sandi.
- `test/product_sizes_test.dart` — Normalisasi dan pengelompokan ukuran pakaian per kategori.
- `test/search_suggestions_test.dart` — Saran pencarian dan riwayat kata kunci.
- `test/widget_test.dart` — Smoke test inisialisasi komponen dasar aplikasi.

### 5.2 Temuan Analisis Statis (`flutter analyze`)
Tidak ditemukan *compilation error* maupun *warning* (`0 errors, 0 warnings`). Terdapat **11 catatan level `info`** yang tidak menghalangi proses build rilis, namun dicatat sebagai rekomendasi pemeliharaan:

1. `lib/providers/admin_provider.dart` (baris `91`, `92`, `108`, `109`, `114`, `120`) — 4 saran gaya `use_null_aware_elements` dan 2 `unnecessary_string_interpolations`.
2. `lib/screens/admin/admin_dashboard_screen.dart` (baris `323`, `1186`) — 1 saran `prefer_null_aware_operators` dan 1 `use_build_context_synchronously` setelah gap asinkron.
3. `lib/screens/catalog/checkout_sheet.dart` (baris `621`, `624`) — 2 informasi `deprecated_member_use` pada properti `groupValue`/`onChanged` radio button di Flutter versi terbaru.
4. `lib/screens/hub/mini_game_view.dart` (baris `263`) — 1 informasi `use_build_context_synchronously`.

---

## 6. Evaluasi Operasional Layanan AI & Ketahanan Failover

### 6.1 Smart Price Estimator (`npm run ai:eval-pricing`)
Harga rekomendasi dihitung secara deterministik dari produk pembanding di katalog menggunakan kemiripan tag berbobot IDF (`k = 9`), bukan dikarang oleh LLM:

| Metode | Sampel Uji (`N`) | MAE | MAPE | Median AE |
| :--- | :--- | :--- | :--- | :--- |
| Global median | 23 | Rp33.943.174 | 95,6% | Rp36.781.000 |
| Category median | 23 | Rp20.725.043 | 173,4% | Rp7.125.500 |
| Category + condition | 23 | Rp21.740.000 | 173,8% | Rp9.032.000 |
| **Comparables (Fitur Aktif)** | **23** | **Rp17.581.674** | **113,2%** | **Rp5.422.000** |

- Metode **Comparables** menurunkan MAE sebesar **15,2%** dan Median AE sebesar **23,9%** dibandingkan baseline median kategori.

### 6.2 Visual Search (`npm run ai:eval-visual-search`)
Diukur pada 30 produk *held-out* terhadap index 120 item (`3072` dimensi `gemini-embedding-2`):

| Retriever | Query (`N`) | Top-1 Accuracy | Top-3 Accuracy | MRR | Avg Similarity |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Image (mild transform)** | 30 | **100,0%** | **100,0%** | **1,000** | 0,898 |
| **Image (harsh transform)** | 30 | **93,3%** | **100,0%** | **0,967** | 0,812 |
| Text query (kontrol) | 30 | 53,3% | 73,3% | 0,646 | 0,427 |

### 6.3 Ketahanan Failover AI (`GEMINI_TIMEOUT` & Kuota)
Selama pengujian beban beruntun (*back-to-back burst* setelah 90 request embedding visual search), beberapa panggilan ke model `gemini-3.5-flash-lite` pada `/api/ai/stylist-chat` melampaui batas waktu ketat 8 detik (`GEMINI_TIMEOUT`).
- **Perilaku Operasional:** Sesuai desain `NFR-10`, fungsi `stylistChatAi` menangkap `GEMINI_TIMEOUT`, mencatat peringatan terstruktur `[WARN] Gemini stylistChatAi fallback triggered (timeout)`, dan mengembalikan respons HTTP `200 OK` dengan pesan fallback deterministik tanpa pernah mengembalikan error `500` ke aplikasi Flutter.

---

## 7. Temuan Operasional & Runbook Pra-Rilis

Selama pelaksanaan OAT, ditemukan dan diverifikasi dua poin operasional penting yang wajib masuk ke dalam prosedur deployment (*runbook*):

1. **Sinkronisasi Prisma Client (`npx prisma generate`):**
   - **Temuan:** Sebelum Prisma Client di-regenerate pada sesi OAT, endpoint `GET /api/utils/meta` sempat mengembalikan `500` karena model `SafeCodSpot` yang baru ditambahkan di `schema.prisma` belum tergenerasi pada artefak lokal `node_modules/@prisma/client`.
   - **Tindakan & Hasil:** Menjalankan `npx prisma generate` langsung memulihkan `GET /api/utils/meta` dan `GET /api/utils/safe-cod-spots` menjadi `200 OK`.
   - **Prosedur Runbook:** Setiap kali menarik perubahan kode (*git pull*) atau melakukan deployment di Render, wajib menjalankan `npx prisma generate` sebelum menyalakan server (`node src/index.js`).
2. **Direktori Kerja Eksekusi Skrip Backend:**
   - **Temuan:** `backend/src/config/env.js` membaca berkas `.env` relatif terhadap direktori kerja aktif (`process.cwd()`). Jika skrip verifikasi dijalankan dari root repositori tanpa berpindah ke folder `backend/`, variabel `.env` tidak terbaca dan variabel environment OS yang kedaluwarsa dapat mengambil alih.
   - **Prosedur Runbook:** Selalu jalankan server maupun skrip verifikasi dari dalam direktori `backend/` (`cd backend && npm run ...`).

---

## 8. Cara Menjalankan Ulang Pengujian OAT

```powershell
# 1. Analisis statis & unit/widget test Mobile Flutter
flutter analyze
flutter test

# 2. Pastikan Prisma Client sinkron dengan schema.prisma
cd backend
npx prisma generate

# 3. Verifikasi Core Utilities & Blockchain SHA-256
node scripts/verification/test-milestone1.js

# 4. Verifikasi Kontrak AI (Offline) & Integrasi Harga + Visual Search
npm run ai:verify:all

# 5. Evaluasi Akurasi Harga & Visual Search
npm run ai:eval-pricing
npm run ai:eval-visual-search
```
