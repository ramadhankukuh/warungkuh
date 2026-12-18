import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api/api_client.dart';
import '../data/products.dart';
import '../models/product.dart';
import '../theme/theme.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

/// 12. Kelola produk: cari, tambah, ubah, hapus produk lokal.
class AdminProductsPage extends StatefulWidget {
  const AdminProductsPage({super.key});

  @override
  State<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends State<AdminProductsPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Product> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return kProducts;
    return kProducts
        .where((p) =>
            p.name.toLowerCase().contains(q) ||
            p.categoryLabel.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _openForm([Product? existing]) async {
    final input = await showModalBottomSheet<_ProductInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      barrierColor: AppColors.scrim,
      sheetAnimationStyle: kSheetAnimationStyle,
      constraints: const BoxConstraints(maxWidth: 448),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (ctx) {
        final maxH = MediaQuery.of(ctx).size.height * 0.88;
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxH),
              child: _ProductFormSheet(existing: existing),
            ),
          ),
        );
      },
    );
    if (input == null || !mounted) return;

    final catalog = AdminCatalog.instance;
    try {
      if (existing == null) {
        final imageUrl = input.category == 'minuman'
            ? 'assets/products/wedang_rempah.jpg'
            : 'assets/products/lumpia_semarang.jpg';
        await catalog.add(
          input.toProduct(id: catalog.nextId(), imageUrl: imageUrl),
          gambarBytes: input.gambarBytes,
          gambarNama: input.gambarNama,
        );
        if (!mounted) return;
        showPillToast(context, 'Produk ditambahkan.');
      } else {
        await catalog.update(
          existing.id,
          input.toProduct(id: existing.id, imageUrl: existing.imageUrl),
          gambarBytes: input.gambarBytes,
          gambarNama: input.gambarNama,
        );
        if (!mounted) return;
        showPillToast(context, 'Produk diperbarui.');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      showPillToast(context, e.message);
    }
  }

  Future<void> _confirmDelete(Product product) async {
    final yes = await showDialog<bool>(
      context: context,
      animationStyle: kDialogAnimationStyle,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus produk?'),
        content: Text('${product.name} akan dihapus dari daftar menu.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: AppText.bodyStrong.copyWith(color: AppColors.mute),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Hapus',
              style: AppText.bodyStrong.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await AdminCatalog.instance.remove(product.id);
      if (!mounted) return;
      showPillToast(context, 'Produk dihapus.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showPillToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListenableBuilder(
            listenable: AdminCatalog.instance,
            builder: (context, _) {
              final items = _filtered;
              return ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  AdminHeader(
                    title: 'Kelola produk',
                    trailing: AppButton(
                      label: 'Tambah',
                      icon: Icons.add,
                      height: 44,
                      fontSize: 14,
                      iconSpacing: 6,
                      expand: false,
                      onPressed: () => _openForm(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: AdminSearchField(
                      controller: _search,
                      hint: 'Cari nama produk',
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: items.isEmpty
                        ? const AppCard(
                            padding: EdgeInsets.zero,
                            child: AdminEmptyState(
                              icon: Icons.inventory_2_outlined,
                              message: 'Produk tidak ditemukan.',
                            ),
                          )
                        : AppCard(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                for (var i = 0; i < items.length; i++)
                                  _ProductRow(
                                    product: items[i],
                                    showDivider: i != items.length - 1,
                                    onEdit: () => _openForm(items[i]),
                                    onDelete: () => _confirmDelete(items[i]),
                                  ),
                              ],
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    required this.product,
    required this.showDivider,
    required this.onEdit,
    required this.onDelete,
  });

  final Product product;
  final bool showDivider;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final kategori =
        product.category == 'minuman' ? 'Minuman' : 'Camilan';
    return Container(
      constraints: const BoxConstraints(minHeight: 76),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            )
          : null,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 52,
              height: 52,
              child: ProductImage(url: product.imageUrl, cacheWidth: 160),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title,
                ),
                Text(
                  '$kategori · stok ${product.stock}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption,
                ),
                const SizedBox(height: 2),
                PriceText(product.price, style: AppText.price.copyWith(fontSize: 13)),
              ],
            ),
          ),
          AppIconButton(
            icon: Icons.edit_outlined,
            semanticLabel: 'Ubah ${product.name}',
            onPressed: onEdit,
            bordered: false,
            background: Colors.transparent,
          ),
          AppIconButton(
            icon: Icons.delete_outline,
            semanticLabel: 'Hapus ${product.name}',
            color: AppColors.danger,
            onPressed: onDelete,
            bordered: false,
            background: Colors.transparent,
          ),
        ],
      ),
    );
  }
}

class _ProductInput {
  const _ProductInput({
    required this.name,
    required this.subtitle,
    required this.category,
    required this.price,
    required this.stock,
    required this.description,
    this.gambarBytes,
    this.gambarNama,
  });

  final String name;
  final String subtitle;
  final String category;
  final int price;
  final int stock;
  final String description;
  final Uint8List? gambarBytes;
  final String? gambarNama;

  Product toProduct({required String id, required String imageUrl}) {
    final isMinuman = category == 'minuman';
    return Product(
      id: id,
      name: name,
      fullName: name,
      subtitle: subtitle.isEmpty ? 'Oleh-oleh khas Semarang' : subtitle,
      category: category,
      categoryLabel: isMinuman ? 'Minuman hangat' : 'Camilan khas',
      price: price,
      stock: stock,
      description: description.isEmpty
          ? 'Produk baru dari RasaLoka.'
          : description,
      imageUrl: imageUrl,
    );
  }
}

class _ProductFormSheet extends StatefulWidget {
  const _ProductFormSheet({this.existing});

  final Product? existing;

  @override
  State<_ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends State<_ProductFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _subtitle;
  late final TextEditingController _price;
  late final TextEditingController _stock;
  late final TextEditingController _description;
  late String _category;
  Uint8List? _gambarBytes;
  String? _gambarNama;

  bool get _isEdit => widget.existing != null;

  String get _previewUrl {
    final existing = widget.existing;
    if (existing != null) return existing.imageUrl;
    return _category == 'minuman'
        ? 'assets/products/wedang_rempah.jpg'
        : 'assets/products/lumpia_semarang.jpg';
  }

  Future<void> _pickGambar(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 82,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 2 * 1024 * 1024) {
        showPillToast(context, 'Ukuran foto melebihi 2 MB.');
        return;
      }
      setState(() {
        _gambarBytes = bytes;
        _gambarNama = file.name;
      });
    } catch (_) {
      if (!mounted) return;
      showPillToast(
        context,
        source == ImageSource.camera
            ? 'Kamera tidak tersedia di perangkat ini.'
            : 'Tidak dapat membuka galeri.',
      );
    }
  }

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _name = TextEditingController(text: p?.name ?? '');
    _subtitle = TextEditingController(text: p?.subtitle ?? '');
    _price = TextEditingController(text: p == null ? '' : '${p.price}');
    _stock = TextEditingController(text: p == null ? '' : '${p.stock}');
    _description = TextEditingController(text: p?.description ?? '');
    _category = p?.category ?? 'camilan';
  }

  @override
  void dispose() {
    _name.dispose();
    _subtitle.dispose();
    _price.dispose();
    _stock.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _ProductInput(
        name: _name.text.trim(),
        subtitle: _subtitle.text.trim(),
        category: _category,
        price: int.parse(_price.text.trim()),
        stock: int.parse(_stock.text.trim()),
        description: _description.text.trim(),
        gambarBytes: _gambarBytes,
        gambarNama: _gambarNama,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.inputBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _isEdit ? 'Ubah produk' : 'Tambah produk',
                  style: AppText.h3,
                ),
              ),
              AppIconButton(
                icon: Icons.close,
                semanticLabel: 'Tutup',
                onPressed: () => Navigator.of(context).pop(),
                bordered: false,
                background: Colors.transparent,
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppField(
                    label: 'Nama produk',
                    hint: 'Contoh: Lumpia Semarang',
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: (v) {
                      final t = v?.trim() ?? '';
                      return t.length < 2
                          ? 'Nama produk minimal 2 karakter'
                          : null;
                    },
                  ),
                  const SizedBox(height: 14),
                  AppField(
                    label: 'Subjudul',
                    hint: 'Contoh: Isi 5 rol',
                    controller: _subtitle,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  const Text('Kategori', style: AppText.label),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      AppChip(
                        label: 'Camilan',
                        selected: _category == 'camilan',
                        onTap: () => setState(() => _category = 'camilan'),
                      ),
                      const SizedBox(width: 8),
                      AppChip(
                        label: 'Minuman',
                        selected: _category == 'minuman',
                        onTap: () => setState(() => _category = 'minuman'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('Foto produk', style: AppText.label),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        child: SizedBox(
                          width: 84,
                          height: 84,
                          child: _gambarBytes != null
                              ? Image.memory(
                                  _gambarBytes!,
                                  fit: BoxFit.cover,
                                  cacheWidth: 200,
                                  errorBuilder: (context, error, stack) =>
                                      Container(
                                    color: AppColors.photoBg,
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.fastfood_outlined,
                                      size: 32,
                                      color: AppColors.mute,
                                    ),
                                  ),
                                )
                              : ProductImage(
                                  url: _previewUrl,
                                  cacheWidth: 200,
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _gambarBytes == null
                                  ? 'Pakai foto bawaan atau unggah foto baru.'
                                  : 'Foto baru siap disimpan.',
                              style: AppText.caption,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                AppButton(
                                  label: 'Galeri',
                                  icon: Icons.photo_library_outlined,
                                  variant: AppButtonVariant.outline,
                                  height: 40,
                                  fontSize: 13,
                                  iconSpacing: 6,
                                  expand: false,
                                  onPressed: () =>
                                      _pickGambar(ImageSource.gallery),
                                ),
                                AppButton(
                                  label: 'Kamera',
                                  icon: Icons.photo_camera_outlined,
                                  variant: AppButtonVariant.outline,
                                  height: 40,
                                  fontSize: 13,
                                  iconSpacing: 6,
                                  expand: false,
                                  onPressed: () =>
                                      _pickGambar(ImageSource.camera),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'JPG, PNG, atau WEBP · maks 2 MB',
                              style: AppText.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppField(
                          label: 'Harga (Rp)',
                          hint: '5000',
                          controller: _price,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          validator: (v) {
                            final n = int.tryParse(v?.trim() ?? '');
                            if (n == null || n <= 0) {
                              return 'Isi harga lebih dari 0';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppField(
                          label: 'Stok',
                          hint: '10',
                          controller: _stock,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          validator: (v) {
                            final n = int.tryParse(v?.trim() ?? '');
                            if (n == null || n < 0) {
                              return 'Stok tidak valid';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AppField(
                    label: 'Deskripsi',
                    hint: 'Ceritakan menu ini singkat saja',
                    controller: _description,
                    maxLines: 3,
                  ),
                ],
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Batal',
                      variant: AppButtonVariant.outline,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(label: 'Simpan', onPressed: _save),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
