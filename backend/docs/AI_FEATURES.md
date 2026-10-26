# AI Features — Method & Measured Accuracy

Dokumen ini menjelaskan tiga fitur AI di Hearts Collective, cara mengukurnya, dan
angka hasil pengujian apa adanya (termasuk hasil negatif). Semua angka di bawah
dihasilkan oleh skrip yang ada di repo, bukan estimasi.

| Fitur | Endpoint | Metrik utama |
|---|---|---|
| AI Stylist (LLM-driven) | `POST /api/ai/stylist-chat` | 56 assertion perilaku |
| Smart Price Estimator | `POST /api/ai/price-estimate` | MAE / MAPE / median AE |
| Visual Search ("Cari dengan Foto") | `POST /api/ai/visual-search` | Top-1 / Top-3 / MRR |

---

## 1. Smart Price Estimator

### Prinsip desain

Angka harga **tidak pernah** dihasilkan oleh LLM. Harga selalu berasal dari
perhitungan deterministik terhadap harga produk nyata di katalog:

1. Kandidat pembanding dibatasi pada kategori yang sama.
2. Kemiripan dihitung dari tag yang beririsan, dibobot **IDF** — tag yang muncul
   di hampir semua produk ("Vintage", "Black") otomatis berbobot rendah,
   sedangkan tag langka (nama brand, label archive) berbobot tinggi.
3. Bonus kecil untuk kondisi dan ukuran yang sama.
4. Ambil `k = 9` pembanding teratas, lalu ambil **median** harganya.
5. Jika pembanding < 3, jatuh ke median kategori; jika kategori kosong, median
   katalog.

LLM hanya menulis deskripsi dan style tags. Harga yang dikirim ke LLM sebagai
konteks, dan `suggestedPriceIdr` di response selalu diambil dari hasil
perhitungan — bukan dari teks model.

### Protokol evaluasi

- Katalog: 131 produk `AVAILABLE`.
- Split deterministik berdasarkan ID: 105 train / 26 test (20%).
- **Produk test dikeluarkan dari pool pembanding**, jadi estimator tidak pernah
  melihat harga yang sedang ditebak.
- Baseline memakai split dan pool yang sama.

### Hasil (26 sampel uji)

| Metode | N | MAE | MAPE | Median AE |
|---|---|---|---|---|
| Global median | 26 | Rp30.727.577 | 167,8% | Rp35.766.000 |
| Category median | 26 | Rp18.572.885 | 180,1% | Rp4.137.500 |
| Category + condition | 26 | Rp19.544.269 | 182,7% | Rp6.882.500 |
| **Comparables (fitur)** | 26 | **Rp15.719.442** | **137,0%** | Rp5.422.000 |

- MAE turun **15,4%** dan MAPE turun **23,9%** dibanding baseline median
  kategori.
- Median AE lebih tinggi daripada baseline kategori (Rp5,42 jt vs Rp4,14 jt):
  baseline kategori sangat stabil untuk barang "biasa", sedangkan pembanding
  lebih akurat untuk barang mahal yang mendominasi risiko harga. Trade-off ini
  dilaporkan, bukan disembunyikan.
- Kesalahan terburuk: `Black Hermès Leather jacket` ditebak Rp51,9 jt
  (aktual Rp160,9 jt) — kasus langka dengan pembanding yang jauh lebih murah.

### Sensitivitas jumlah pembanding (post hoc, tidak dipakai memilih `k`)

| k | MAE | MAPE |
|---|---|---|
| 3 | Rp18.467.154 | 206% |
| 5 | Rp18.052.481 | 186% |
| 9 | Rp15.719.442 | 137% |
| 15 | Rp18.513.327 | 184% |
| 25 | Rp18.718.327 | 186% |

`k = 9` ditetapkan sebagai konstanta desain (bilangan ganjil, ±10% katalog)
sebelum evaluasi; tabel di atas hanya analisis sensitivitas.

### Hasil negatif yang penting

- **LLM sebagai pemilih pembanding diuji dan ditolak.** Model diminta memilih 5
  ID pembanding dari katalog, lalu mediannya dihitung. Hasilnya: MAE Rp19,56 jt
  (lebih buruk dari Rp15,72 jt), MAPE 195%, dan 10 dari 26 permintaan gagal
  menghasilkan ID yang valid. Kesimpulan: model bahasa bukan retriever yang
  andal untuk tugas ini, dan angka tetap harus dari perhitungan.
- **Shrinkage ke prior kategori diuji dan dihapus.** Bobot campuran 0,25/0,5/0,75
  tidak pernah mengalahkan pembanding murni pada MAE dan MAPE sekaligus, jadi
  kompleksitasnya dibuang.

### Batasan

- 26 sampel uji kecil; selisih beberapa persen belum signifikan secara statistik.
- Katalog sangat skewed (Rp781 rb – Rp395 jt), sehingga MAPE tinggi secara
  absolut. MAE/MAPE dibandingkan antar-metode, bukan terhadap nol.
- Brand tidak punya kolom sendiri; brand hanya hidup di `styleTags` dan judul.
  Produk dengan brand unik (satu-satunya di katalog) otomatis kehilangan sinyal
  termahal.

---

## 2. Visual Search ("Cari dengan Foto")

### Cara kerja

1. `scripts/index-product-embeddings.js` meng-embed semua foto produk dengan
   `gemini-embedding-2` (3072 dimensi, ruang vektor yang sama untuk teks dan
   gambar) dan menyimpannya sebagai float32 base64 di
   `backend/data/product-embeddings.json`.
2. `POST /api/ai/visual-search` menerima foto, meng-embed-nya, lalu menghitung
   cosine similarity **brute force** terhadap seluruh index.
3. Kandidat teratas dihidrasi ulang dari database (judul, harga, kondisi) dan
   difilter `status = AVAILABLE`.
4. Setelah pencarian katalog berhasil, Gemini Vision menganalisis foto untuk
   menghasilkan ringkasan outfit, item terdeteksi, warna, style tags, dan keyword
   marketplace. Analisis ini bersifat best-effort: kalau gagal, response tetap
   berisi hasil pencarian katalog dengan `analysis: null`.

Dengan katalog ratusan item, brute force lebih cepat dan lebih sederhana
daripada menambah vector database. Tidak ada training model.

### Protokol evaluasi

- Index saat evaluasi: 131 produk. Query: 30 produk yang di-hold-out (diambil
  merata dari katalog).
- Foto query dibuat dari foto produk itu sendiri lewat transformasi Cloudinary,
  sehingga tidak ada gambar identik:
  - **mild**: `w_320,h_320,c_fill,g_center,a_8,e_brightness:-8,q_auto`
    (re-crop, resize, rotasi 8°, sedikit gelap)
  - **harsh**: `w_220,h_220,c_fill,g_center,a_22,e_grayscale,e_blur:200,q_auto`
    (zoom agresif, rotasi 22°, grayscale, blur)
- Ground truth: produk asal foto.
- Kontrol: query teks (`judul + deskripsi`) terhadap index gambar yang sama,
  untuk menunjukkan nilai tambah input visual.

### Hasil (30 query)

| Retriever | N | Top-1 | Top-3 | MRR | Rata-rata similarity |
|---|---|---|---|---|---|
| **Image (mild) — fitur** | 30 | **100,0%** | 100,0% | **1,000** | 0,901 |
| **Image (harsh)** | 30 | 90,0% | 100,0% | 0,944 | 0,809 |
| Text (kontrol) | 30 | 60,0% | 73,3% | 0,657 | 0,427 |

Interpretasi:

- Pada variasi fotografi ringan, foto selalu menemukan dirinya sendiri di
  peringkat 1 (30/30).
- Pada distorsi berat (zoom 220px, rotasi 22°, grayscale, blur), Top-1 turun ke
  90% tapi Top-3 tetap 100% — barang yang benar masih muncul di tiga teratas.
- Query teks hanya mencapai Top-1 60% pada index yang sama, dengan similarity
  rata-rata jauh lebih rendah (0,427 vs 0,901). Ini menunjukkan sinyal visual
  memang menambah kemampuan yang tidak dimiliki pencarian teks.

### Batasan

- Query dibuat dari foto produk yang sama, hanya diubah secara fotografi. Ini
  mengukur ketahanan terhadap variasi pengambilan gambar (crop, rotasi,
  pencahayaan, blur), **bukan** kemampuan mengenali instance lain dari model
  barang yang sama. Untuk itu dibutuhkan query foto eksternal dan label manual.
- Evaluasi hanya mengukur ranking (apakah barang benar muncul di atas), belum
  mengukur precision saat barang benar-benar tidak ada di katalog.
- Analisis outfit memakai Gemini Vision dan tidak memengaruhi ranking. Jika
  model timeout, quota habis, atau mengembalikan JSON tidak valid, field
  `analysis` bernilai `null` dan pencarian katalog tetap berjalan.

---

## 3. Cara Menjalankan Ulang

```bash
cd backend

npm run ai:index-embeddings     # bangun/refresh index visual (incremental)
npm run ai:eval-pricing         # tabel akurasi harga (butuh DB)
npm run ai:eval-visual-search   # tabel akurasi visual search (butuh index)
npm run ai:verify               # contract test offline (tanpa DB/Gemini)
npm run ai:verify:integration   # 29 assertion endpoint harga + visual search (butuh DB)
npm run ai:verify:all           # offline + integration
```

Semua skrip memuat `.env` lewat `src/config/env.js`, jadi nilai
`GEMINI_API_KEY` dari file selalu menang di development walau ada variabel
environment OS yang menimpanya.

Index embedding di-cache di memori proses, jadi **restart server** setelah
menjalankan `ai:index-embeddings` agar index baru terpakai.

Untuk Render, index di-commit ke repo supaya tidak perlu build step tambahan.
Setelah katalog berubah (seed, produk baru, atau foto produk diganti), jalankan
ulang `npm run ai:index-embeddings`, lalu commit
`backend/data/product-embeddings.json` dan push. Script ini incremental: hanya
produk baru atau yang `imageUrl`-nya berubah yang di-embed ulang.

Saat startup, server membandingkan index dengan produk `AVAILABLE` dan menulis
log `visual index fresh` atau `visual index stale` berisi jumlah `missing`,
`changed`, dan `orphaned`. Jika statusnya stale, jalankan ulang
`npm run ai:index-embeddings` lalu restart server.

---

## 4. Kontrak API

### `POST /api/ai/price-estimate`

Auth: Bearer. Body:

```json
{
  "title": "Black Burberry Leather Jacket",
  "category": "Outerwear",
  "size": "M",
  "conditionRating": "Used - Very Good",
  "brand": "Burberry",
  "styleTags": ["Burberry", "Leather"],
  "excludeProductId": "uuid-opsional"
}
```

Response (dipotong):

```json
{
  "suggestedPriceIdr": 6950000,
  "lowIdr": 3420000,
  "highIdr": 9030000,
  "method": "COMPARABLES",
  "sampleSize": 9,
  "comparableMedianIdr": 6950000,
  "categoryMedianIdr": 4200000,
  "comparables": [
    { "id": "...", "title": "Black Burberry Jacket", "priceIdr": 9359000, "similarity": 3.734 }
  ],
  "usedTags": ["burberry", "outerwear"]
}
```

`method` bisa `COMPARABLES`, `CATEGORY_MEDIAN`, atau `GLOBAL_MEDIAN` — UI wajib
menampilkan mana yang dipakai agar pengguna tahu tingkat keyakinannya.

### `POST /api/ai/visual-search`

Auth: Bearer. `multipart/form-data` dengan field `image` (maks 5MB, JPG/PNG/WEBP).

```json
{
  "matches": [
    { "id": "...", "title": "...", "priceIdr": 9031000, "similarity": 0.94 }
  ],
  "analysis": {
    "isFashion": true,
    "outfitSummary": "Look kasual dengan jaket denim cropped dan wide-leg jeans.",
    "items": [
      {
        "itemType": "Cropped denim jacket",
        "category": "Outerwear",
        "colors": ["Biru"],
        "styleTags": ["Casual", "Y2K"]
      }
    ],
    "searchKeywords": ["jaket denim cropped", "wide leg jeans", "outfit casual"]
  },
  "indexSize": 120,
  "model": "gemini-embedding-2"
}
```

`analysis` bisa bernilai `null` jika Gemini Vision gagal atau quota habis;
field `matches` tetap valid. Error yang mungkin: `IMAGE_REQUIRED` (400),
`NO_VISUAL_MATCH` (404), `INDEX_MISSING` (503, index belum dibangun),
`AI_RATE_LIMIT` (429).
