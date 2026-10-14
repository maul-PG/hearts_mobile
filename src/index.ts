import express, { Request, Response } from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import { PrismaClient } from '@prisma/client';

dotenv.config();

const app = express();
export const prisma = new PrismaClient();

app.use(cors());
app.use(express.json());

app.get('/api/health', (req: Request, res: Response) => {
  res.json({
    status: 'ok',
    message: 'Hearts Collection API is connected and running',
    timestamp: new Date().toISOString()
  });
});

app.get('/api/dropoffcenter', async (req: Request, res: Response) => {
  try {
    const data = await prisma.drop_off_center.findMany();
    res.json({ status: 'success', data });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal mengambil data drop off center' });
  }
});

app.post('/api/dropoffcenter', async (req: Request, res: Response) => {
  try {
    const { nama_tempat, koordinat_gps } = req.body;
    const baru = await prisma.drop_off_center.create({
      data: { nama_tempat, koordinat_gps }
    });
    res.status(201).json({ status: 'success', data: baru });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal menambah drop off center' });
  }
});

app.post('/api/auth/register', async (req: Request, res: Response) => {
  try {
    const { nama, email, password, no_telepon, role } = req.body;
    const userBaru = await prisma.user.create({
      data: {
        nama,
        email,
        password_hash: password,
        no_telepon,
        role: role || 'BUYER'
      }
    });
    res.status(201).json({
      status: 'success',
      message: 'Registrasi berhasil',
      data: {
        id_user: userBaru.id_user,
        nama: userBaru.nama,
        email: userBaru.email,
        role: userBaru.role
      }
    });
  } catch (error: any) {
    res.status(400).json({ status: 'error', message: error.message || 'Gagal registrasi' });
  }
});

app.post('/api/auth/login', async (req: Request, res: Response) => {
  try {
    const { email, password } = req.body;
    const user = await prisma.user.findUnique({ where: { email } });

    if (!user || user.password_hash !== password) {
      return res.status(401).json({ status: 'error', message: 'Email atau password salah' });
    }

    res.json({
      status: 'success',
      message: 'Login berhasil',
      data: {
        id_user: user.id_user,
        nama: user.nama,
        email: user.email,
        role: user.role
      }
    });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal login' });
  }
});

app.get('/api/users', async (req: Request, res: Response) => {
  try {
    const users = await prisma.user.findMany({
      select: {
        id_user: true,
        nama: true,
        email: true,
        no_telepon: true,
        role: true,
        foto_profil: true
      }
    });
    res.json({ status: 'success', data: users });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal mengambil user' });
  }
});

app.get('/api/produk', async (req: Request, res: Response) => {
  try {
    const { search, status } = req.query;
    const filter: any = {};

    if (search) {
      filter.nama_barang = { contains: String(search), mode: 'insensitive' };
    }
    if (status) {
      filter.status_kurasi = String(status);
    }

    const data = await prisma.produk.findMany({
      where: filter,
      include: {
        seller: {
          select: { id_user: true, nama: true, email: true }
        },
        sertifikat: true
      }
    });
    res.json({ status: 'success', data });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal mengambil data produk' });
  }
});

app.get('/api/produk/:id', async (req: Request, res: Response) => {
  try {
    const id = parseInt(req.params.id as string);
    const item = await prisma.produk.findUnique({
      where: { id_produk: id },
      include: {
        seller: { select: { id_user: true, nama: true } },
        sertifikat: true,
        lelang: true
      }
    });
    if (!item) return res.status(404).json({ status: 'error', message: 'Produk tidak ditemukan' });
    res.json({ status: 'success', data: item });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal mengambil detail produk' });
  }
});

app.post('/api/produk', async (req: Request, res: Response) => {
  try {
    const { nama_barang, harga_asli, foto_360, id_seller } = req.body;
    const baru = await prisma.produk.create({
      data: {
        nama_barang,
        harga_asli: parseFloat(harga_asli),
        foto_360,
        id_seller: parseInt(id_seller)
      }
    });
    res.status(201).json({ status: 'success', data: baru });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal menambah produk' });
  }
});

app.get('/api/wishlist/:id_user', async (req: Request, res: Response) => {
  try {
    const id_user = parseInt(req.params.id_user as string);
    const data = await prisma.wishlist.findMany({
      where: { id_user },
      include: { produk: true }
    });
    res.json({ status: 'success', data });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal mengambil wishlist' });
  }
});

app.post('/api/wishlist', async (req: Request, res: Response) => {
  try {
    const { id_user, id_produk } = req.body;
    const baru = await prisma.wishlist.create({
      data: {
        id_user: parseInt(id_user),
        id_produk: parseInt(id_produk)
      }
    });
    res.status(201).json({ status: 'success', data: baru });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal menambah wishlist' });
  }
});

app.post('/api/transaksi', async (req: Request, res: Response) => {
  try {
    const { id_buyer, id_produk, total_harga, mata_uang } = req.body;
    const transaksi = await prisma.transaksi.create({
      data: {
        id_buyer: parseInt(id_buyer),
        id_produk: parseInt(id_produk),
        total_harga: parseFloat(total_harga),
        mata_uang: mata_uang || 'IDR',
        status: 'SUCCESS'
      }
    });
    res.status(201).json({ status: 'success', data: transaksi });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal membuat transaksi' });
  }
});

app.get('/api/transaksi/user/:id_user', async (req: Request, res: Response) => {
  try {
    const id_buyer = parseInt(req.params.id_user as string);
    const data = await prisma.transaksi.findMany({
      where: { id_buyer },
      include: { produk: true }
    });
    res.json({ status: 'success', data });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal mengambil riwayat transaksi' });
  }
});

app.get('/api/lelang', async (req: Request, res: Response) => {
  try {
    const data = await prisma.lelang.findMany({
      include: { produk: true }
    });
    res.json({ status: 'success', data });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal mengambil data lelang' });
  }
});

app.post('/api/lelang/bid', async (req: Request, res: Response) => {
  try {
    const { id_lelang, id_buyer, harga_bid } = req.body;
    const updateLelang = await prisma.lelang.update({
      where: { id_lelang: parseInt(id_lelang) },
      data: {
        id_buyer_tertinggi: parseInt(id_buyer),
        harga_bid: parseFloat(harga_bid)
      }
    });
    res.json({ status: 'success', message: 'Bid berhasil dipasang', data: updateLelang });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal melakukan bid lelang' });
  }
});

app.post('/api/log-ai', async (req: Request, res: Response) => {
  try {
    const { id_user, pesan_prompt, respon_ai } = req.body;
    const baru = await prisma.log_ai.create({
      data: {
        id_user: parseInt(id_user),
        pesan_prompt,
        respon_ai
      }
    });
    res.status(201).json({ status: 'success', data: baru });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal menyimpan log AI' });
  }
});

app.post('/api/saran-kesan', async (req: Request, res: Response) => {
  try {
    const { id_user, isi_saran, rating } = req.body;
    const baru = await prisma.saran_kesan.create({
      data: {
        id_user: parseInt(id_user),
        isi_saran,
        rating: parseInt(rating)
      }
    });
    res.status(201).json({ status: 'success', message: 'Terima kasih atas ulasannya!', data: baru });
  } catch (error) {
    res.status(500).json({ status: 'error', message: 'Gagal menyimpan saran kesan' });
  }
});

const PORT = process.env.PORT || 5001;
app.listen(PORT, () => {
  console.log(`Server Hearts API running on http://127.0.0.1:${PORT}`);
});