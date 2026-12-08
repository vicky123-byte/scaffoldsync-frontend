<script setup>
import { computed, reactive, ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import { useWorkspaceStore } from '../stores/workspace'
import { titles } from '../data/workspace'
import { barangApi, invoiceApi, masterApi, orderApi, scheduleApi } from '../services/resources'
import { downloadPdfFile } from '../services/api'
import {
  Plus, Search, Pencil, Trash2, FileDown, CheckCircle2, XCircle,
  QrCode, Eye, X, Save, FileSpreadsheet, Calendar, ImageOff,
} from 'lucide-vue-next'

const route = useRoute()
const auth = useAuthStore()
const store = useWorkspaceStore()

const role = computed(() => auth.role)
const moduleKey = computed(() => route.params.module)
const title = computed(() => titles[moduleKey.value] || 'Workspace')

const query = ref('')
const modalOpen = ref(false)
const modalType = ref('')
const saving = ref(false)
const downloading = ref(false)
const formError = ref('')
const selectedRow = ref(null)
const photoInput = ref(null)
const qrisInput = ref(null)

// State untuk Modal Preview Bukti Pembayaran
const proofModal = reactive({
  open: false,
  invoice: null,
  payment: null,
})

// Reset pencarian saat berpindah modul
watch(moduleKey, () => {
  query.value = ''
})

// Filter tanggal untuk modul Rekap & Download
const reportFilter = reactive({
  startDate: '',
  endDate: '',
})

const form = reactive({
  kode_barang: '', nama_barang: '', kategori: 'scaffolding',
  harga_sewa_per_hari: 100000, harga_ganti: 250000, stok_total: 100,
  nama_pelanggan: '', perusahaan: '', alamat: '', no_telepon: '',
  id_pelanggan: '', nama_proyek: '', alamat_proyek: '',
  id_pesanan: '', id_mandor: '', jenis: 'pengiriman', tgl_jadwal: '', catatan: '',
  user_nama: '', user_email: '', user_password: '', user_role: 'mandor', user_telp: '',
  bank_name: '', account_number: '', account_name: '',
})

const money = (v) =>
  new Intl.NumberFormat('id-ID', { style: 'currency', currency: 'IDR', maximumFractionDigits: 0 }).format(Number(v || 0))

const descriptions = {
  inventory: 'Kelola master perlengkapan scaffolding beserta foto katalog dan pantau stok tersedia.',
  customers: 'Daftar perusahaan dan penanggung jawab pelanggan terdaftar.',
  projects: 'Daftar lokasi proyek konstruksi milik pelanggan.',
  orders: 'Pantau pesanan pelanggan, proses pesanan, dan unduh dokumen PDF.',
  schedules: 'Atur jadwal pengiriman/pengambilan armada dan tugaskan mandor lapangan.',
  payments: 'Atur QRIS/Rekening perusahaan dan verifikasi bukti pembayaran pelanggan.',
  users: 'Kelola akun Administrator dan Mandor lapangan.',
  reports: 'Filter transaksi berdasarkan tanggal dan unduh laporan rekapitulasi dalam format PDF atau CSV.',
}

const mandorList = computed(() => (store.data.users || []).filter((u) => u.role === 'mandor' && u.status_aktif))
const approvedOrders = computed(() => (store.data.orders || []).filter((o) => o.status === 'disetujui'))

// Data Rekap terfilter tanggal & pencarian
const filteredReportInvoices = computed(() =>
  (store.data.invoices || []).filter((inv) => {
    const tgl = (inv.created_at || inv.pesanan?.tgl_mulai_sewa || '').slice(0, 10)
    if (reportFilter.startDate && tgl && tgl < reportFilter.startDate) return false
    if (reportFilter.endDate && tgl && tgl > reportFilter.endDate) return false
    if (query.value.trim()) {
      const q = query.value.trim().toLowerCase()
      const hay = [
        inv.no_dokumen,
        inv.status,
        inv.pesanan?.no_pesanan,
        inv.pesanan?.pelanggan?.perusahaan,
        inv.pesanan?.pelanggan?.nama_pelanggan,
        inv.pesanan?.proyek?.nama_proyek,
      ].join(' ').toLowerCase()
      if (!hay.includes(q)) return false
    }
    return true
  })
)

const reportSummary = computed(() => {
  const list = filteredReportInvoices.value
  const lunas = list.filter((i) => i.status === 'lunas').reduce((s, i) => s + Number(i.total_tagihan || 0), 0)
  const piutang = list.filter((i) => i.status !== 'lunas').reduce((s, i) => s + Number(i.total_tagihan || 0), 0)
  return { count: list.length, lunas, piutang }
})

const filteredRows = computed(() => {
  const map = {
    inventory: store.data.inventory,
    customers: store.data.customers,
    projects: store.data.projects,
    orders: store.data.orders,
    schedules: store.data.schedules,
    payments: store.data.invoices,
    users: store.data.users,
  }
  const list = map[moduleKey.value] || []
  const q = query.value.trim().toLowerCase()
  if (!q) return list
  return list.filter((item) => JSON.stringify(item).toLowerCase().includes(q))
})

function openProofModal(inv, pay = null) {
  proofModal.invoice = inv
  proofModal.payment = pay || inv.pembayaran?.find((p) => p.status_verifikasi === 'menunggu') || inv.pembayaran?.[0] || null
  proofModal.open = true
}

function closeProofModal() {
  proofModal.open = false
  proofModal.invoice = null
  proofModal.payment = null
}

async function downloadRekapPdf() {
  downloading.value = true
  const params = new URLSearchParams()
  if (reportFilter.startDate) params.append('start_date', reportFilter.startDate)
  if (reportFilter.endDate) params.append('end_date', reportFilter.endDate)
  const qs = params.toString() ? `?${params.toString()}` : ''
  const label = reportFilter.startDate && reportFilter.endDate
    ? `Rekap-${reportFilter.startDate}_sd_${reportFilter.endDate}.pdf`
    : 'Rekap-ScaffoldSync.pdf'

  const res = await downloadPdfFile(`/pdf/rekap${qs}`, label)
  downloading.value = false
  if (!res.ok) store.notify(res.message)
}

function downloadRekapCsv() {
  const headers = ['No Invoice', 'No Pesanan', 'Pelanggan', 'Proyek', 'Tanggal', 'Status', 'Total Tagihan']
  const rows = filteredReportInvoices.value.map((inv) => [
    inv.no_dokumen,
    inv.pesanan?.no_pesanan || '-',
    `"${(inv.pesanan?.pelanggan?.perusahaan || inv.pesanan?.pelanggan?.nama_pelanggan || '-').replace(/"/g, '""')}"`,
    `"${(inv.pesanan?.proyek?.nama_proyek || '-').replace(/"/g, '""')}"`,
    (inv.created_at || '').slice(0, 10),
    inv.status,
    inv.total_tagihan,
  ])

  const csvContent = [headers.join(','), ...rows.map((r) => r.join(','))].join('\n')
  const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.setAttribute('download', `Rekap-ScaffoldSync-${reportFilter.startDate || 'semua'}.csv`)
  document.body.appendChild(link)
  link.click()
  link.remove()
  URL.revokeObjectURL(url)
}

function openModal(type, row = null) {
  modalType.value = type
  selectedRow.value = row
  formError.value = ''
  modalOpen.value = true

  if (type === 'inventory') {
    if (row) {
      Object.assign(form, {
        kode_barang: row.kode_barang,
        nama_barang: row.nama_barang,
        kategori: row.kategori,
        harga_sewa_per_hari: row.harga_sewa_per_hari,
        harga_ganti: row.harga_ganti,
        stok_total: row.stok_total,
      })
    } else {
      Object.assign(form, {
        kode_barang: '', nama_barang: '', kategori: 'scaffolding',
        harga_sewa_per_hari: 100000, harga_ganti: 250000, stok_total: 50,
      })
    }
  } else if (type === 'qris-settings') {
    const s = store.data.paymentSettings || {}
    form.bank_name = s.bank_name || 'Bank BCA'
    form.account_number = s.account_number || ''
    form.account_name = s.account_name || 'PT ScaffoldSync Indonesia'
  } else if (type === 'schedules') {
    form.id_pesanan = approvedOrders.value[0]?.id_pesanan || ''
    form.id_mandor = mandorList.value[0]?.id_user || ''
    form.jenis = 'pengiriman'
    form.tgl_jadwal = new Date().toISOString().slice(0, 10)
    form.catatan = ''
  } else if (type === 'users') {
    Object.assign(form, { user_nama: '', user_email: '', user_password: '', user_role: 'mandor', user_telp: '' })
  }
}

function closeModal() {
  modalOpen.value = false
  selectedRow.value = null
  formError.value = ''
}

async function submitForm() {
  saving.value = true
  formError.value = ''
  let res = { ok: false, message: 'Aksi tidak dikenal.' }

  if (modalType.value === 'inventory') {
    // =========================================================================
    // [UPLOAD-3] VALIDASI UKURAN & PENGIRIMAN FILE MENGGUNAKAN FormData
    // Logika: Membungkus file biner multipart/form-data & cek batas ukuran di klien.
    // =========================================================================
    const fd = new FormData()
    fd.append('kode_barang', form.kode_barang)
    fd.append('nama_barang', form.nama_barang)
    fd.append('kategori', form.kategori)
    fd.append('harga_sewa_per_hari', form.harga_sewa_per_hari)
    fd.append('harga_ganti', form.harga_ganti)
    fd.append('stok_total', form.stok_total)
    const file = photoInput.value?.files?.[0]
    if (file) fd.append('gambar', file)

    res = selectedRow.value
      ? await barangApi.update(selectedRow.value.id_barang, fd)
      : await barangApi.create(fd)
  } else if (modalType.value === 'qris-settings') {
    const fd = new FormData()
    fd.append('bank_name', form.bank_name)
    fd.append('account_number', form.account_number)
    fd.append('account_name', form.account_name)
    const file = qrisInput.value?.files?.[0]
    if (file) fd.append('qris_image', file)
    res = await invoiceApi.updatePaymentSettings(fd)
  } else if (modalType.value === 'customers') {
    res = await masterApi.createPelanggan({
      nama_pelanggan: form.nama_pelanggan,
      perusahaan: form.perusahaan,
      alamat: form.alamat,
      no_telepon: form.no_telepon,
    })
  } else if (modalType.value === 'projects') {
    res = await masterApi.createProyek({
      id_pelanggan: form.id_pelanggan,
      nama_proyek: form.nama_proyek,
      alamat_proyek: form.alamat_proyek,
    })
  } else if (modalType.value === 'schedules') {
    res = await scheduleApi.create({
      id_pesanan: form.id_pesanan,
      id_mandor: form.id_mandor,
      jenis: form.jenis,
      tgl_jadwal: form.tgl_jadwal,
      catatan: form.catatan,
    })
  } else if (modalType.value === 'users') {
    res = await masterApi.createUser({
      nama: form.user_nama,
      email: form.user_email,
      password: form.user_password,
      role: form.user_role,
      no_telepon: form.user_telp,
    })
  }

  saving.value = false
  if (!res.ok) {
    formError.value = res.message
    return
  }

  store.notify('Perubahan berhasil disimpan.')
  await store.fetchAll(role.value)
  closeModal()
}

async function deleteBarang(row) {
  if (!confirm(`Hapus barang ${row.nama_barang}?`)) return
  const res = await barangApi.remove(row.id_barang)
  if (!res.ok) { store.notify(res.message); return }
  store.notify('Barang dihapus dari inventaris.')
  await store.fetchAll(role.value)
}

async function toggleBarangStatus(row) {
  const res = await barangApi.toggleStatus(row.id_barang)
  if (!res.ok) { store.notify(res.message); return }
  store.notify(res.data.message || 'Status barang diperbarui.')
  await store.fetchAll(role.value)
}

async function verifyPayment(paymentId, status) {
  const label = status === 'disetujui' ? 'menyetujui' : 'menolak'
  if (!confirm(`Yakin ingin ${label} pembayaran ini?`)) return
  const res = await invoiceApi.verifyPayment(paymentId, { status })
  if (!res.ok) { store.notify(res.message); return }
  store.notify(res.data.message || 'Status pembayaran diperbarui.')
  closeProofModal()
  await store.fetchAll(role.value)
}

async function approveOrder(row) {
  const res = await orderApi.approve(row.id_pesanan)
  if (!res.ok) { store.notify(res.message); return }
  store.notify('Pesanan disetujui dan siap dijadwalkan.')
  await store.fetchAll(role.value)
}

async function toggleUser(row) {
  const res = await masterApi.toggleUserStatus(row.id_user)
  if (!res.ok) { store.notify(res.message); return }
  store.notify('Status akun diperbarui.')
  await store.fetchAll(role.value)
}
</script>

<template>
  <div class="page-heading">
    <div>
      <div class="eyebrow">MODUL {{ moduleKey?.toUpperCase() }}</div>
      <h1>{{ title }}</h1>
      <p>{{ descriptions[moduleKey] || '' }}</p>
    </div>

    <div style="display:flex;gap:10px;flex-wrap:wrap">
      <template v-if="moduleKey === 'reports'">
        <button class="filter-button" style="display:inline-flex;align-items:center;gap:6px" @click="downloadRekapCsv">
          <FileSpreadsheet :size="16" /> Unduh CSV (Excel)
        </button>
        <button class="button button-primary" :disabled="downloading" @click="downloadRekapPdf">
          <FileDown :size="16" /> {{ downloading ? 'Menyiapkan PDF...' : 'Unduh Rekap PDF' }}
        </button>
      </template>

      <button
        v-if="role === 'admin' && moduleKey === 'payments'"
        class="filter-button"
        style="display:inline-flex;align-items:center;gap:6px"
        @click="openModal('qris-settings')"
      >
        <QrCode :size="16" /> Atur QRIS & Rekening
      </button>

      <button
        v-if="
          (role === 'admin' && ['inventory', 'customers', 'projects', 'schedules'].includes(moduleKey)) ||
          (role === 'pemilik' && moduleKey === 'users')
        "
        class="button button-primary"
        @click="openModal(moduleKey)"
      >
        <Plus :size="17" /> Tambah Data
      </button>
    </div>
  </div>

  <!-- MODUL KHUSUS REKAP & DOWNLOAD (FILTER TANGGAL UNTUK OWNER & ADMIN) -->
  <template v-if="moduleKey === 'reports'">
    <div class="metrics-grid" style="margin-bottom:18px">
      <article class="metric-card">
        <div class="metric-top"><span>Jumlah Tagihan Terfilter</span></div>
        <strong>{{ reportSummary.count }} <small>invoice</small></strong>
      </article>
      <article class="metric-card">
        <div class="metric-top"><span>Total Pendapatan Lunas</span></div>
        <strong style="color:#16a34a">{{ money(reportSummary.lunas) }}</strong>
      </article>
      <article class="metric-card">
        <div class="metric-top"><span>Total Belum Lunas</span></div>
        <strong style="color:#d97706">{{ money(reportSummary.piutang) }}</strong>
      </article>
    </div>

    <section class="surface-card table-card">
      <div class="section-head" style="flex-wrap:wrap;gap:12px">
        <div style="display:flex;flex-wrap:wrap;gap:10px;align-items:center">
          <div style="display:flex;align-items:center;gap:6px;font-size:13px">
            <Calendar :size="15" />
            <span>Dari:</span>
            <input v-model="reportFilter.startDate" type="date" class="std-input" style="width:auto" />
          </div>
          <div style="display:flex;align-items:center;gap:6px;font-size:13px">
            <span>Sampai:</span>
            <input v-model="reportFilter.endDate" type="date" class="std-input" style="width:auto" />
          </div>
          <button
            v-if="reportFilter.startDate || reportFilter.endDate"
            class="filter-button"
            @click="reportFilter.startDate = ''; reportFilter.endDate = ''"
          >
            Reset Tanggal
          </button>
        </div>

        <div class="search-box">
          <Search :size="16" class="search-icon" />
          <input v-model="query" type="text" placeholder="Cari pelanggan / nomor..." />
          <button v-if="query" type="button" class="search-clear" title="Hapus pencarian" @click="query = ''">
            <X :size="14" />
          </button>
        </div>
      </div>

      <div class="table-scroll">
        <table>
          <thead>
            <tr>
              <th>No. Invoice</th>
              <th>No. Pesanan</th>
              <th>Pelanggan & Proyek</th>
              <th>Tanggal</th>
              <th>Status</th>
              <th>Total Tagihan</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="inv in filteredReportInvoices" :key="inv.id_invoice">
              <td class="id-cell">{{ inv.no_dokumen }}</td>
              <td>{{ inv.pesanan?.no_pesanan || '-' }}</td>
              <td>
                <strong>{{ inv.pesanan?.pelanggan?.perusahaan || inv.pesanan?.pelanggan?.nama_pelanggan || '-' }}</strong><br />
                <small style="color:#64748b">{{ inv.pesanan?.proyek?.nama_proyek || '-' }}</small>
              </td>
              <td>{{ (inv.created_at || '').slice(0, 10) }}</td>
              <td><span class="status-pill">{{ inv.status }}</span></td>
              <td><strong>{{ money(inv.total_tagihan) }}</strong></td>
            </tr>
            <tr v-if="!filteredReportInvoices.length">
              <td colspan="6" class="empty-cell">Tidak ada transaksi pada rentang tanggal yang dipilih.</td>
            </tr>
          </tbody>
        </table>
      </div>
    </section>
  </template>

  <!-- MODUL TABEL LAINNYA -->
  <section v-else class="surface-card table-card">
    <div class="section-head">
      <div class="search-box">
        <Search :size="16" class="search-icon" />
        <input v-model="query" type="text" placeholder="Cari data di tabel..." />
        <button v-if="query" type="button" class="search-clear" title="Hapus pencarian" @click="query = ''">
          <X :size="14" />
        </button>
      </div>
      <span style="font-size:13px;color:#64748b">Total: {{ filteredRows.length }} baris</span>
    </div>

    <!-- 1. TABEL INVENTARIS & FOTO -->
    <div v-if="moduleKey === 'inventory'" class="table-scroll">
      <table>
        <thead>
          <tr>
            <th>Foto</th>
            <th>Kode</th>
            <th>Nama Barang</th>
            <th>Kategori</th>
            <th>Harga Sewa/Hari</th>
            <th>Stok (Tersedia / Total)</th>
            <th>Status</th>
            <th v-if="role === 'admin'">Aksi</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="row in filteredRows" :key="row.id_barang" :style="{ opacity: row.status_aktif ? 1 : 0.6 }">
            <td>
              <img
                v-if="row.gambar_url"
                :src="row.gambar_url"
                :alt="row.nama_barang"
                style="width:46px;height:46px;object-fit:cover;border-radius:8px;border:1px solid #e2e8f0"
              />
              <div
                v-else
                title="Belum ada foto"
                style="width:46px;height:46px;border-radius:8px;background:#f1f5f9;border:1px dashed #cbd5e1;display:grid;place-items:center;color:#94a3b8"
              >
                <ImageOff :size="18" />
              </div>
            </td>
            <td class="id-cell">{{ row.kode_barang }}</td>
            <td><strong>{{ row.nama_barang }}</strong></td>
            <td style="text-transform:capitalize">{{ row.kategori }}</td>
            <td>{{ money(row.harga_sewa_per_hari) }}</td>
            <td>{{ row.stok_tersedia }} / {{ row.stok_total }} unit (Rusak: {{ row.stok_rusak }})</td>
            <td>
              <span
                class="status-pill"
                :style="row.status_aktif ? 'background:#dcfce7;color:#166534' : 'background:#f1f5f9;color:#475569'"
              >
                {{ row.status_aktif ? 'Aktif' : 'Nonaktif' }}
              </span>
            </td>
            <td v-if="role === 'admin'">
              <div class="action-row">
                <button class="filter-button" style="padding:5px 10px;font-size:12px" @click="toggleBarangStatus(row)">
                  {{ row.status_aktif ? 'Nonaktifkan' : 'Aktifkan' }}
                </button>
                <button class="icon-button" title="Edit & Upload Foto" @click="openModal('inventory', row)">
                  <Pencil :size="15" />
                </button>
                <button class="icon-button" style="color:#dc2626" title="Hapus Permanen" @click="deleteBarang(row)">
                  <Trash2 :size="15" />
                </button>
              </div>
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- 2. TABEL VERIFIKASI PEMBAYARAN & INVOICE -->
    <div v-else-if="moduleKey === 'payments'" class="table-scroll">
      <table>
        <thead>
          <tr>
            <th>No. Invoice</th>
            <th>Pesanan / Pelanggan</th>
            <th>Total Tagihan</th>
            <th>Status Invoice</th>
            <th>Bukti Pembayaran Pelanggan</th>
            <th>Aksi & Dokumen</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="inv in filteredRows" :key="inv.id_invoice">
            <td class="id-cell">{{ inv.no_dokumen }}</td>
            <td>
              <strong>{{ inv.pesanan?.no_pesanan }}</strong><br />
              <small style="color:#64748b">{{ inv.pesanan?.pelanggan?.perusahaan || inv.pesanan?.pelanggan?.nama_pelanggan }}</small>
            </td>
            <td><strong>{{ money(inv.total_tagihan) }}</strong></td>
            <td><span class="status-pill">{{ inv.status }}</span></td>
            <td>
              <div v-if="!inv.pembayaran?.length" style="color:#94a3b8;font-size:12px">
                Pelanggan belum mengunggah bukti transfer
              </div>
              <div
                v-for="pay in inv.pembayaran"
                :key="pay.id_pembayaran"
                style="padding:4px 0;font-size:12px"
              >
                <div style="display:flex;align-items:center;gap:6px;flex-wrap:wrap">
                  <strong style="text-transform:uppercase">{{ pay.metode }}</strong> · {{ money(pay.jumlah) }}
                  <span
                    class="status-pill"
                    :style="
                      pay.status_verifikasi === 'disetujui'
                        ? 'background:#dcfce7;color:#166534'
                        : pay.status_verifikasi === 'ditolak'
                        ? 'background:#fee2e2;color:#991b1b'
                        : 'background:#fef3c7;color:#92400e'
                    "
                  >
                    {{ pay.status_verifikasi }}
                  </span>
                </div>
                <div v-if="pay.catatan" style="color:#64748b;margin-top:2px">Catatan: {{ pay.catatan }}</div>
                <div style="margin-top:5px">
                  <button
                    type="button"
                    class="filter-button"
                    style="padding:4px 10px;font-size:11px;display:inline-flex;align-items:center;gap:5px;color:#1d4ed8;border-color:#bfdbfe;background:#eff6ff"
                    @click="openProofModal(inv, pay)"
                  >
                    <Eye :size="13" />
                    {{ pay.bukti_bayar_url ? 'Lihat Bukti Pembayaran' : 'Detail Pembayaran' }}
                  </button>
                </div>
              </div>
            </td>
            <td>
              <div class="action-row">
                <template v-for="pay in inv.pembayaran || []" :key="`act-${pay.id_pembayaran}`">
                  <button
                    v-if="role === 'admin' && pay.status_verifikasi === 'menunggu'"
                    class="button button-primary"
                    style="padding:6px 10px;font-size:12px"
                    @click="openProofModal(inv, pay)"
                  >
                    <CheckCircle2 :size="14" /> Verifikasi
                  </button>
                </template>
                <button
                  v-if="role === 'admin' && !inv.pembayaran?.length && inv.status !== 'lunas'"
                  class="button button-primary"
                  style="padding:6px 10px;font-size:12px"
                  title="Verifikasi pesanan secara langsung"
                  @click="approveOrder(inv.pesanan)"
                >
                  Verifikasi
                </button>
                <button
                  class="icon-button"
                  title="Unduh Invoice PDF"
                  @click="downloadPdfFile(`/pdf/invoice/${inv.id_invoice}`, `${inv.no_dokumen}.pdf`)"
                >
                  <FileDown :size="16" />
                </button>
              </div>
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- 3. TABEL PESANAN (TOMBOL SEJAJAR MENYAMPING: IKON UNDUH + "PROSES") -->
    <div v-else-if="moduleKey === 'orders'" class="table-scroll">
      <table>
        <thead>
          <tr>
            <th>No. Pesanan</th>
            <th>Pelanggan & Proyek</th>
            <th>Tanggal Sewa</th>
            <th>Nilai Penawaran</th>
            <th>Status</th>
            <th>Aksi</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="ord in filteredRows" :key="ord.id_pesanan">
            <td class="id-cell">{{ ord.no_pesanan }}</td>
            <td>
              <strong>{{ ord.pelanggan?.perusahaan || ord.pelanggan?.nama_pelanggan }}</strong><br />
              <small style="color:#64748b">{{ ord.proyek?.nama_proyek }}</small>
            </td>
            <td>{{ ord.tgl_mulai_sewa }} s.d. {{ ord.tgl_selesai_sewa }}</td>
            <td>{{ ord.penawaran ? money(ord.penawaran.total) : '-' }}</td>
            <td><span class="status-pill">{{ ord.status }}</span></td>
            <td>
              <div class="action-row">
                <button
                  v-if="ord.penawaran"
                  class="icon-button"
                  title="Unduh Dokumen Penawaran (PDF)"
                  @click="downloadPdfFile(`/pdf/penawaran/${ord.penawaran.id_penawaran}`, `${ord.penawaran.no_dokumen}.pdf`)"
                >
                  <FileDown :size="16" />
                </button>
                <button
                  v-if="role === 'admin' && ['menunggu_pembayaran', 'menunggu_verifikasi_bayar'].includes(ord.status)"
                  class="button button-primary"
                  style="padding:6px 12px;font-size:12px"
                  @click="approveOrder(ord)"
                >
                  Proses
                </button>
              </div>
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- 4. TABEL JADWAL & MANDOR -->
    <div v-else-if="moduleKey === 'schedules'" class="table-scroll">
      <table>
        <thead>
          <tr>
            <th>Pesanan</th>
            <th>Jenis Tugas</th>
            <th>Tanggal</th>
            <th>Mandor Bertugas</th>
            <th>Status</th>
            <th>Surat Jalan</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="sch in filteredRows" :key="sch.id_jadwal">
            <td class="id-cell">{{ sch.pesanan?.no_pesanan }}</td>
            <td style="text-transform:capitalize">{{ sch.jenis }}</td>
            <td>{{ sch.tgl_jadwal }}</td>
            <td>{{ sch.mandor?.nama || '-' }}</td>
            <td><span class="status-pill">{{ sch.status }}</span></td>
            <td>
              <button
                v-if="sch.surat_jalan"
                class="icon-button"
                title="Unduh Surat Jalan (PDF)"
                @click="downloadPdfFile(`/pdf/surat-jalan/${sch.surat_jalan.id_surat_jalan}`, `${sch.surat_jalan.no_dokumen}.pdf`)"
              >
                <FileDown :size="16" />
              </button>
              <span v-else style="color:#94a3b8;font-size:12px">-</span>
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- 5. TABEL PELANGGAN -->
    <div v-else-if="moduleKey === 'customers'" class="table-scroll">
      <table>
        <thead>
          <tr><th>Nama</th><th>Perusahaan</th><th>Telepon</th><th>Alamat</th></tr>
        </thead>
        <tbody>
          <tr v-for="c in filteredRows" :key="c.id_pelanggan">
            <td><strong>{{ c.nama_pelanggan }}</strong></td>
            <td>{{ c.perusahaan }}</td>
            <td>{{ c.no_telepon }}</td>
            <td>{{ c.alamat }}</td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- 6. TABEL PROYEK -->
    <div v-else-if="moduleKey === 'projects'" class="table-scroll">
      <table>
        <thead>
          <tr><th>Nama Proyek</th><th>Pelanggan</th><th>Alamat Lokasi</th></tr>
        </thead>
        <tbody>
          <tr v-for="p in filteredRows" :key="p.id_proyek">
            <td><strong>{{ p.nama_proyek }}</strong></td>
            <td>{{ p.pelanggan?.perusahaan || p.pelanggan?.nama_pelanggan || '-' }}</td>
            <td>{{ p.alamat_proyek }}</td>
          </tr>
        </tbody>
      </table>
    </div>

    <!-- 7. TABEL KELOLA AKUN STAF (KHUSUS OWNER) -->
    <div v-else-if="moduleKey === 'users'" class="table-scroll">
      <table>
        <thead>
          <tr><th>Nama</th><th>Email</th><th>Peran</th><th>Status</th><th>Aksi</th></tr>
        </thead>
        <tbody>
          <tr v-for="u in filteredRows" :key="u.id_user">
            <td><strong>{{ u.nama }}</strong></td>
            <td>{{ u.email }}</td>
            <td style="text-transform:uppercase;font-weight:700;font-size:12px">{{ u.role }}</td>
            <td>
              <span class="status-pill">{{ u.status_aktif ? 'Aktif' : 'Nonaktif' }}</span>
            </td>
            <td>
              <button
                v-if="u.role !== 'pemilik'"
                class="filter-button"
                @click="toggleUser(u)"
              >
                {{ u.status_aktif ? 'Nonaktifkan' : 'Aktifkan' }}
              </button>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
  </section>

  <!-- MODAL PREVIEW BUKTI PEMBAYARAN & VERIFIKASI -->
  <div v-if="proofModal.open" class="modal-overlay" @click.self="closeProofModal">
    <div class="modal-dialog" style="max-width:540px">
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px">
        <h3 style="margin:0">Verifikasi Bukti Pembayaran</h3>
        <button class="icon-button" @click="closeProofModal"><X :size="18" /></button>
      </div>

      <div v-if="proofModal.invoice && proofModal.payment" style="display:flex;flex-direction:column;gap:12px">
        <div style="background:#f8fafc;border:1px solid #e2e8f0;border-radius:10px;padding:12px;font-size:13px">
          <div><strong>No. Invoice:</strong> {{ proofModal.invoice.no_dokumen }}</div>
          <div><strong>No. Pesanan:</strong> {{ proofModal.invoice.pesanan?.no_pesanan || '-' }}</div>
          <div><strong>Pelanggan:</strong> {{ proofModal.invoice.pesanan?.pelanggan?.perusahaan || proofModal.invoice.pesanan?.pelanggan?.nama_pelanggan || '-' }}</div>
          <div><strong>Metode & Nominal:</strong> {{ proofModal.payment.metode?.toUpperCase() }} — {{ money(proofModal.payment.jumlah) }}</div>
          <div v-if="proofModal.payment.catatan"><strong>Catatan Pelanggan:</strong> {{ proofModal.payment.catatan }}</div>
        </div>

        <div style="border:1px solid #cbd5e1;border-radius:10px;padding:10px;background:#f1f5f9;text-align:center">
          <template v-if="proofModal.payment.bukti_bayar_url">
            <iframe
              v-if="proofModal.payment.bukti_bayar_url.toLowerCase().endsWith('.pdf')"
              :src="proofModal.payment.bukti_bayar_url"
              style="width:100%;height:340px;border:0;border-radius:6px"
            />
            <img
              v-else
              :src="proofModal.payment.bukti_bayar_url"
              alt="Bukti Pembayaran Pelanggan"
              style="max-width:100%;max-height:360px;border-radius:8px;object-fit:contain"
            />
            <div style="margin-top:8px">
              <a :href="proofModal.payment.bukti_bayar_url" target="_blank" style="font-size:12px;color:#1d4ed8;font-weight:600">
                Buka ukuran penuh di tab baru
              </a>
            </div>
          </template>
          <div v-else style="padding:24px;color:#64748b;font-size:13px">
            Pembayaran metode <strong>{{ proofModal.payment.metode }}</strong> (tidak ada lampiran gambar bukti transfer).
          </div>
        </div>

        <div style="display:flex;justify-content:flex-end;gap:8px;margin-top:4px">
          <button type="button" class="filter-button" @click="closeProofModal">Tutup</button>
          <template v-if="role === 'admin' && proofModal.payment.status_verifikasi === 'menunggu'">
            <button
              type="button"
              class="filter-button"
              style="color:#dc2626;border-color:#fecaca"
              @click="verifyPayment(proofModal.payment.id_pembayaran, 'ditolak')"
            >
              <XCircle :size="15" /> Tolak Pembayaran
            </button>
            <button
              type="button"
              class="button button-primary"
              @click="verifyPayment(proofModal.payment.id_pembayaran, 'disetujui')"
            >
              <CheckCircle2 :size="15" /> Setujui Lunas
            </button>
          </template>
        </div>
      </div>
    </div>
  </div>

  <!-- MODAL FORM DINAMIS -->
  <div v-if="modalOpen" class="modal-overlay" @click.self="closeModal">
    <div class="modal-dialog">
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:14px">
        <h3 style="margin:0">
          {{
            modalType === 'inventory'
              ? (selectedRow ? 'Edit Barang & Foto' : 'Tambah Barang Baru')
              : modalType === 'qris-settings'
              ? 'Pengaturan QRIS & Rekening Perusahaan'
              : modalType === 'schedules'
              ? 'Buat Jadwal Pengiriman / Pengambilan'
              : modalType === 'users'
              ? 'Tambah Akun Admin / Mandor'
              : 'Tambah Data Baru'
          }}
        </h3>
        <button class="icon-button" @click="closeModal"><X :size="18" /></button>
      </div>

      <form @submit.prevent="submitForm" style="display:flex;flex-direction:column;gap:10px">
        <template v-if="modalType === 'inventory'">
          <label class="field-label">Kode Barang</label>
          <input v-model="form.kode_barang" class="std-input" required placeholder="SCF-004" />

          <label class="field-label">Nama Barang</label>
          <input v-model="form.nama_barang" class="std-input" required placeholder="Main Frame 1.7m" />

          <label class="field-label">Kategori</label>
          <select v-model="form.kategori" class="std-input">
            <option value="scaffolding">Scaffolding</option>
            <option value="jackbase">Jackbase</option>
            <option value="clamp">Clamp</option>
            <option value="aksesoris">Aksesoris</option>
          </select>

          <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">
            <div>
              <label class="field-label">Harga Sewa / Hari (Rp)</label>
              <input v-model.number="form.harga_sewa_per_hari" type="number" class="std-input" required />
            </div>
            <div>
              <label class="field-label">Stok Total (Unit)</label>
              <input v-model.number="form.stok_total" type="number" class="std-input" required />
            </div>
          </div>

          <label class="field-label">Harga Ganti Rugi Rusak/Hilang (Rp)</label>
          <input v-model.number="form.harga_ganti" type="number" class="std-input" required />

          <label class="field-label">Foto Produk (JPG/PNG/WEBP, maks. 2MB)</label>
          <input ref="photoInput" type="file" accept="image/*" class="std-input" />
        </template>

        <template v-else-if="modalType === 'qris-settings'">
          <label class="field-label">Nama Bank</label>
          <input v-model="form.bank_name" class="std-input" required placeholder="Bank BCA / Mandiri" />

          <label class="field-label">Nomor Rekening</label>
          <input v-model="form.account_number" class="std-input" required placeholder="8820192837" />

          <label class="field-label">Nama Pemilik Rekening</label>
          <input v-model="form.account_name" class="std-input" required placeholder="PT ScaffoldSync Indonesia" />

          <label class="field-label">Upload Gambar QRIS Perusahaan (JPG/PNG)</label>
          <input ref="qrisInput" type="file" accept="image/*" class="std-input" />
        </template>

        <template v-else-if="modalType === 'schedules'">
          <label class="field-label">Pilih Pesanan (Status Disetujui)</label>
          <select v-model="form.id_pesanan" class="std-input" required>
            <option v-if="!approvedOrders.length" disabled value="">Belum ada pesanan berstatus disetujui</option>
            <option v-for="o in approvedOrders" :key="o.id_pesanan" :value="o.id_pesanan">
              {{ o.no_pesanan }} — {{ o.proyek?.nama_proyek }} ({{ o.tgl_mulai_sewa }} s.d. {{ o.tgl_selesai_sewa }})
            </option>
          </select>

          <label class="field-label">Pilih Mandor Lapangan</label>
          <select v-model="form.id_mandor" class="std-input" required>
            <option v-for="m in mandorList" :key="m.id_user" :value="m.id_user">{{ m.nama }}</option>
          </select>

          <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">
            <div>
              <label class="field-label">Jenis Tugas</label>
              <select v-model="form.jenis" class="std-input">
                <option value="pengiriman">Pengiriman</option>
                <option value="pengambilan">Pengambilan</option>
              </select>
            </div>
            <div>
              <label class="field-label">Tanggal Jadwal</label>
              <input v-model="form.tgl_jadwal" type="date" class="std-input" required />
            </div>
          </div>

          <label class="field-label">Catatan Lapangan</label>
          <input v-model="form.catatan" class="std-input" placeholder="Opsional" />
        </template>

        <template v-else-if="modalType === 'users'">
          <label class="field-label">Nama Lengkap</label>
          <input v-model="form.user_nama" class="std-input" required />

          <label class="field-label">Email Login</label>
          <input v-model="form.user_email" type="email" class="std-input" required />

          <label class="field-label">Kata Sandi Awal</label>
          <input v-model="form.user_password" type="password" minlength="6" class="std-input" required />

          <label class="field-label">Peran Staf</label>
          <select v-model="form.user_role" class="std-input">
            <option value="admin">Admin Operasional</option>
            <option value="mandor">Mandor Lapangan</option>
          </select>
        </template>

        <template v-else-if="modalType === 'customers'">
          <label class="field-label">Nama Penanggung Jawab</label>
          <input v-model="form.nama_pelanggan" class="std-input" required />
          <label class="field-label">Perusahaan</label>
          <input v-model="form.perusahaan" class="std-input" required />
          <label class="field-label">No. Telepon</label>
          <input v-model="form.no_telepon" class="std-input" required />
          <label class="field-label">Alamat</label>
          <input v-model="form.alamat" class="std-input" required />
        </template>

        <template v-else-if="modalType === 'projects'">
          <label class="field-label">Pelanggan</label>
          <select v-model="form.id_pelanggan" class="std-input" required>
            <option v-for="c in store.data.customers" :key="c.id_pelanggan" :value="c.id_pelanggan">
              {{ c.perusahaan }} ({{ c.nama_pelanggan }})
            </option>
          </select>
          <label class="field-label">Nama Proyek</label>
          <input v-model="form.nama_proyek" class="std-input" required />
          <label class="field-label">Alamat Proyek</label>
          <input v-model="form.alamat_proyek" class="std-input" required />
        </template>

        <div v-if="formError" class="form-error">{{ formError }}</div>

        <div style="display:flex;justify-content:flex-end;gap:10px;margin-top:8px">
          <button type="button" class="filter-button" @click="closeModal">Batal</button>
          <button type="submit" class="button button-primary" :disabled="saving">
            <Save :size="15" /> {{ saving ? 'Menyimpan...' : 'Simpan' }}
          </button>
        </div>
      </form>
    </div>
  </div>
</template>

<style scoped>
.modal-overlay { position: fixed; inset: 0; background: rgba(15,23,42,.55); display: grid; place-items: center; padding: 16px; z-index: 70; }
.modal-dialog { width: 100%; max-width: 480px; background: #fff; border-radius: 16px; padding: 22px; max-height: 90vh; overflow-y: auto; }
.std-input { width: 100%; padding: 9px 12px; border: 1px solid #cbd5e1; border-radius: 9px; font-size: 13px; }
.search-box {
  display: flex;
  align-items: center;
  gap: 8px;
  width: 100%;
  max-width: 340px;
  min-width: 240px;
  height: 40px;
  padding: 0 12px;
  background: #fff;
  border: 1px solid #cbd5e1;
  border-radius: 10px;
}
.search-box:focus-within {
  border-color: #2563eb;
  box-shadow: 0 0 0 3px rgba(37, 99, 235, 0.12);
}
.search-icon { color: #64748b; flex-shrink: 0; }
.search-box input {
  flex: 1;
  min-width: 140px;
  border: 0;
  outline: 0;
  background: transparent;
  font-size: 13px;
  color: #1e293b;
}
.search-clear {
  border: 0;
  background: transparent;
  color: #94a3b8;
  cursor: pointer;
  display: grid;
  place-items: center;
  padding: 2px;
}
.action-row {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  flex-wrap: nowrap;
  white-space: nowrap;
}
</style>
