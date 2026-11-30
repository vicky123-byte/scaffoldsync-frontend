import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import 'shell_widgets.dart';

class OwnerOverviewTab extends StatelessWidget {
  const OwnerOverviewTab({
    super.key,
    required this.dashboard,
    required this.onRefresh,
  });

  final Map dashboard;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final keuangan = dashboard['keuangan'] ?? {};
    final pesanan = dashboard['pesanan'] ?? {};
    final stok = dashboard['stok_inventaris'] ?? {};
    final total = int.tryParse(stok['total']?.toString() ?? '0') ?? 0;
    final tersedia = int.tryParse(stok['tersedia']?.toString() ?? '0') ?? 0;
    final disewa = int.tryParse(stok['disewa']?.toString() ?? '0') ?? 0;
    final rusak = int.tryParse(stok['rusak']?.toString() ?? '0') ?? 0;

    return ShellPage(
      title: 'Dashboard Pemilik',
      subtitle: 'Ringkasan usaha real-time dari server ScaffoldSync.',
      onRefresh: onRefresh,
      children: [
        StatGrid([
          StatData(
            'Total pendapatan',
            formatRupiah(double.tryParse(
                        keuangan['total_pendapatan']?.toString() ?? '0')
                    ?.toInt() ??
                0),
            Icons.trending_up,
            const Color(0xFF23855E),
          ),
          StatData(
            'Pesanan aktif',
            '${pesanan['aktif'] ?? 0} proyek',
            Icons.apartment,
            AppTheme.blue,
          ),
          StatData(
            'Piutang tertunda',
            formatRupiah(double.tryParse(
                        keuangan['total_piutang_menunggak']?.toString() ?? '0')
                    ?.toInt() ??
                0),
            Icons.payments_outlined,
            AppTheme.orange,
          ),
          StatData(
            'Barang rusak',
            '$rusak unit',
            Icons.warning_amber_rounded,
            const Color(0xFFCB5555),
          ),
        ]),
        SectionTitle('Ringkasan stok', trailing: '$total unit'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              children: [
                _progressRow(
                    'Tersedia', tersedia, total, const Color(0xFF287DB7)),
                const SizedBox(height: 13),
                _progressRow('Disewa', disewa, total, AppTheme.orange),
                const SizedBox(height: 13),
                _progressRow('Rusak', rusak, total, const Color(0xFFCA5555)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _progressRow(String label, int value, int total, Color color) => Row(
        children: [
          SizedBox(
            width: 76,
            child: Text(label,
                style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: total > 0 ? value / total : 0,
                minHeight: 8,
                backgroundColor: const Color(0xFFF0F3F7),
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 35,
            child: Text(
              '$value',
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
}

class OwnerStockTab extends StatelessWidget {
  const OwnerStockTab({
    super.key,
    required this.barang,
    required this.onRefresh,
  });

  final List barang;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return ShellPage(
      title: 'Pantau Inventaris',
      subtitle: 'Jumlah stok barang menurut status terkini.',
      onRefresh: onRefresh,
      children: [
        for (final item in barang)
          Card(
            margin: const EdgeInsets.only(bottom: 9),
            child: ListTile(
              leading: Image.asset(imageForCategory(item['kategori']),
                  width: 46, height: 46),
              title: Text(
                item['nama_barang']?.toString() ?? '-',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${item['kode_barang']} · Disewa: ${item['stok_disewa']} · Rusak: ${item['stok_rusak']}',
                style: const TextStyle(fontSize: 10),
              ),
              trailing: Text(
                'Tersedia ${item['stok_tersedia']}',
                style: const TextStyle(
                  color: AppTheme.blue,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class OwnerPaymentsTab extends StatelessWidget {
  const OwnerPaymentsTab({
    super.key,
    required this.invoices,
    required this.onRefresh,
  });

  final List invoices;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return ShellPage(
      title: 'Pembayaran & Invoice',
      subtitle: 'Daftar tagihan dan status pelunasan pelanggan.',
      onRefresh: onRefresh,
      children: [
        if (invoices.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Belum ada invoice diterbitkan.',
                  textAlign: TextAlign.center),
            ),
          ),
        for (final inv in invoices)
          Card(
            margin: const EdgeInsets.only(bottom: 9),
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFEAF2FA),
                child: Icon(Icons.receipt_long, color: AppTheme.blue),
              ),
              title: Text(
                inv['no_dokumen']?.toString() ?? '-',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${inv['pesanan']?['pelanggan']?['perusahaan'] ?? '-'} · ${inv['status']}',
                style: const TextStyle(fontSize: 10),
              ),
              trailing: Text(
                formatRupiah(
                    double.tryParse(inv['total_tagihan']?.toString() ?? '0')
                            ?.toInt() ??
                        0),
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
          ),
      ],
    );
  }
}