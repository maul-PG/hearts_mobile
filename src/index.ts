import express, { Request, Response } from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import { PrismaClient } from '@prisma/client';

dotenv.config();

const app = express();
export const prisma = new PrismaClient();

app.use(cors());
app.use(express.json());

// Endpoint Tes Koneksi
app.get('/api/health', (req: Request, res: Response) => {
  res.json({
    status: 'ok',
    message: 'Hearts Collection API is connected and running',
    timestamp: new Date().toISOString()
  });
});

// Endpoint Contoh Ambil Produk (Katalog)
app.get('/api/produk', async (req: Request, res: Response) => {
  try {
    const data = await prisma.produk.findMany({
      include: {
        seller: {
          select: { id_user: true, nama: true, email: true }
        }
      }
    });
    res.json(data);
  } catch (error) {
    res.status(500).json({ error: 'Gagal mengambil data produk' });
  }
});

const PORT = process.env.PORT || 5001;
app.listen(PORT, () => {
  console.log(`Server Hearts API running on http://127.0.0.1:${PORT}`);
});
