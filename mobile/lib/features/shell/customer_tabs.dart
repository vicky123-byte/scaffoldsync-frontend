import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import 'shell_widgets.dart';

class CustomerCatalogTab extends StatefulWidget {
  const CustomerCatalogTab({
    super.key,
    required this.barang,
    required this.onAddToCart,
    required this.onRefresh,
  });

  final List barang;
  final ValueChanged onAddToCart;
  final Future<void> Function() onRefresh;

  @override
  State<CustomerCatalogTab> createState() => _CustomerCatalogTabState();
}

class _CustomerCatalogTabState extends State<CustomerCatalogTab> {
  String _category = 'Semua';
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.barang
        .where((p) =>
            (_category == 'Semua' ||
                p['kategori'].toString().toLowerCase() ==
                    _category.toLowerCase()) &&
            ('${p['nama_barang']} ${p['kode_barang']}'
                .toLowerCase()
                .contains(_search.toLowerCase())))
        .toList();

    return ShellPage(
      title: 'Katalog Barang',
      subtitle: 'Pilih perlengkapan scaffolding untuk proyek Anda.',
      onRefresh: widget.onRefresh,
      children: [
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Cari barang atau kode...',
          ),
          onChanged: (value) => setState(() => _search = value),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final cat in ['Semua', 'Scaffolding', 'Jackbase', 'Clamp'])
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: _category == cat,
                    onSelected: (_) => setState(() => _category = cat),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: .72,
          children: [for (final item in filtered) _productCard(item)],
        ),
      ],
    );
  }

  Widget _productCard(Map item) {
    final price =
        double.tryParse(item['harga_sewa_per_hari']?.toString() ?? '0')
                ?.toInt() ??
            0;
    final stock = int.tryParse(item['stok_tersedia']?.toString() ?? '0') ?? 0;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              color: const Color(0xFFF3F6F9),
              padding: const EdgeInsets.all(10),
              child: Builder(builder: (_) {
                  var imgUrl = item['gambar_url']?.toString() ?? '';
                  if (imgUrl.isNotEmpty) {
                    final baseUri = Uri.parse(ApiClient.baseUrl);
                    final parsed = Uri.tryParse(imgUrl);
                    if (parsed != null) {
                      final newPath = parsed.path.startsWith('/storage/')
                          ? parsed.path.replaceFirst('/storage/', '/api/media/')
                          : parsed.path;
                      imgUrl = parsed
                          .replace(
                              scheme: baseUri.scheme,
                              host: baseUri.host,
                              port: baseUri.port,
                              path: newPath)
                          .toString();
                    }
                    return Image.network(
                      imgUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Image.asset(
                        imageForCategory(item['kategori']),
                        fit: BoxFit.contain,
                      ),
                    );
                  }
                  return Image.asset(
                    imageForCategory(item['kategori']),
                    fit: BoxFit.contain,
                  );
                }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['kategori'].toString().toUpperCase(),
                  style: const TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  item['nama_barang']?.toString() ?? '-',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  '${formatRupiah(price)}/hari',
                  style: const TextStyle(
                      fontSize: 10,
                      color: AppTheme.blue,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text('Stok tersedia: $stock',
                    style:
                        const TextStyle(fontSize: 9, color: AppTheme.muted)),
                const SizedBox(height: 7),
                SizedBox(
                  width: double.infinity,
                  height: 34,
                  child: ElevatedButton(
                    onPressed: stock > 0 ? () => widget.onAddToCart(item) : null,
                    child:
                        const Text('+ Tambah', style: TextStyle(fontSize: 10)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CustomerCartTab extends StatelessWidget {
  const CustomerCartTab({
    super.key,
    required this.barang,
    required this.cart,
    required this.onUpdateQty,
    required this.onRemove,
    required this.onOrderSuccess,
    required this.onNotify,
    required this.onRefresh,
  });

  final List barang;
  final Map<int, int> cart;
  final void Function(int id, int qty) onUpdateQty;
  final void Function(int id) onRemove;
  final Future<void> Function() onOrderSuccess;
  final ValueChanged<String> onNotify;
  final Future<void> Function() onRefresh;

  int get _subtotal => cart.entries.fold(0, (sum, entry) {
        final item = barang.firstWhere(
          (b) => b['id_barang'] == entry.key,
          orElse: () => {'harga_sewa_per_hari': 0},
        );
        final price =
            double.tryParse(item['harga_sewa_per_hari'].toString())?.toInt() ??
                0;
        return sum + (price * entry.value);
      });

  String _dateLabel(DateTime v) =>
      '${v.year.toString().padLeft(4, '0')}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}';

  void _openRentalForm(BuildContext context) {
    final project = TextEditingController();
    final address = TextEditingController();
    DateTime? startDate;
    DateTime? endDate;
    final today = DateTime.now();
    bool submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
              18, 8, 18, MediaQuery.of(sheetContext).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Ajukan Sewa',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                TextField(
                    controller: project,
                    decoration:
                        const InputDecoration(labelText: 'Nama proyek')),
                const SizedBox(height: 10),
                TextField(
                    controller: address,
                    decoration: const InputDecoration(
                        labelText: 'Alamat pengiriman proyek')),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: sheetContext,
                      initialDate: startDate ?? today,
                      firstDate: today,
                      lastDate: DateTime(today.year + 3),
                    );
                    if (picked != null) {
                      setSheetState(() {
                        startDate = picked;
                        if (endDate != null && endDate!.isBefore(picked)) {
                          endDate = null;
                        }
                      });
                    }
                  },
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(startDate == null
                      ? 'Pilih tanggal mulai'
                      : 'Mulai: ${_dateLabel(startDate!)}'),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: sheetContext,
                      initialDate: endDate ?? startDate ?? today,
                      firstDate: startDate ?? today,
                      lastDate: DateTime(today.year + 3),
                    );
                    if (picked != null) setSheetState(() => endDate = picked);
                  },
                  icon: const Icon(Icons.event_available_outlined),
                  label: Text(endDate == null
                      ? 'Pilih tanggal selesai'
                      : 'Selesai: ${_dateLabel(endDate!)}'),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          if (project.text.trim().isEmpty ||
                              address.text.trim().isEmpty ||
                              startDate == null ||
                              endDate == null) {
                            onNotify(
                                'Lengkapi proyek, alamat, dan rentang tanggal.');
                            return;
                          }
                          setSheetState(() => submitting = true);

                          final pRes = await ApiClient.instance.post('/proyek', {
                            'nama_proyek': project.text.trim(),
                            'alamat_proyek': address.text.trim(),
                          });

                          if (!pRes.ok) {
                            setSheetState(() => submitting = false);
                            onNotify(pRes.message);
                            return;
                          }

                          final proyekData = pRes.data['data'];
                          final orderRes =
                              await ApiClient.instance.post('/orders', {
                            'id_pelanggan': proyekData['id_pelanggan'],
                            'id_proyek': proyekData['id_proyek'],
                            'tgl_mulai_sewa': _dateLabel(startDate!),
                            'tgl_selesai_sewa': _dateLabel(endDate!),
                            'items': cart.entries
                                .map((e) =>
                                    {'id_barang': e.key, 'jumlah': e.value})
                                .toList(),
                          });

                          setSheetState(() => submitting = false);
                          if (!orderRes.ok) {
                            onNotify(orderRes.message);
                            return;
                          }

                          if (sheetContext.mounted) Navigator.pop(sheetContext);
                          onNotify(orderRes.message);
                          await onOrderSuccess();
                        },
                  child: Text(
                      submitting ? 'Mengirim...' : 'Kirim Pengajuan Sewa'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShellPage(
      title: 'Keranjang Sewa',
      subtitle: 'Periksa barang sebelum mengajukan permintaan sewa.',
      onRefresh: onRefresh,
      children: [
        if (cart.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Column(
                children: [
                  Icon(Icons.shopping_cart_outlined,
                      size: 38, color: AppTheme.muted),
                  SizedBox(height: 10),
                  Text('Keranjang masih kosong',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  SizedBox(height: 5),
                  Text('Tambahkan barang dari katalog terlebih dahulu.',
                      style: TextStyle(color: AppTheme.muted, fontSize: 11)),
                ],
              ),
            ),
          )
        else ...[
          for (final entry in cart.entries)
            _cartRow(
              barang.firstWhere((b) => b['id_barang'] == entry.key),
              entry.value,
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Ringkasan sewa',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  SummaryLine('Jumlah jenis barang', '${cart.length} jenis'),
                  SummaryLine('Subtotal per hari', formatRupiah(_subtotal)),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _openRentalForm(context),
                      child: const Text('Ajukan permintaan sewa'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _cartRow(Map item, int qty) {
    final id = item['id_barang'] as int;
    final price =
        double.tryParse(item['harga_sewa_per_hari']?.toString() ?? '0')
                ?.toInt() ??
            0;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Image.asset(imageForCategory(item['kategori']),
                width: 54, height: 54),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item['nama_barang']?.toString() ?? '-',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w800)),
                  Text('${formatRupiah(price)}/hari',
                      style:
                          const TextStyle(fontSize: 10, color: AppTheme.muted)),
                  Row(
                    children: [
                      IconButton(
                        onPressed: () =>
                            qty <= 1 ? onRemove(id) : onUpdateQty(id, qty - 1),
                        icon: const Icon(Icons.remove_circle_outline, size: 19),
                      ),
                      Text('$qty',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      IconButton(
                        onPressed: () => onUpdateQty(id, qty + 1),
                        icon: const Icon(Icons.add_circle_outline, size: 19),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => onRemove(id),
              icon: const Icon(Icons.delete_outline,
                  color: Colors.redAccent, size: 19),
            ),
          ],
        ),
      ),
    );
  }
}

class CustomerOrdersTab extends StatelessWidget {
  const CustomerOrdersTab({
    super.key,
    required this.orders,
    required this.invoices,
    required this.onNotify,
    required this.onRefresh,
  });

  final List orders;
  final List invoices;
  final ValueChanged<String> onNotify;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return ShellPage(
      title: 'Pesanan & Tagihan',
      subtitle: 'Setujui penawaran dan kelola pembayaran invoice Anda.',
      onRefresh: onRefresh,
      children: [
        for (final order in orders)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(order['no_pesanan']?.toString() ?? '-',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 12)),
                      ),
                      StatusBadge(order['status']?.toString() ?? '-'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(order['proyek']?['nama_proyek']?.toString() ?? '-',
                      style: const TextStyle(fontSize: 11)),
                  const SizedBox(height: 4),
                  Text(
                      'Periode: ${order['tgl_mulai_sewa']} s.d. ${order['tgl_selesai_sewa']}',
                      style:
                          const TextStyle(fontSize: 10, color: AppTheme.muted)),
                  if (order['status'] == 'menunggu_persetujuan') ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final res = await ApiClient.instance
                              .put('/orders/${order['id_pesanan']}/approve');
                          onNotify(res.message);
                          if (res.ok) await onRefresh();
                        },
                        icon: const Icon(Icons.check_circle_outline, size: 17),
                        label: const Text('Setujui Penawaran'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SectionTitle('Tagihan & Pembayaran'),
        if (invoices.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Belum ada tagihan invoice.',
                  textAlign: TextAlign.center),
            ),
          ),
        for (final inv in invoices)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(inv['no_dokumen']?.toString() ?? '-',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 13)),
                            if (inv['pesanan'] != null)
                              Text(
                                'Pesanan: ${inv['pesanan']?['no_pesanan'] ?? '-'}',
                                style: const TextStyle(
                                    fontSize: 10, color: AppTheme.muted),
                              ),
                          ],
                        ),
                      ),
                      StatusBadge(inv['status']?.toString() ?? '-'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        SummaryLine(
                          'Biaya Sewa',
                          formatRupiah(double.tryParse(
                                      inv['total_sewa']?.toString() ?? '0')
                                  ?.toInt() ??
                              0),
                        ),
                        SummaryLine(
                          'Klaim Kerusakan',
                          formatRupiah(double.tryParse(
                                      inv['total_klaim']?.toString() ?? '0')
                                  ?.toInt() ??
                              0),
                        ),
                        const Divider(height: 12),
                        SummaryLine(
                          'Total Tagihan',
                          formatRupiah(double.tryParse(
                                      inv['total_tagihan']?.toString() ?? '0')
                                  ?.toInt() ??
                              0),
                        ),
                      ],
                    ),
                  ),
                  if (inv['status'] == 'belum_lunas') ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => _openPaymentSheet(context, inv),
                        child: const Text('Bayar Sekarang',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _openPaymentSheet(BuildContext context, Map inv) async {
    String metode = 'qris';
    final noteCtrl = TextEditingController();
    Uint8List? proofBytes;
    String? proofName;
    String? errorMsg;
    bool busy = false;
    Map<String, dynamic>? settings;
    bool loadedSettings = false;

    final totalTagihan =
        double.tryParse(inv['total_tagihan']?.toString() ?? '0')?.toInt() ?? 0;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!loadedSettings) {
            loadedSettings = true;
            ApiClient.instance.get('/payment-settings').then((res) {
              if (res.ok && res.data is Map && res.data['data'] is Map) {
                if (ctx.mounted) {
                  setSheetState(() {
                    settings = Map<String, dynamic>.from(res.data['data']);
                  });
                }
              }
            });
          }

          String qrisUrl = settings?['qris_image_url']?.toString() ?? '';
          if (qrisUrl.isNotEmpty) {
            final baseUri = Uri.parse(ApiClient.baseUrl);
            final parsed = Uri.tryParse(qrisUrl);
            if (parsed != null) {
              final newPath = parsed.path.startsWith('/storage/')
                  ? parsed.path.replaceFirst('/storage/', '/api/media/')
                  : parsed.path;
              qrisUrl = parsed
                  .replace(
                      scheme: baseUri.scheme,
                      host: baseUri.host,
                      port: baseUri.port,
                      path: newPath)
                  .toString();
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pembayaran ${inv['no_dokumen'] ?? ''}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 4),
                  Text('Total Tagihan: ${formatRupiah(totalTagihan)}',
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.blue,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final opt in [
                        ('qris', 'QRIS', Icons.qr_code_2),
                        ('transfer', 'Transfer', Icons.account_balance),
                        ('cash', 'Cash', Icons.payments_outlined),
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                backgroundColor: metode == opt.$1
                                    ? const Color(0xFFEFF6FF)
                                    : Colors.white,
                                side: BorderSide(
                                  color: metode == opt.$1
                                      ? AppTheme.blue
                                      : const Color(0xFFCBD5E1),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: () => setSheetState(() {
                                metode = opt.$1;
                                errorMsg = null;
                              }),
                              icon: Icon(opt.$3, size: 15),
                              label: Text(opt.$2,
                                  style: const TextStyle(fontSize: 11)),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: metode == 'qris'
                        ? Column(
                            children: [
                              const Text(
                                'Scan kode QRIS resmi perusahaan di bawah ini lalu unggah bukti transaksi:',
                                style: TextStyle(fontSize: 11),
                              ),
                              const SizedBox(height: 10),
                              if (qrisUrl.isNotEmpty)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    qrisUrl,
                                    height: 170,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Text(
                                        'Gagal memuat gambar QRIS',
                                        style: TextStyle(fontSize: 11)),
                                  ),
                                )
                              else
                                Text(
                                  'QRIS (${settings?['account_name'] ?? 'PT ScaffoldSync Indonesia'})',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12),
                                ),
                            ],
                          )
                        : metode == 'transfer'
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Transfer sesuai nominal tagihan ke rekening resmi berikut:',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    settings?['bank_name']?.toString() ??
                                        'Bank BCA',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12),
                                  ),
                                  Text(
                                    settings?['account_number']?.toString() ??
                                        '8820192837',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16),
                                  ),
                                  Text(
                                    'a.n. ${settings?['account_name'] ?? 'PT ScaffoldSync Indonesia'}',
                                    style: const TextStyle(
                                        fontSize: 11, color: AppTheme.muted),
                                  ),
                                ],
                              )
                            : const Text(
                                'Pembayaran tunai (Cash) dilakukan langsung di kantor/gudang atau saat serah terima dengan petugas resmi. Tidak perlu unggah bukti transfer.',
                                style: TextStyle(fontSize: 11),
                              ),
                  ),
                  if (metode == 'qris' || metode == 'transfer') ...[
                    const SizedBox(height: 12),
                    const Text('Unggah Bukti Pembayaran (JPG/PNG)',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 11)),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await ImagePicker().pickImage(
                          source: ImageSource.gallery,
                          imageQuality: 85,
                        );
                        if (picked != null) {
                          final bytes = await picked.readAsBytes();
                          setSheetState(() {
                            proofBytes = bytes;
                            proofName = picked.name;
                            errorMsg = null;
                          });
                        }
                      },
                      icon: const Icon(Icons.upload_file, size: 16),
                      label: Text(
                        proofName ?? 'Pilih Foto Bukti Bayar',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    if (proofBytes != null) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          proofBytes!,
                          height: 120,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (Opsional)',
                      hintText: 'Contoh: Transfer a.n. Budi',
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 8),
                    Text(errorMsg!,
                        style: const TextStyle(
                            color: Colors.redAccent, fontSize: 11)),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: busy
                          ? null
                          : () async {
                              if ((metode == 'qris' || metode == 'transfer') &&
                                  proofBytes == null) {
                                setSheetState(() {
                                  errorMsg =
                                      'Silakan unggah foto bukti pembayaran terlebih dahulu.';
                                });
                                return;
                              }
                              setSheetState(() => busy = true);
                              final res =
                                  await ApiClient.instance.postMultipart(
                                '/invoices/${inv['id_invoice']}/pay',
                                fields: {
                                  'jumlah':
                                      inv['total_tagihan']?.toString() ?? '0',
                                  'metode': metode,
                                  if (noteCtrl.text.trim().isNotEmpty)
                                    'catatan': noteCtrl.text.trim(),
                                },
                                fileField:
                                    proofBytes != null ? 'bukti_bayar' : null,
                                fileBytes: proofBytes,
                                fileName: proofName,
                              );
                              setSheetState(() => busy = false);
                              if (!res.ok) {
                                setSheetState(() => errorMsg = res.message);
                                return;
                              }
                              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                              onNotify(res.message);
                              await onRefresh();
                            },
                      child: Text(busy
                          ? 'Mengirim...'
                          : 'Konfirmasi Pembayaran'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class CustomerScheduleTab extends StatelessWidget {
  const CustomerScheduleTab({
    super.key,
    required this.schedules,
    required this.onRefresh,
  });

  final List schedules;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return ShellPage(
      title: 'Jadwal Pengiriman/Ambil',
      subtitle: 'Jadwal logistik yang telah dijadwalkan Admin.',
      onRefresh: onRefresh,
      children: [
        if (schedules.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Belum ada jadwal pengiriman atau pengambilan.',
                  textAlign: TextAlign.center),
            ),
          ),
        for (final s in schedules)
          Card(
            margin: const EdgeInsets.only(bottom: 9),
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFEAF2FA),
                child:
                    Icon(Icons.local_shipping_outlined, color: AppTheme.blue),
              ),
              title: Text(
                '${s['jenis'].toString().toUpperCase()} · ${s['pesanan']?['no_pesanan'] ?? ''}',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                'Tanggal: ${s['tgl_jadwal']} · Mandor: ${s['mandor']?['nama'] ?? '-'}',
                style: const TextStyle(fontSize: 10),
              ),
              trailing: StatusBadge(s['status']?.toString() ?? '-'),
            ),
          ),
      ],
    );
  }
}