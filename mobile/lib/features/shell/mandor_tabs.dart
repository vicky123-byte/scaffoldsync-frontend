import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import 'shell_widgets.dart';

class MandorTasksTab extends StatelessWidget {
  const MandorTasksTab({
    super.key,
    required this.schedules,
    required this.onRefresh,
  });

  final List schedules;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final activeTasks =
        schedules.where((s) => !['selesai', 'terkirim', 'diambil'].contains(s['status']?.toString())).toList();

    return ShellPage(
      title: 'Tugas Lapangan',
      subtitle: 'Jadwal pengiriman & pengambilan yang ditugaskan kepada Anda.',
      onRefresh: onRefresh,
      children: [
        SectionTitle('Daftar Tugas Aktif',
            trailing: '${activeTasks.length} tugas'),
        if (activeTasks.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Tidak ada jadwal tugas aktif saat ini.',
                  textAlign: TextAlign.center),
            ),
          ),
        for (final task in activeTasks)
          _TaskCard(task: task, onRefresh: onRefresh),
      ],
    );
  }
}

class MandorHistoryTab extends StatelessWidget {
  const MandorHistoryTab({
    super.key,
    required this.schedules,
    required this.onRefresh,
  });

  final List schedules;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final doneTasks =
        schedules.where((s) => ['selesai', 'terkirim', 'diambil'].contains(s['status']?.toString())).toList();

    return ShellPage(
      title: 'Riwayat Tugas',
      subtitle: 'Pekerjaan lapangan yang telah selesai.',
      onRefresh: onRefresh,
      children: [
        if (doneTasks.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Belum ada riwayat tugas selesai.',
                  textAlign: TextAlign.center),
            ),
          ),
        for (final task in doneTasks)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE8F6EF),
                child: Icon(Icons.check_circle, color: Color(0xFF21845D)),
              ),
              title: Text(
                '${task['jenis'].toString().toUpperCase()} · ${task['pesanan']?['no_pesanan'] ?? ''}',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${task['pesanan']?['proyek']?['nama_proyek'] ?? '-'} · ${task['tgl_jadwal']}',
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, required this.onRefresh});
  final Map task;
  final Future<void> Function() onRefresh;

  Future<void> _openDetail(BuildContext context) async {
    final orderId = task['id_pesanan'];
    final detailRes = await ApiClient.instance.get('/orders/$orderId');
    List orderItems = [];
    if (detailRes.ok && detailRes.data['data']?['detail_pesanan'] is List) {
      orderItems = List.from(detailRes.data['data']['detail_pesanan']);
    }

    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(
          task: task,
          orderItems: orderItems,
          onSaved: onRefresh,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pesanan = task['pesanan'] ?? {};
    final proyek = pesanan['proyek'] ?? {};
    final pelanggan = pesanan['pelanggan'] ?? {};
    final jenis = task['jenis']?.toString() ?? 'pengiriman';

    return Card(
      margin: const EdgeInsets.only(bottom: 11),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${jenis.toUpperCase()} — ${pesanan['no_pesanan'] ?? ''}',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ),
                StatusBadge(task['status']?.toString() ?? 'terjadwal'),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${pelanggan['perusahaan'] ?? pelanggan['nama_pelanggan'] ?? '-'} · ${proyek['nama_proyek'] ?? '-'}',
              style: const TextStyle(fontSize: 11, color: AppTheme.muted),
            ),
            const SizedBox(height: 8),
            IconTextRow(Icons.location_on_outlined,
                proyek['alamat_proyek']?.toString() ?? '-'),
            const SizedBox(height: 4),
            IconTextRow(
                Icons.calendar_today_outlined, 'Jadwal: ${task['tgl_jadwal']}'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _openDetail(context),
                icon: const Icon(Icons.fact_check_outlined, size: 17),
                label: Text(
                  jenis == 'pengambilan'
                      ? 'Input Inspeksi & Foto Bukti'
                      : 'Konfirmasi Serah Terima',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({
    super.key,
    required this.task,
    required this.orderItems,
    required this.onSaved,
  });

  final Map task;
  final List orderItems;
  final Future<void> Function() onSaved;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _recipient = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  late List<int> _baik;
  late List<int> _rusak;
  late List<int> _hilang;
  Uint8List? _photoBytes;
  String? _photoName;
  bool _submitting = false;

  @override
  void dispose() {
    _notes.dispose();
    _recipient.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _baik = widget.orderItems
        .map((e) => int.tryParse(e['jumlah'].toString()) ?? 0)
        .toList();
    _rusak = List<int>.filled(widget.orderItems.length, 0);
    _hilang = List<int>.filled(widget.orderItems.length, 0);
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 75,
      maxWidth: 1280,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _photoBytes = bytes;
      _photoName = picked.name;
    });
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    final jenis = widget.task['jenis']?.toString() ?? 'pengiriman';

    ApiResponse res;
    if (jenis == 'pengambilan' && widget.orderItems.isNotEmpty) {
      final itemsPayload = [];
      for (var i = 0; i < widget.orderItems.length; i++) {
        itemsPayload.add({
          'id_barang': widget.orderItems[i]['id_barang'],
          'jumlah_baik': _baik[i],
          'jumlah_rusak': _rusak[i],
          'jumlah_hilang': _hilang[i],
        });
      }

      res = await ApiClient.instance.postMultipart(
        '/inspections',
        fields: {
          'id_jadwal': widget.task['id_jadwal'].toString(),
          'catatan': _notes.text.trim(),
          'items': jsonEncode(itemsPayload),
        },
        fileField: 'foto_bukti',
        fileBytes: _photoBytes,
        fileName: _photoName ?? 'inspeksi.jpg',
      );
    } else {
      final fields = <String, String>{
        '_method': 'PUT',
        'status': jenis == 'pengiriman' ? 'terkirim' : 'diambil',
        'catatan': _notes.text.trim(),
        if (_recipient.text.trim().isNotEmpty)
          'penerima_lapangan': _recipient.text.trim(),
      };
      if (_photoBytes != null) {
        res = await ApiClient.instance.postMultipart(
          '/schedules/${widget.task['id_jadwal']}/status',
          fields: fields,
          fileField: 'foto_bukti',
          fileBytes: _photoBytes,
          fileName: _photoName ?? 'serah_terima.jpg',
        );
      } else {
        res = await ApiClient.instance
            .put('/schedules/${widget.task['id_jadwal']}/status', {
          'status': jenis == 'pengiriman' ? 'terkirim' : 'diambil',
          'catatan': _notes.text.trim(),
          if (_recipient.text.trim().isNotEmpty)
            'penerima_lapangan': _recipient.text.trim(),
        });
      }
    }

    if (!mounted) return;
    setState(() => _submitting = false);

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(res.message)));
    if (res.ok) {
      await widget.onSaved();
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pesanan = widget.task['pesanan'] ?? {};
    final proyek = pesanan['proyek'] ?? {};
    final jenis = widget.task['jenis']?.toString() ?? 'pengiriman';

    return Scaffold(
      appBar: AppBar(title: const Text('Eksekusi Tugas Lapangan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${jenis.toUpperCase()} — ${pesanan['no_pesanan'] ?? ''}',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            '${proyek['nama_proyek'] ?? '-'} · ${proyek['alamat_proyek'] ?? '-'}',
            style: const TextStyle(fontSize: 12, color: AppTheme.muted),
          ),
          const SizedBox(height: 16),
          const Text(
            'Daftar Barang Pesanan',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < widget.orderItems.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.orderItems[i]['barang']?['nama_barang'] ?? 'Barang'} (${widget.orderItems[i]['jumlah']} unit)',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                    if (jenis == 'pengambilan') ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              initialValue: '${_baik[i]}',
                              keyboardType: TextInputType.number,
                              decoration:
                                  const InputDecoration(labelText: 'Baik'),
                              onChanged: (v) => _baik[i] = int.tryParse(v) ?? 0,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              initialValue: '0',
                              keyboardType: TextInputType.number,
                              decoration:
                                  const InputDecoration(labelText: 'Rusak'),
                              onChanged: (v) =>
                                  _rusak[i] = int.tryParse(v) ?? 0,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              initialValue: '0',
                              keyboardType: TextInputType.number,
                              decoration:
                                  const InputDecoration(labelText: 'Hilang'),
                              onChanged: (v) =>
                                  _hilang[i] = int.tryParse(v) ?? 0,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (jenis == 'pengiriman') ...[
            const SizedBox(height: 8),
            TextFormField(
              controller: _recipient,
              decoration: const InputDecoration(
                labelText: 'Nama Penerima Lapangan',
                hintText: 'Contoh: Pak Joko (Site Manager)',
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Foto Bukti Serah Terima',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: const Text('Kamera'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Galeri'),
                  ),
                ),
              ],
            ),
            if (_photoBytes != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  _photoBytes!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ],
            const SizedBox(height: 12),
          ],
          if (jenis == 'pengambilan') ...[
            const SizedBox(height: 8),
            const Text(
              'Foto Bukti Kondisi Barang',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: const Text('Ambil Foto'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Pilih Galeri'),
                  ),
                ),
              ],
            ),
            if (_photoBytes != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  _photoBytes!,
                  height: 170,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ],
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Catatan Lapangan / BAST',
              hintText:
                  'Contoh: Diterima oleh pengawas proyek dalam kondisi lengkap.',
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: _submitting ? null : _submit,
            child: Text(
              _submitting
                  ? 'Menyimpan...'
                  : (jenis == 'pengambilan'
                      ? 'Simpan Inspeksi & Selesaikan'
                      : 'Konfirmasi Pengiriman Selesai'),
            ),
          ),
        ],
      ),
    );
  }
}
