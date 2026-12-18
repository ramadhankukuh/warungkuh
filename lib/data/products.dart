import '../models/product.dart';

/// Daftar produk oleh-oleh khas Semarang (fallback offline).
final List<Product> kProducts = [
  Product(
    id: 'p1',
    name: 'Lumpia Semarang',
    fullName: 'Lumpia Semarang Isi 5',
    subtitle: 'Isi 5 rol, saus tauco',
    category: 'camilan',
    categoryLabel: 'Camilan khas',
    price: 25000,
    stock: 24,
    description:
        'Lumpia kulit renyah berisi rebung, ayam, dan telur, disajikan dengan saus tauco manis pedas khas Semarang.',
    imageUrl: 'assets/products/lumpia_semarang.jpg',
  ),
  Product(
    id: 'p2',
    name: 'Bandeng Presto',
    fullName: 'Bandeng Presto Khas Semarang',
    subtitle: '1 ekor, siap goreng',
    category: 'camilan',
    categoryLabel: 'Camilan khas',
    price: 45000,
    stock: 15,
    description:
        'Bandeng segar dimasak presto hingga durinya lunak, dibumbui rempah ketumbar dan bawang, siap digoreng atau dikukus.',
    imageUrl: 'assets/products/bandeng_presto.jpg',
  ),
  Product(
    id: 'p3',
    name: 'Wingko Babat',
    fullName: 'Wingko Babat Kelapa Muda',
    subtitle: 'Isi 10 potong',
    category: 'camilan',
    categoryLabel: 'Camilan khas',
    price: 20000,
    stock: 30,
    description:
        'Kue tradisional Semarang dari ketan, kelapa muda parut, dan gula pasir, dipanggang hingga harum dan legit.',
    imageUrl: 'assets/products/wingko_babat.jpg',
  ),
  Product(
    id: 'p4',
    name: 'Tahu Bakso',
    fullName: 'Tahu Bakso Sapi Semarang',
    subtitle: 'Isi 10 pcs',
    category: 'camilan',
    categoryLabel: 'Camilan khas',
    price: 18000,
    stock: 20,
    description:
        'Tahu kulit gurih berisi adonan bakso sapi dan ayam berbumbu, tinggal goreng sebentar untuk camilan hangat.',
    imageUrl: 'assets/products/tahu_bakso.jpg',
  ),
  Product(
    id: 'p5',
    name: 'Wedang Rempah',
    fullName: 'Wedang Rempah Semarang',
    subtitle: '1 gelas, hangat',
    category: 'minuman',
    categoryLabel: 'Minuman hangat',
    price: 12000,
    stock: 25,
    description:
        'Seduhan rempah pilihan seperti jahe, kayu manis, cengkeh, dan pala, hangat dan menenangkan untuk menemani perjalanan.',
    imageUrl: 'assets/products/wedang_rempah.jpg',
  ),
];
