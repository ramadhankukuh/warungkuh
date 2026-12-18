import { Hono } from 'hono';

// Halaman legal publik untuk syarat App Mode Live di Meta for Developers
// (Privacy Policy URL + User Data Deletion URL). Tanpa data rahasia.
const legal = new Hono();

const gaya = `
  body { font-family: system-ui, sans-serif; max-width: 720px; margin: 0 auto;
         padding: 32px 20px; line-height: 1.6; color: #231a14; background: #f6e8dd; }
  h1 { font-size: 24px; margin: 0 0 4px; }
  h2 { font-size: 17px; margin: 24px 0 6px; }
  .kartu { background: #fff; border-radius: 20px; padding: 28px 24px;
           box-shadow: 0 10px 30px #0002; }
  small { color: #5a3a28; }
  a { color: #8a4b1f; }
`;

function halaman(judul: string, isi: string): string {
  return `<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>${judul} - WarungKuh</title>
<style>${gaya}</style>
</head>
<body>
  <div class="kartu">
    <h1>${judul}</h1>
    <small>WarungKuh POS — UMKM Warung Ajib, Bandungrejo, Mranggen, Demak</small>
    ${isi}
  </div>
</body>
</html>`;
}

legal.get('/legal/privacy', (c) =>
  c.html(
    halaman(
      'Kebijakan Privasi',
      `
    <p>WarungKuh POS adalah aplikasi pemesanan milik UMKM Warung Ajib di Bandungrejo, Mranggen, Demak. Kebijakan ini menjelaskan data apa yang kami kumpulkan dan bagaimana kami menggunakannya.</p>

    <h2>Data yang dikumpulkan</h2>
    <ul>
      <li>Nama dan alamat email dari akun Google atau Facebook yang kamu pakai untuk masuk.</li>
      <li>Nama pengguna (username) dan kata sandi terenkripsi (untuk akun lokal).</li>
      <li>Nomor telepon dan alamat pengiriman yang kamu isi saat memesan.</li>
      <li>Riwayat pesanan, rincian barang, ongkos kirim, dan bukti pembayaran.</li>
    </ul>

    <h2>Penggunaan data</h2>
    <ul>
      <li>Masuk ke aplikasi dan menampilkan profil akunmu.</li>
      <li>Memproses pesanan, pengiriman (RajaOngkir), dan pembayaran (Midtrans).</li>
      <li>Menampilkan riwayat belanja dan laporan penjualan kepada admin warung.</li>
    </ul>

    <h2>Berbagi data</h2>
    <p>Kami tidak menjual data pribadimu. Data hanya dibagikan seperlunya kepada penyedia layanan yang diperlukan untuk memproses pesanan: layanan ongkos kirim (RajaOngkir) dan layanan pembayaran (Midtrans), serta penyimpanan basis data (Turso).</p>

    <h2>Penyimpanan dan keamanan</h2>
    <p>Kata sandi disimpan dalam bentuk hash. Sesi login memakai token yang disimpan aman di perangkat. Data transaksi disimpan di basis data milik warung.</p>

    <h2>Penghapusan data</h2>
    <p>Lihat halaman <a href="/legal/data-deletion">Penghapusan Data</a> untuk meminta penghapusan akun dan data pribadimu.</p>

    <h2>Kontak</h2>
    <p>Pengelola Warung Ajib, Bandungrejo, Mranggen, Demak, Jawa Tengah. Kamu juga bisa menghubungi kami lewat menu Call Center atau SMS di aplikasi WarungKuh.</p>
    `,
    ),
  ),
);

legal.get('/legal/data-deletion', (c) =>
  c.html(
    halaman(
      'Penghapusan Data Pengguna',
      `
    <p>Kamu dapat meminta penghapusan akun dan data pribadimu dari WarungKuh POS kapan saja.</p>

    <h2>Data yang dihapus</h2>
    <ul>
      <li>Akun (nama, username, email, foto profil).</li>
      <li>Data konsumen (nomor telepon, alamat, lokasi tujuan pengiriman).</li>
      <li>Riwayat pesanan dan bukti pembayaran yang terkait akunmu.</li>
    </ul>

    <h2>Cara mengajukan</h2>
    <ol>
      <li>Hubungi pengelola Warung Ajib lewat menu <strong>Call Center</strong> atau <strong>SMS Center</strong> di aplikasi WarungKuh, atau datang langsung ke warung di <strong>Bandungrejo, Mranggen, Demak</strong>.</li>
      <li>Sebutkan nama akun/username atau akun Google/Facebook yang kamu pakai.</li>
      <li>Permintaan akan diproses paling lambat 7 hari kerja.</li>
    </ol>

    <h2>Catatan</h2>
    <p>Sebagian catatan transaksi dapat kami simpan lebih lama bila diwajibkan oleh ketentuan pembukuan atau hukum yang berlaku. Data tersebut tidak lagi dikaitkan dengan identitas pribadimu.</p>

    <p><a href="/legal/privacy">Kebijakan Privasi</a></p>
    `,
    ),
  ),
);

export default legal;
