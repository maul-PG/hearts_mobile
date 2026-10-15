# Hearts Collection - Backend API

Backend REST API untuk aplikasi **Hearts Collection** (pre-loved luxury marketplace).

> **Catatan penting:** Untuk development/testing, setiap anggota tim menjalankan backend + database di laptop masing-masing. VPS hanya digunakan untuk production/demo, bukan untuk testing bebas.

---

## Teknologi

- **Runtime:** Node.js
- **Framework:** Express.js + TypeScript
- **ORM:** Prisma
- **Database:** PostgreSQL
- **Dev server:** ts-node

---

## Prasyarat

Pastikan sudah terinstall:

1. [Node.js](https://nodejs.org/) (versi 18 atau lebih baru)
2. [PostgreSQL](https://www.postgresql.org/download/)
3. `npm` (sudah include bersama Node.js)
4. (Opsional) [Bruno](https://www.usebruno.com/) untuk test API

---

## 1. Install PostgreSQL

### Windows

1. Download installer dari [postgresql.org/download/windows](https://www.postgresql.org/download/windows/).
2. Install seperti biasa, catat **password** user `postgres`.
3. Buka **pgAdmin 4**.
4. Klik kanan pada **Databases** → **Create** → **Database**.
5. Beri nama `hearts_db`, lalu klik **Save**.

### Mac

```bash
brew install postgresql
brew services start postgresql
createdb hearts_db
```

### Linux (Ubuntu/Debian)

```bash
sudo apt update
sudo apt install postgresql postgresql-contrib
sudo systemctl start postgresql
sudo -u postgres createdb hearts_db
sudo -u postgres psql -c "ALTER USER postgres WITH PASSWORD 'password_baru';"
```

---

## 2. Clone Repository

```bash
git clone https://github.com/maul-PG/hearts_mobile.git
cd hearts_mobile
```

> Folder backend berada di root repository bersama project mobile Flutter.

---

## 3. Install Dependencies

```bash
npm install
```

---

## 4. Setup Environment

1. Copy file `.env.example` menjadi `.env`.

```bash
cp .env.example .env
```

2. Edit `.env` sesuai konfigurasi PostgreSQL lokal kamu.

```env
PORT=5001
DATABASE_URL="postgresql://postgres:PASSWORD_KAMU@localhost:5432/hearts_db?schema=public"
```

Ganti `PASSWORD_KAMU` dengan password user PostgreSQL kamu.

> **Peringatan:** Jangan pernah mengisi password VPS kamu di dalam file `.env` lokal atau meng-pushnya ke Git.

---

## 5. Setup Database

### Jalankan migrasi untuk membuat tabel

```bash
npm run db:migrate
```

Saat pertama kali, Prisma akan bertanya nama migration. Ketik saja `init`, lalu tekan Enter.

### Isi data dummy

```bash
npm run db:seed
```

Perintah ini akan mengisi database dengan:
- 2 buyer, 2 seller, 1 authenticator
- 3 drop off center
- 4 produk
- 2 lelang, 2 sertifikat
- Transaksi, wishlist, log AI, dan saran-kesan

### Reset database kapan saja

```bash
npm run db:reset
```

Perintah ini akan menghapus semua tabel, membuat ulang, dan menjalankan seed.

### Buka Prisma Studio (database GUI)

```bash
npm run db:studio
```

---

## 6. Jalankan Backend

```bash
npm run dev
```

Server akan berjalan di:

```text
http://localhost:5001
```

---

## 7. Test Endpoint

### Health Check

```bash
curl http://localhost:5001/api/health
```

### Get All Produk

```bash
curl http://localhost:5001/api/produk
```

### Login (gunakan data dari seed)

```bash
curl -X POST http://localhost:5001/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"budi@example.com","password":"password123"}'
```

---

## 8. Bruno API Collection

Folder `bruno/` berisi koleksi request yang bisa dibuka langsung dengan aplikasi **Bruno**.

Caranya:

1. Install Bruno dari [usebruno.com](https://www.usebruno.com/).
2. Buka Bruno → Open Collection → pilih folder `bruno/Hearts API`.
3. Jalankan request yang tersedia.

Setiap request sudah dikonfigurasi dengan base URL `http://localhost:5001/api` dan contoh body.

---

## Daftar Endpoint API

| Method | Endpoint | Keterangan |
|--------|----------|------------|
| GET | `/api/health` | Cek kesehatan server |
| GET | `/api/users` | Daftar semua user |
| POST | `/api/auth/register` | Registrasi user baru |
| POST | `/api/auth/login` | Login user |
| GET | `/api/produk` | Daftar produk (support `?search=` dan `?status=`) |
| GET | `/api/produk/:id` | Detail produk |
| POST | `/api/produk` | Tambah produk baru |
| GET | `/api/dropoffcenter` | Daftar drop off center |
| POST | `/api/dropoffcenter` | Tambah drop off center |
| GET | `/api/wishlist/:id_user` | Daftar wishlist user |
| POST | `/api/wishlist` | Tambah ke wishlist |
| POST | `/api/transaksi` | Buat transaksi baru |
| GET | `/api/transaksi/user/:id_user` | Riwayat transaksi user |
| GET | `/api/lelang` | Daftar lelang |
| POST | `/api/lelang/bid` | Pasang bid lelang |
| POST | `/api/log-ai` | Simpan log AI |
| POST | `/api/saran-kesan` | Kirim saran/ulasan |

---

## Workflow Development

```text
1. git pull origin main
2. npm install
3. cp .env.example .env  (lalu isi password PostgreSQL lokal)
4. npm run db:migrate
5. npm run db:seed
6. npm run dev
```

Setiap anggota mengembangkan di database lokalnya masing-masing. Jika ingin integrasi bersama, bisa gunakan VPS dengan konfigurasi terpisah, bukan `.env` default.

---

## Catatan Keamanan

- **File `.env` tidak pernah di-push ke Git.**
- Password database production/VPS hanya dishare melalui channel privat (bukan di repository).
- Untuk production/VPS, gunakan user PostgreSQL dengan hak akses terbatas.

---

## Scripts yang Tersedia

```bash
npm run dev          # Jalankan server development
npm run build        # Compile TypeScript
npm run start        # Jalankan hasil compile
npm run db:migrate   # Jalankan migrasi Prisma
npm run db:push      # Push schema langsung ke DB
npm run db:seed      # Isi data dummy
npm run db:reset     # Hapus & buat ulang DB + seed
npm run db:studio    # Buka Prisma Studio
```
