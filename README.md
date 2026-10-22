# Hearts Collective — C2C Preloved Fashion Marketplace

> Mobile app + backend REST API untuk marketplace preloved fashion dengan Digital Garment Passport, sistem lelang Timed Drop, Hearts Pay escrow, dan AI Stylist berbasis Gemini.

---

## Tech Stack

| Layer | Teknologi |
|-------|-----------|
| Mobile | Flutter (Dart 3.x), Provider, Hive AES-256, flutter_map |
| Backend | Node.js 18, Express.js, Prisma ORM |
| Database | PostgreSQL — **Neon** (production), lokal (dev) |
| Media | Cloudinary (cloud `remqx2xp`, folder `hearts`) |
| Deploy | Render Starter — Singapore (`https://hearts-api.onrender.com`) |
| AI | Google Gemini (`@google/genai`) |

---

## Kredensial Demo (password: `password123`)

| Email | Username | Role |
|-------|----------|------|
| `buyer1@hearts.id` | `santosa_thrift` | Buyer (Rp2.500.000) |
| `seller1@hearts.id` | `archie_vintage` | Seller — South Jakarta |
| `curator.london@hearts.id` | `camden_archive` | Seller — London |
| `admin@hearts.id` | `hearts_admin` | Admin |

---

## Menjalankan Aplikasi

### Production (default)
```powershell
flutter run
```
Terhubung ke `https://hearts-api.onrender.com` secara otomatis.

### Development Lokal (USB Physical Device)
```powershell
# Terminal 1
cd backend && npm run dev

# Terminal 2
adb reverse tcp:3000 tcp:3000
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:3000
```

### Development Lokal (Android Emulator)
```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

---

## Setup Backend Lokal

```powershell
cd backend
cp .env.example .env        # isi DATABASE_URL lokal
npm install
npx prisma db push          # sinkron schema ke DB lokal
node prisma/seed.js         # isi data demo (DESTRUCTIVE)
npm run dev                 # server di http://localhost:3000
```

### Verifikasi Sistem Lelang
```powershell
$env:DATABASE_URL='postgresql://postgres:postgres@localhost:5432/hearts_collective?schema=public'
node scripts/verification/test-auction.js
# Expected: 28 passed, 0 failed
```

---

## Perintah Berguna

```powershell
flutter analyze             # linter Flutter
flutter test                # unit test Flutter
cd backend && npm run dev   # backend dev server
npx prisma db push          # push schema ke DB aktif
npx prisma studio           # GUI database
```

---

## Arsitektur Fitur Utama

- **Digital Garment Passport** — blockchain SHA-256 per produk
- **Timed Drop Lelang** — pengajuan penjual → review admin (rare + jadwal) → bid publik → hold wallet → anti-sniping → checkout escrow → blacklist jika gagal bayar → resubmit hingga 3x
- **Hearts Pay** — escrow in-app, top-up, withdraw, mutasi ledger
- **AI Stylist** — chatbot Gemini dengan rekomendasi produk katalog
- **LBS + OpenStreetMap** — peta produk terdekat & Safe COD Spots
- **Sensor** — Accelerometer Shake Roulette, Gyroscope Parallax 3D
- **Offline-First** — Hive AES-256, ConnectivityProvider, banner offline
