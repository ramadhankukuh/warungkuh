-- Seed 6 produk dari lib/data/products.dart + berat_gram perkiraan.

INSERT INTO produk (id, nama, nama_lengkap, subtitle, kategori, kategori_label, harga, stok, berat_gram, deskripsi, gambar) VALUES
('p1', 'Es Teh Jumbo', 'Es Teh Jumbo', 'Cup 22oz, dingin', 'minuman', 'Minuman segar', 3500, 25, 400,
 'Es teh melati jumbo dengan takaran gula pasir murni khas racikan WarungKuh, disajikan dingin dalam cup 22oz.',
 'assets/products/es_teh_jumbo.jpg'),
('p2', 'Lumpia Goreng', 'Lumpia Goreng Spesial', 'Rebung & ayam', 'camilan', 'Jajanan & gorengan', 5000, 18, 300,
 'Lumpia rebung & ayam khas WarungKuh, renyah gurih dengan cocolan saus tauco manis pedas dan lokio segar.',
 'assets/products/lumpia_goreng.jpg'),
('p3', 'Es Teh Kampul Jeruk', 'Es Teh Kampul Jeruk Peras', 'Jeruk peras segar', 'minuman', 'Minuman segar', 5000, 30, 400,
 'Kombinasi teh wangi melati tubruk dan irisan jeruk peras lokal segar terapung, asam manis segar mantap.',
 'assets/products/es_teh_kampul_jeruk.jpg'),
('p4', 'Tahu Bakso', 'Tahu Bakso Asli', 'Isi daging sapi', 'camilan', 'Jajanan & gorengan', 4000, 22, 500,
 'Tahu kulit cokelat padat dengan isian olahan daging sapi khas Semarang, digoreng dadakan saat pesanan tiba.',
 'assets/products/tahu_bakso.jpg'),
('p5', 'Mendoan Sambal Kecap', 'Mendoan Hangat Sambal Kecap', '3 lembar + sambal', 'camilan', 'Jajanan & gorengan', 8000, 15, 350,
 'Tempe kedelai berbalut tepung daun bawang wangi digoreng setengah matang, disajikan isi 3 lembar plus sambal kecap cabe rawit.',
 'assets/products/mendoan_sambal_kecap.jpg'),
('p6', 'Kopi Tubruk Robusta', 'Kopi Tubruk Robusta Senja', 'Seduhan panas', 'minuman', 'Minuman segar', 6000, 40, 250,
 'Biji kopi robusta Jawa Tengah giling segar diseduh air panas murni, tebal berkarakter cokelat karamel.',
 'assets/products/kopi_tubruk_robusta.jpg');

-- Akun admin dibuat terpisah lewat: npm run seed:admin (password di-hash, tidak plaintext).
