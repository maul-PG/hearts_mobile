# Panduan Skenario Demo Presentasi Dosen — Hearts Collective
> **Aplikasi:** Hearts Collective (C2C Preloved Fashion Marketplace with Digital Garment Passport)  
> **Platform:** Flutter (Android & iOS) + Node.js (Express & Prisma) + PostgreSQL (Neon) + Cloudinary  
> **Backend Production:** `https://hearts-api.onrender.com`  
> **Kredensial Demo:** Semua password adalah `password123`  
> - `buyer1@hearts.id` (`username: santosa_thrift`) — Akun Pembeli Utama (Saldo Rp2.500.000)
> - `seller1@hearts.id` (`username: archie_vintage`) — Akun Penjual Lokal Jakarta (Saldo Rp2.500.000)
> - `curator.london@hearts.id` (`username: camden_archive`) — Kurator Internasional London (Saldo Rp2.500.000)
> - `admin@hearts.id` (`username: hearts_admin`) — Admin Dashboard Lelang

---

## Persiapan Sebelum Demo

### Opsi A — Production (Render + Neon, tanpa jalankan backend lokal)
```powershell
flutter run
```
Aplikasi langsung terhubung ke `https://hearts-api.onrender.com`. Tidak perlu langkah lain.

> Render Starter bisa cold-start ~15 detik pada request pertama. Lakukan satu login terlebih dahulu sebelum demo dimulai.

### Opsi B — Development Lokal (USB Physical Device)
```powershell
# Terminal 1: jalankan backend
cd backend
npm run dev

# Terminal 2: ADB reverse + flutter run
adb reverse tcp:3000 tcp:3000
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:3000
```

---

## 13 Langkah Skenario Presentasi di Depan Dosen

### Langkah 1: Autentikasi Cepat & Demo Quick Fill
- Buka aplikasi, tunjukkan halaman Login dengan desain editorial *Vestiaire Collective*.
- Tekan tombol chip **`buyer1@hearts.id`** (form otomatis terisi kata sandi `password123`).
- Tekan **"MASUK KE AKUN"** $\rightarrow$ aplikasi seketika masuk ke Menu Utama (5 Tab).

### Langkah 2: Konversi 4 Mata Uang & Kalkulator Lintas Negara (Tab 1 Explore)
- Di bagian atas layar (AppBar), ubah dropdown mata uang dari **IDR** ke **USD**, lalu ke **GBP** atau **EUR**.
- Tunjukkan ke dosen bahwa seluruh nominal harga di katalog preloved berubah secara *real-time* sesuai kurs aktif.
- Tekan ikon **Kalkulator Lintas Negara** di AppBar $\rightarrow$ ketik nominal harga dan tunjukkan konversi 4 mata uang serta 4 zona waktu (WIB, WITA, WIT, London).

### Langkah 3: Exclusive Timed Vintage Drop 4 Zona Waktu (FR-16, FR-21, FR-35)
- Pada carousel bagian atas, tunjukkan produk *Exclusive Timed Vintage Drop*.
- Perlihatkan **Live Countdown Timer** yang menghitung mundur setiap detik.
- Tunjukkan jadwal rilis serentak dalam 4 zona waktu: **WIB, WITA, WIT, dan London (GMT/BST)**.
- Tekan tombol **"Remind Me"** $\rightarrow$ tunjukkan konfirmasi bahwa notifikasi pengingat lokal telah dijadwalkan via `flutter_local_notifications`.

### Langkah 4: Keranjang & Wishlist Offline-First Hive (FR-06, FR-07)
- Tekan ikon Hati pada kartu produk untuk memasukkan barang ke **Wishlist**.
- Buka salah satu produk, tekan **"+ Keranjang"** $\rightarrow$ item masuk ke `wishlist_cart_box` Hive terenkripsi AES-256.
- Nyalakan **Mode Pesawat (Airplane Mode)** pada HP/emulator $\rightarrow$ tunjukkan banner **"Mode Offline — Menampilkan data lokal dari Hive"** otomatis muncul, dan keranjang belanja tetap dapat dibuka tanpa internet!

### Langkah 4B: Visual Search "Cari dengan Foto" + Analisis AI
- Dari Home atau Search, tekan ikon **Cari dengan Foto**.
- Ambil foto produk lewat **Kamera** atau **Galeri**.
- Tunjukkan hasil pencarian katalog Hearts Collective, lalu kartu **Analisis AI** berisi ringkasan outfit, item terdeteksi, warna, dan style tags.
- Tekan tombol **Shopee** atau **Tokopedia** untuk langsung membuka pencarian marketplace memakai keyword pertama.
- Kalau aplikasi marketplace tidak tersedia, tekan **"Salin kata kunci"** untuk menempel keyword secara manual.

### Langkah 5: Sensor Gyroscope Parallax 3D & Stiker Hologram (FR-24)
- Buka halaman **Detail Produk**.
- **Miringkan HP ke kiri/kanan/atas/bawah** di depan dosen:
  1. Foto detail pakaian bergerak bergeser secara *3D Parallax Tilt* (dilengkapi indikator sudut kemiringan sensor).
  2. Stiker **Hologram** pada kartu *Digital Garment Passport* memantulkan kilau gradasi warna dinamis mengikuti sudut kemiringan ponsel secara 60 FPS.

### Langkah 6: Audit Kriptografi Blockchain SHA-256 (FR-29, FR-31, FR-41)
- Masih di halaman Detail Produk, gulir ke kartu **Digital Garment Passport**.
- Tunjukkan rantai blok transaksi (`Block #0 Genesis`, `Block #1`, dll.), lengkap dengan `previousHash` dan `currentHash` berfont *monospace*.
- Tekan tombol **"Verify Chain Authenticity"** $\rightarrow$ sistem memverifikasi rantai hash dan menampilkan dialog hasil audit: **`VERIFIED (Authentic SHA-256 Chain)`**.

### Langkah 7: Checkout In-App Escrow Hearts Pay (FR-15, FR-36)
- Tekan tombol **"BELI VIA HEARTS PAY"** $\rightarrow$ `CheckoutSheet` terbuka.
- Tunjukkan rincian saldo pembeli, potongan voucher, dan total pembayaran escrow.
- Jika fitur biometrik aktif, verifikasi sidik jari/wajah Anda untuk otorisasi pembayaran.
- Tekan **"KONFIRMASI BAYAR VIA ESCROW"** $\rightarrow$ saldo terpotong dan muncul notifikasi lokal: *"Pembayaran Escrow Berhasil! Dana ditahan di Hearts Pay"*.

### Langkah 8: Tab 2 — Peta LBS OpenStreetMap & Safe COD Spots (FR-25, FR-26)
- Pindah ke **Tab 2 (Thrift Hub)** $\rightarrow$ sub-tab **LBS Radar**.
- Tunjukkan peta OpenStreetMap yang menampilkan:
  1. **Marker Biru:** Posisi Anda saat ini.
  2. **Marker Merah/Indigo:** Lokasi pakaian preloved terdekat dari penjual (klik marker untuk melihat mini-card & jarak km).
  3. **Marker Hijau Perisai:** Titik temu **Safe COD Spot** terverifikasi (klik untuk melihat nama mall/stasiun & alamat lengkap).

### Langkah 9: Tab 2 — Sensor Accelerometer Shake Roulette (FR-23)
- Pindah ke sub-tab **Shake Roulette**.
- Tunjukkan visualisasi meter bar sensor Accelerometer ($m/s^2$) yang bergerak aktif saat HP digerakkan.
- **Guncangkan HP secara kuat ($\ge 15\text{ m/s}^2$)** atau tekan tombol *"⚡ Uji Simulasi Guncangan (Emulator)"*.
- Animasi gantungan berputar dan memunculkan pop-up kejutan **"Hidden Gem Found!"**.

### Langkah 10: Tab 2 — AI Personal Stylist Chatbot Gemini (FR-28)
- Pindah ke sub-tab **AI Stylist**.
- Tekan salah satu chip cepat: *"Rekomendasi outfit streetwear Y2K dari katalog"*.
- AI Stylist membalas dengan saran padu-padan berkelas serta menampilkan kartu produk katalog yang direkomendasikan dan bisa langsung diklik.

### Langkah 11: Tab 2 — Mini-Game 2D Thrift Catch & Klaim Voucher Diskon (FR-32, FR-33, FR-34)
- Pindah ke sub-tab **Thrift Catch**.
- Tekan **"Mulai Main (30 Detik)"** $\rightarrow$ geser keranjang *Thrift Bag* untuk menangkap jaket/sepatu (+10 poin) dan hindari pakaian berjamur (-15 poin).
- Setelah 30 detik dan skor $\ge 100$, tekan **"🎁 KLAIM VOUCHER DISKON"** $\rightarrow$ notifikasi lokal berbunyi dan voucher otomatis tersimpan.
- Buka kembali Tab 1 Checkout, tunjukkan voucher tersebut langsung muncul sebagai chip pilihan diskon!

### Langkah 12: Tab 4 & Tab 5 — Evaluasi PAM, One-Click Relist, & Logout
- Buka **Tab 4 (Saran PAM)**: Tunjukkan identitas kelompok dan coba isi kesan/saran dengan rating 5 bintang $\rightarrow$ data tersimpan instan di Hive dan tersinkron ke PostgreSQL.
- Buka **Tab 5 (Profil)**:
  1. Tunjukkan kartu saldo Hearts Pay dan buka **"Mutasi Ledger"** (tunjukkan riwayat `ESCROW_HOLD`, `AUCTION_HOLD`, `AUCTION_REFUND`).
  2. Buka **"Pesanan & Escrow Saya"** $\rightarrow$ tekan **"Pesanan Diterima"** $\rightarrow$ dana cair ke penjual dan sistem mencetak **Block #n baru di Blockchain**!
  3. Pada pesanan yang telah selesai (`COMPLETED`), tekan **"One-Click Relist"** $\rightarrow$ masukkan harga baru $\rightarrow$ barang langsung tayang kembali di katalog dengan rantai blockchain yang sama.
  4. Tekan **"LOGOUT DARI AKUN"** $\rightarrow$ sesi JWT dicabut dari server dan aplikasi kembali ke layar Login.

### Langkah 13: Timed Drop Lelang — Siklus Penuh (FR-16 Extended)

#### A. Penjual mengajukan lelang (login sebagai `seller1@hearts.id`)
1. Tab 5 Profil → **"Lelang Saya"** — tunjukkan daftar pengajuan.
2. Tab 3 Jual → aktifkan toggle **"Timed Drop"** → aktifkan **"Ajukan sebagai Lelang"**.
3. Isi **Harga Awal Usulan** (mis. Rp500.000) → tekan **"TAYANGKAN"**.
4. Kembali ke "Lelang Saya" → status baru muncul **"Menunggu review admin"**.

#### B. Admin menyetujui lelang (login sebagai `admin@hearts.id`)
1. Tab 5 Profil → **"Admin Dashboard"** → tab **"Lelang"** → filter **PENDING**.
2. Tekan tile lelang → sheet review terbuka.
3. Aktifkan toggle **"Tandai produk sebagai Rare"** (wajib).
4. Isi kelipatan bid dan jadwal buka/tutup → tekan **"Setujui & Jadwalkan"**.

#### C. Pembeli bid (login sebagai `buyer1@hearts.id`)
1. Tab 1 Home → carousel Timed Drops → produk bertanda **"LELANG AKTIF"**.
2. Tunjukkan countdown timer yang menggunakan waktu server (tersinkron).
3. Buka detail lelang → tekan **"Pasang Penawaran"**.
4. Bid dalam 2 menit terakhir → tunjukkan **anti-sniping**: waktu diperpanjang otomatis.
5. Menangkan lelang → status berubah **"MENUNGGU PEMBAYARAN"**.
6. Tekan **"Bayar Sekarang via Hearts Pay"** → tunjukkan `heldAmountIdr` yang diperhitungkan ke saldo tersedia → konfirmasi checkout.

#### D. Skenario Blacklist (opsional untuk demo advanced)
- Batalkan pembayaran melebihi 24 jam (atau panggil admin: Dashboard → Users → toggle Blacklist pada akun buyer).
- Login kembali sebagai buyer → coba buka lelang aktif → banner **"Akun diblacklist dari lelang"** muncul, tombol bid nonaktif.
- Admin cabut blacklist → buyer bisa bid kembali.
