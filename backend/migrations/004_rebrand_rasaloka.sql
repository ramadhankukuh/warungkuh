-- Rebranding WarungKuh -> RasaLoka: katalog oleh-oleh khas Semarang.
-- p1-p5 diganti sesuai lib/data/products.dart, p6 lama dinonaktifkan agar
-- riwayat detailjual yang mereferensikannya tetap aman.

UPDATE produk SET
  nama = 'Lumpia Semarang',
  nama_lengkap = 'Lumpia Semarang Isi 5',
  subtitle = 'Isi 5 rol, saus tauco',
  kategori = 'camilan',
  kategori_label = 'Camilan khas',
  harga = 25000,
  stok = 24,
  berat_gram = 500,
  deskripsi = 'Lumpia kulit renyah berisi rebung, ayam, dan telur, disajikan dengan saus tauco manis pedas khas Semarang.',
  gambar = 'assets/products/lumpia_semarang.jpg',
  aktif = 1
WHERE id = 'p1';

UPDATE produk SET
  nama = 'Bandeng Presto',
  nama_lengkap = 'Bandeng Presto Khas Semarang',
  subtitle = '1 ekor, siap goreng',
  kategori = 'camilan',
  kategori_label = 'Camilan khas',
  harga = 45000,
  stok = 15,
  berat_gram = 400,
  deskripsi = 'Bandeng segar dimasak presto hingga durinya lunak, dibumbui rempah ketumbar dan bawang, siap digoreng atau dikukus.',
  gambar = 'assets/products/bandeng_presto.jpg',
  aktif = 1
WHERE id = 'p2';

UPDATE produk SET
  nama = 'Wingko Babat',
  nama_lengkap = 'Wingko Babat Kelapa Muda',
  subtitle = 'Isi 10 potong',
  kategori = 'camilan',
  kategori_label = 'Camilan khas',
  harga = 20000,
  stok = 30,
  berat_gram = 600,
  deskripsi = 'Kue tradisional Semarang dari ketan, kelapa muda parut, dan gula pasir, dipanggang hingga harum dan legit.',
  gambar = 'assets/products/wingko_babat.jpg',
  aktif = 1
WHERE id = 'p3';

UPDATE produk SET
  nama = 'Tahu Bakso',
  nama_lengkap = 'Tahu Bakso Sapi Semarang',
  subtitle = 'Isi 10 pcs',
  kategori = 'camilan',
  kategori_label = 'Camilan khas',
  harga = 18000,
  stok = 20,
  berat_gram = 500,
  deskripsi = 'Tahu kulit gurih berisi adonan bakso sapi dan ayam berbumbu, tinggal goreng sebentar untuk camilan hangat.',
  gambar = 'assets/products/tahu_bakso.jpg',
  aktif = 1
WHERE id = 'p4';

UPDATE produk SET
  nama = 'Wedang Rempah',
  nama_lengkap = 'Wedang Rempah Semarang',
  subtitle = '1 gelas, hangat',
  kategori = 'minuman',
  kategori_label = 'Minuman hangat',
  harga = 12000,
  stok = 25,
  berat_gram = 300,
  deskripsi = 'Seduhan rempah pilihan seperti jahe, kayu manis, cengkeh, dan pala, hangat dan menenangkan untuk menemani perjalanan.',
  gambar = 'assets/products/wedang_rempah.jpg',
  aktif = 1
WHERE id = 'p5';

-- Produk lama (Kopi Tubruk Robusta) dinonaktifkan, tidak dihapus.
UPDATE produk SET aktif = 0 WHERE id = 'p6';

-- Nama tampilan akun admin.
UPDATE user SET nama = 'Admin RasaLoka' WHERE username = 'admin';
