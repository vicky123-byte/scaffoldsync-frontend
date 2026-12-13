<script setup>
import { computed, reactive, ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import { useWorkspaceStore } from '../stores/workspace'
import { titles } from '../data/workspace'
import { barangApi, inspectionApi, invoiceApi, masterApi, orderApi, scheduleApi } from '../services/resources'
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
const selectedProjectFilter = ref('')
const detailOrderModal = ref(null)
const refundModal = ref(null)
const refundNote = ref('')
const refundBusy = ref(false)
const cancelScheduleModal = ref(null)
const cancelScheduleNote = ref('')
const cancelScheduleBusy = ref(false)

function openRefundModal(ord) {
  detailOrderModal.value = null
  refundModal.value = ord
  refundNote.value = ''
}

async function submitRefund() {
  if (!refundNote.value.trim()) {
    store.notify('Mohon isi catatan / nomor referensi transfer pengembalian dana.')
    return
  }
  refundBusy.value = true
  const res = await orderApi.refund(refundModal.value.id_pesanan, {
    catatan_refund: refundNote.value.trim(),
  })
  refundBusy.value = false
  if (!res.ok) {
    store.notify(res.message || 'Gagal menyelesaikan pengembalian dana.')
    return
  }
  refundModal.value = null
  detailOrderModal.value = null
  await store.fetchAll(role.value)
}


const rescheduleModal = ref(null)
const rescheduleDate = ref('')
const rescheduleMandorId = ref('')
const rescheduleNote = ref('')
const rescheduleBusy = ref(false)


function openRescheduleModal(sch) {
  rescheduleModal.value = sch
  rescheduleDate.value = sch.tgl_jadwal || ''
  rescheduleMandorId.value = sch.id_mandor || ''
  rescheduleNote.value = sch.catatan || ''
}

async function submitReschedule() {
  if (!rescheduleModal.value) return
  if (!rescheduleDate.value || !rescheduleMandorId.value) {
    store.notify('Tanggal baru dan mandor wajib dipilih.')
    return
  }
  rescheduleBusy.value = true
  const res = await scheduleApi.reschedule(rescheduleModal.value.id_jadwal, {
    tgl_jadwal: rescheduleDate.value,
    id_mandor: rescheduleMandorId.value,
    catatan: rescheduleNote.value.trim() || null,
  })
  rescheduleBusy.value = false
  if (!res.ok) {
    store.notify(res.message || 'Gagal menjadwalkan ulang jadwal.')
    return
  }
  store.notify(res.message || 'Jadwal berhasil dijadwalkan ulang.')
  rescheduleModal.value = null
  await store.fetchAll(role.value)
}


const updatingScheduleId = ref(null)

async function updateScheduleProgress(sch, nextStatus) {
  if (!sch?.id_jadwal || !nextStatus) return
  updatingScheduleId.value = sch.id_jadwal
  const res = await scheduleApi.updateStatus(sch.id_jadwal, {
    status: nextStatus,
    catatan: `Status diperbarui menjadi ${nextStatus} pada ${new Date().toISOString().slice(0, 16).replace('T', ' ')}`,
  })
  updatingScheduleId.value = null
  if (!res.ok) {
    store.notify(res.message || 'Gagal memperbarui status jadwal.')
    return
  }
  store.notify(`Status jadwal diperbarui menjadi ${statusInfo(nextStatus).label}.`)
  await store.fetchAll(role.value)
}



const proofPhotoModal = ref(null)

function openProofPhoto(sch) {
  const url = getScheduleProofUrl(sch)
  proofPhotoModal.value = { sch, url }
}

function getScheduleProofUrl(sch) {
  const raw = sch?.foto_bukti_url || sch?.bukti_foto || sch?.catatan || ''
  const match = String(raw).match(/(serah-terima\/[^\s|]+|inspeksi\/[^\s|]+|storage\/[^\s|]+)/i)
  if (!match) return ''
  let p = match[1].replace(/^\/+/, '')
  if (!p.startsWith('storage/')) p = `storage/${p}`
  return `/${p}`
}

const handoverModal = ref(null)
const handoverRecipient = ref('')
const handoverPhotoFile = ref(null)
const handoverNote = ref('')
const handoverBusy = ref(false)

function openHandoverModal(sch) {
  handoverModal.value = sch
  handoverRecipient.value = ''
  handoverPhotoFile.value = null
  handoverNote.value = ''
}

function onHandoverPhotoChange(e) {
  const file = e?.target?.files?.[0] || null
  handoverPhotoFile.value = file
}

async function submitHandover() {
  if (!handoverModal.value) return
  if (!handoverRecipient.value.trim()) {
    store.notify('Nama penerima lapangan wajib diisi.')
    return
  }
  handoverBusy.value = true
  let payload
  if (handoverPhotoFile.value) {
    const fd = new FormData()
    fd.append('status', 'selesai')
    fd.append('penerima_lapangan', handoverRecipient.value.trim())
    if (handoverNote.value.trim()) fd.append('catatan', handoverNote.value.trim())
    fd.append('foto_bukti', handoverPhotoFile.value)
    payload = fd
  } else {
    payload = {
      status: 'selesai',
      penerima_lapangan: handoverRecipient.value.trim(),
      catatan: handoverNote.value.trim() || null,
    }
  }
  const res = await scheduleApi.updateStatus(handoverModal.value.id_jadwal, payload)
  handoverBusy.value = false
  if (!res.ok) {
    store.notify(res.message || 'Gagal mengonfirmasi serah terima.')
    return
  }
  store.notify('Serah terima tersimpan, jadwal Selesai, dan pesanan Berjalan.')
  handoverModal.value = null
  handoverRecipient.value = ''
  handoverPhotoFile.value = null
  handoverNote.value = ''
  await store.fetchAll(role.value)
}

async function submitCancelSchedule() {
  cancelScheduleBusy.value = true
  const res = await scheduleApi.updateStatus(cancelScheduleModal.value.id_jadwal, {
    status: 'dibatalkan',
    catatan: cancelScheduleNote.value.trim() || 'Dibatalkan oleh Admin melalui panel jadwal.',
  })
  cancelScheduleBusy.value = false
  if (!res.ok) {
    store.notify(res.message || 'Gagal membatalkan jadwal.')
    return
  }
  cancelScheduleModal.value = null
  cancelScheduleNote.value = ''
  await store.fetchAll(role.value)
}

const inspectionModal = ref(null)
const inspectionNote = ref('')
const inspectionItems = ref([])
const inspectionBusy = ref(false)

function openInspectionModal(sch) {
  const fullOrder = (store.data.orders || []).find((o) => o.id_pesanan === sch.id_pesanan) || sch.pesanan
  const details = fullOrder?.detail_pesanan || fullOrder?.detailPesanan || []
  inspectionModal.value = { ...sch, pesanan: fullOrder || sch.pesanan }
  inspectionNote.value = ''
  inspectionItems.value = details.map((d) => {
    const qty = Number(d.jumlah || 0)
    return {
      id_barang: d.id_barang,
      nama_barang: d.barang?.nama_barang || `Barang #${d.id_barang}`,
      jumlah_pesanan: qty,
      jumlah_baik: qty,
      jumlah_rusak: 0,
      jumlah_hilang: 0,
    }
  })
}

async function submitInspection() {
  if (!inspectionModal.value) return
  if (!inspectionItems.value.length) {
    store.notify('Tidak ada rincian barang pada pesanan jadwal ini.')
    return
  }
  inspectionBusy.value = true
  const res = await inspectionApi.create({
    id_jadwal: inspectionModal.value.id_jadwal,
    catatan: inspectionNote.value.trim() || null,
    items: inspectionItems.value.map((it) => ({
      id_barang: it.id_barang,
      jumlah_baik: Number(it.jumlah_baik || 0),
      jumlah_rusak: Number(it.jumlah_rusak || 0),
      jumlah_hilang: Number(it.jumlah_hilang || 0),
    })),
  })
  inspectionBusy.value = false
  if (!res.ok) {
    store.notify(res.message || 'Gagal menyimpan hasil inspeksi.')
    return
  }
  store.notify(res.message || 'Hasil inspeksi berhasil disimpan.')
  inspectionModal.value = null
  inspectionItems.value = []
  inspectionNote.value = ''
  await store.fetchAll(role.value)
}
const modalOpen = ref(false)
const modalType = ref('')
const saving = ref(false)
const downloading = ref(false)
const formError = ref('')
const selectedRow = ref(null)
const photoInput = ref(null)
const stMap = {
  menunggu_pembayaran: ['Menunggu Bayar', '#fef3c7', '#92400e'],
  menunggu_verifikasi_bayar: ['Verifikasi Bayar', '#e0e7ff', '#3730a3'],
  menunggu_verifikasi: ['Verifikasi Bayar', '#e0e7ff', '#3730a3'],
  disetujui: ['Diproses', '#dbeafe', '#1e40af'],
  diproses: ['Diproses', '#dbeafe', '#1e40af'],
  dijadwalkan: ['Dijadwalkan', '#f3e8ff', '#6b21a8'],
  berjalan: ['Dikirim', '#ffedd5', '#9a3412'],
  dikirim: ['Dikirim', '#ffedd5', '#9a3412'],
  diterima: ['Diterima', '#ccfbf1', '#115e59'],
  dikembalikan: ['Dikembalikan', '#fce7f3', '#9d174d'],
  selesai: ['Selesai', '#dcfce7', '#166534'],
  belum_lunas: ['Belum Lunas', '#fee2e2', '#991b1b'],
  dp_dibayar: ['DP Dibayar', '#fef3c7', '#92400e'],
  lunas: ['Lunas', '#dcfce7', '#166534'],
  terjadwal: ['Terjadwal', '#dbeafe', '#1e40af'],
  dalam_perjalanan: ['Dalam Perjalanan', '#fef3c7', '#92400e'],
  terkirim: ['Terkirim', '#e0e7ff', '#3730a3'],
  diambil: ['Diambil', '#dcfce7', '#166534'],
  dijadwalkan_ulang: ['Dijadwalkan Ulang', '#e0e7ff', '#3730a3'],
  gagal: ['Gagal', '#fee2e2', '#991b1b'],
  dibatalkan: ['Dibatalkan', '#fee2e2', '#991b1b'],
  menunggu_refund: ['Menunggu Refund', '#fef3c7', '#92400e'],
}
const statusInfo = (s) => {
  const x = stMap[s]
  return x ? { label: x[0], bg: x[1], color: x[2] } : { label: s, bg: '#f1f5f9', color: '#334155' }
}
const invPaid = (inv) =>
  (inv?.pembayaran || []).filter((p) => p.status === 'terverifikasi').reduce((s, p) => s + Number(p.jumlah || 0), 0)
const invRemaining = (inv) => Math.max(0, Number(inv?.total_tagihan || 0) - invPaid(inv))
async function confirmOrderReceived(row) {
  const res = await orderApi.receive(row.id_pesanan)
  if (!res.ok) {
    store.notify(res.message)
    return
  }
  store.notify('Pesanan ditandai Diterima di lokasi proyek.')
  await store.fetchAll(role.value)
  detailOrderModal.value = (store.data.orders || []).find((o) => o.id_pesanan === row.id_pesanan) || null
}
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
const approvedOrders = computed(() => {
  const list = store.data.orders || []
  return list.filter((o) => {
    const validSt = form.jenis === 'pengambilan'
      ? ['diterima', 'dikirim', 'terkirim', 'berjalan'].includes(o.status)
      : ['disetujui', 'diproses'].includes(o.status)
    const matchPr = !selectedProjectFilter.value || String(o.id_proyek) === String(selectedProjectFilter.value)
    return validSt && matchPr
  })
})
const scheduleProjects = computed(() => {
  const list = (store.data.orders || []).filter((o) =>
    form.jenis === 'pengambilan'
      ? ['diterima', 'dikirim', 'terkirim', 'berjalan'].includes(o.status)
      : ['disetujui', 'diproses'].includes(o.status)
  )
  const map = new Map()
  list.forEach((o) => {
    if (o.proyek) map.set(o.proyek.id_proyek, o.proyek)
  })
  return Array.from(map.values())
})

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
    selectedProjectFilter.value = ''
    form.jenis = row?.jenis || 'pengiriman'
    form.id_pesanan = row?.id_pesanan || approvedOrders.value[0]?.id_pesanan || ''
    form.id_mandor = mandorList.value[0]?.id_user || ''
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

async function verifyPayment(paymentId, action) {
  const label = action === 'approve' ? 'menyetujui' : 'menolak'
  if (!confirm(`Yakin ingin ${label} pembayaran ini?`)) return
  const res = await invoiceApi.verifyPayment(paymentId, { action })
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
              <td><span class="status-pill" :style="{ background: statusInfo(inv.status).bg, color: statusInfo(inv.status).color }">{{ statusInfo(inv.status).label }}</span></td>
              <td style="font-size:12px;line-height:1.5">
              <div><strong>Total Tagihan: {{ money(inv.total_tagihan) }}</strong></div>
              <div style="color:#475569">Sewa: {{ money(inv.total_sewa) }}<span v-if="Number(inv.total_klaim) > 0" style="color:#dc2626"> · Denda: {{ money(inv.total_klaim) }}</span></div>
              <div style="color:#166534">Dibayar: {{ money(invPaid(inv)) }} · <span :style="{ color: invRemaining(inv) > 0 ? '#dc2626' : '#166534', fontWeight: 700 }">Sisa: {{ money(invRemaining(inv)) }}</span></div>
            </td>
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
            <td><span class="status-pill" :style="{ background: statusInfo(inv.status).bg, color: statusInfo(inv.status).color }">{{ statusInfo(inv.status).label }}</span></td>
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

    <!-- 3. TABEL PESANAN -->
    <div v-else-if="moduleKey === 'orders'" class="table-scroll">
      <table>
        <thead>
          <tr>
            <th>No. Pesanan</th>
            <th>Pelanggan & Proyek</th>
            <th>Tanggal Sewa</th>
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
            <td>
              <span class="status-pill" :style="{ background: statusInfo(ord.status).bg, color: statusInfo(ord.status).color }">{{ statusInfo(ord.status).label }}</span>
              <div v-if="ord.status === 'dibatalkan' && ord.status_refund === 'menunggu_refund'" style="margin-top:4px;font-size:11px;font-weight:700;color:#b45309">
                Refund Menunggu: Rp{{ Number(ord.nominal_refund || 0).toLocaleString('id-ID') }}
              </div>
              <div v-else-if="ord.status === 'dibatalkan' && ord.status_refund === 'selesai_refund'" style="margin-top:4px;font-size:11px;font-weight:700;color:#15803d">
                Refund Selesai: Rp{{ Number(ord.nominal_refund || 0).toLocaleString('id-ID') }}
              </div>
            </td>
            <td>
              <div class="action-row">
                <button
                  class="filter-button"
                  style="padding:6px 12px;font-size:12px;display:inline-flex;align-items:center;gap:5px"
                  @click="refundModal = null; detailOrderModal = ord"
                >
                  <Eye :size="14" /> Lihat Detail
                </button>
                <button
                  v-if="role === 'admin' && ['menunggu_pembayaran', 'menunggu_verifikasi_bayar'].includes(ord.status)"
                  class="button button-primary"
                  style="padding:6px 12px;font-size:12px"
                  @click="approveOrder(ord)"
                >
                  Proses
                </button>
                <button
                  v-if="role === 'admin' && ord.status === 'dibatalkan' && ord.status_refund === 'menunggu_refund'"
                  class="button button-primary"
                  style="padding:6px 12px;font-size:12px;background:#d97706;border-color:#d97706"
                  @click="openRefundModal(ord)"
                >
                  Proses Refund
                </button>
                <button
                  v-if="role === 'admin' && ord.status === 'terkirim'"
                  class="filter-button"
                  style="padding:5px 10px;font-size:12px;white-space:nowrap;background:#f0fdfa;color:#0f766e;border-color:#5eead4"
                  @click="openModal('schedules', { jenis: 'pengambilan', id_pesanan: ord.id_pesanan })"
                >
                  Jadwalkan Pengambilan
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
            <th>Aksi</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="sch in filteredRows" :key="sch.id_jadwal">
            <td class="id-cell">{{ sch.pesanan?.no_pesanan }}</td>
            <td style="text-transform:capitalize">{{ sch.jenis }}</td>
            <td>{{ sch.tgl_jadwal }}</td>
            <td>{{ sch.mandor?.nama || '-' }}</td>
            <td><span class="status-pill" :style="{ background: statusInfo(sch.status).bg, color: statusInfo(sch.status).color }">{{ statusInfo(sch.status).label }}</span></td>
            <td>
              <button
                v-if="sch.surat_jalan && ['terjadwal', 'selesai'].includes(sch.status)"
                class="icon-button"
                title="Unduh Surat Jalan (PDF)"
                @click="downloadPdfFile(`/pdf/surat-jalan/${sch.surat_jalan.id_surat_jalan}`, `${sch.surat_jalan.no_dokumen}.pdf`)"
              >
                <FileDown :size="16" />
              </button>
              <button
                v-else-if="sch.surat_jalan"
                class="icon-button"
                disabled
                title="Surat Jalan dinonaktifkan (Jadwal dibatalkan / belum sah)"
                style="opacity:0.4;cursor:not-allowed"
              >
                <FileDown :size="16" />
              </button>
              <span v-else style="color:#94a3b8;font-size:12px">-</span>
            </td>
            <td>
              <div class="action-row" style="flex-wrap:wrap;gap:6px">
                <button
                  v-if="role === 'admin' && sch.status === 'terjadwal'"
                  class="filter-button"
                  style="padding:5px 10px;font-size:12px;color:#dc2626;border-color:#fca5a5"
                  @click="cancelScheduleModal = sch; cancelScheduleNote = ''"
                >
                  Batalkan
                </button>
                <button
                  v-if="role === 'admin' && sch.status === 'gagal'"
                  class="filter-button"
                  style="padding:5px 10px;font-size:12px;color:#0f766e;border-color:#5eead4"
                  @click="openRescheduleModal(sch)"
                >
                  Jadwalkan Ulang
                </button>
                <button
                  v-if="getScheduleProofUrl(sch)"
                  class="filter-button"
                  style="padding:5px 10px;font-size:12px;color:#1d4ed8;border-color:#93c5fd"
                  @click="openProofPhoto(sch)"
                >
                  Foto Bukti
                </button>
              </div>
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
          <template v-if="role === 'admin' && proofModal.payment.status === 'menunggu_verifikasi'">
            <button
              type="button"
              class="filter-button"
              style="color:#dc2626;border-color:#fecaca"
              @click="verifyPayment(proofModal.payment.id_pembayaran, 'reject')"
            >
              <XCircle :size="15" /> Tolak Pembayaran
            </button>
            <button
              type="button"
              class="button button-primary"
              @click="verifyPayment(proofModal.payment.id_pembayaran, 'approve')"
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
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">
            <div>
              <label class="field-label">1. Jenis Tugas</label>
              <select v-model="form.jenis" class="std-input" @change="selectedProjectFilter = ''; form.id_pesanan = approvedOrders[0]?.id_pesanan || ''">
                <option value="pengiriman">Pengiriman (Terverifikasi)</option>
                <option value="pengambilan">Pengambilan / Penjemputan</option>
              </select>
            </div>
            <div>
              <label class="field-label">Tanggal Jadwal</label>
              <input v-model="form.tgl_jadwal" type="date" class="std-input" required />
            </div>
          </div>

          <label class="field-label">2. Filter Nama Proyek</label>
          <select v-model="selectedProjectFilter" class="std-input" @change="form.id_pesanan = approvedOrders[0]?.id_pesanan || ''">
            <option value="">-- Semua Proyek ({{ scheduleProjects.length }}) --</option>
            <option v-for="pr in scheduleProjects" :key="pr.id_proyek" :value="pr.id_proyek">
              {{ pr.nama_proyek }}
            </option>
          </select>

          <label class="field-label">3. Pilih Nomor Pesanan</label>
          <select v-model="form.id_pesanan" class="std-input" required>
            <option v-if="!approvedOrders.length" disabled value="">Belum ada pesanan siap dijadwalkan</option>
            <option v-for="o in approvedOrders" :key="o.id_pesanan" :value="o.id_pesanan">
              {{ o.no_pesanan }} — {{ o.proyek?.nama_proyek }} ({{ o.tgl_mulai_sewa }} s.d. {{ o.tgl_selesai_sewa }})
            </option>
          </select>

          <label class="field-label">Pilih Mandor Lapangan</label>
          <select v-model="form.id_mandor" class="std-input" required>
            <option v-for="m in mandorList" :key="m.id_user" :value="m.id_user">{{ m.nama }}</option>
          </select>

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
  <!-- POP-UP DETAIL PESANAN, PDF, KEUANGAN (DP/DENDA/PELUNASAN) & KONDISI BARANG -->
  <div v-if="detailOrderModal" class="modal-overlay" style="background:rgba(15,23,42,0.58);z-index:80" @click.self="detailOrderModal = null">
    <div class="modal-dialog" style="width:95vw;max-width:1040px;max-height:88vh;overflow-y:auto;background:#ffffff;border-radius:16px;padding:24px;box-shadow:0 24px 48px -12px rgba(15,23,42,0.28);color:#0f172a">
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px;gap:8px;flex-wrap:wrap">
        <h3 style="margin:0">Detail Pesanan — {{ detailOrderModal.no_pesanan }}</h3>
        <div style="display:flex;gap:8px;align-items:center">
          <button
            v-if="detailOrderModal.penawaran"
            class="filter-button"
            style="padding:6px 10px;font-size:12px;display:inline-flex;align-items:center;gap:5px"
            @click="downloadPdfFile(`/pdf/penawaran/${detailOrderModal.penawaran.id_penawaran}`, `${detailOrderModal.penawaran.no_dokumen}.pdf`)"
          >
            <FileDown :size="14" /> PDF Penawaran
          </button>
          <button
            v-if="detailOrderModal.invoice"
            class="filter-button"
            style="padding:6px 10px;font-size:12px;display:inline-flex;align-items:center;gap:5px;color:#1d4ed8;border-color:#bfdbfe;background:#eff6ff"
            @click="downloadPdfFile(`/pdf/invoice/${detailOrderModal.invoice.id_invoice}`, `${detailOrderModal.invoice.no_dokumen}.pdf`)"
          >
            <FileDown :size="14" /> PDF Invoice
          </button>
          <button class="icon-button" @click="detailOrderModal = null"><X :size="18" /></button>
        </div>
      </div>

      <div style="background:#f8fafc;border:1px solid #e2e8f0;padding:12px;border-radius:10px;font-size:13px;margin-bottom:14px;display:grid;grid-template-columns:1fr 1fr;gap:8px">
        <div><strong>Pelanggan:</strong> {{ detailOrderModal.pelanggan?.nama_pelanggan }} ({{ detailOrderModal.pelanggan?.perusahaan || '-' }})</div>
        <div><strong>Proyek:</strong> {{ detailOrderModal.proyek?.nama_proyek }}</div>
        <div><strong>Periode Sewa:</strong> {{ detailOrderModal.tgl_mulai_sewa }} s.d. {{ detailOrderModal.tgl_selesai_sewa }}</div>
        <div style="display:flex;align-items:center;gap:8px;flex-wrap:wrap">
          <strong>Status:</strong>
          <span class="status-pill" :style="{ background: statusInfo(detailOrderModal.status).bg, color: statusInfo(detailOrderModal.status).color }">{{ statusInfo(detailOrderModal.status).label }}</span>
          <button v-if="role === 'admin' && ['dikirim', 'berjalan'].includes(detailOrderModal.status)" class="button button-primary" style="padding:4px 9px;font-size:11px" @click="confirmOrderReceived(detailOrderModal)">Tandai Diterima</button>
        </div>
      </div>

      <div
        v-if="detailOrderModal.status === 'dibatalkan' || detailOrderModal.alasan_batal || detailOrderModal.status_refund"
        style="background:#fff1f2;border:1px solid #fecdd3;border-radius:10px;padding:10px 12px;margin-bottom:14px;font-size:12px;color:#881337;display:flex;flex-direction:column;gap:4px"
      >
        <div><strong>Alasan Pembatalan:</strong> {{ detailOrderModal.alasan_batal || '-' }}</div>
        <div v-if="detailOrderModal.status_refund">
          <strong>Status Refund:</strong> {{ detailOrderModal.status_refund }}
          <span v-if="Number(detailOrderModal.nominal_refund || 0) > 0"> — {{ money(detailOrderModal.nominal_refund) }}</span>
        </div>
        <div v-if="detailOrderModal.catatan_refund">
          <strong>Catatan / Referensi Refund:</strong> {{ detailOrderModal.catatan_refund }}
        </div>
      </div>

      <strong style="font-size:13px">1. Rincian Peralatan Disewa</strong>
      <table style="width:100%;font-size:12px;margin:6px 0 14px;border-collapse:collapse">
        <thead><tr style="background:#f1f5f9"><th style="padding:6px;text-align:left">Barang</th><th>Qty</th><th>Harga/Hr</th><th style="text-align:right;padding:6px">Subtotal</th></tr></thead>
        <tbody><tr v-for="d in detailOrderModal.detail_pesanan || []" :key="d.id_detail" style="border-bottom:1px solid #e2e8f0">
          <td style="padding:6px">{{ d.barang?.nama_barang }}</td><td style="text-align:center">{{ d.jumlah }} unit</td><td style="text-align:center">{{ money(d.harga_satuan) }}</td><td style="text-align:right;padding:6px">{{ money(d.subtotal) }}</td>
        </tr></tbody>
      </table>

      <strong style="font-size:13px">2. Rincian Tagihan, DP, Denda & Pelunasan</strong>
      <div v-if="detailOrderModal.invoice" style="background:#f8fafc;border:1px solid #e2e8f0;border-radius:10px;padding:10px 12px;margin:6px 0 10px;font-size:12px;display:grid;grid-template-columns:repeat(auto-fit,minmax(120px,1fr));gap:8px">
        <div><span style="color:#64748b;display:block">Total Sewa</span><strong>{{ money(detailOrderModal.invoice.total_sewa) }}</strong></div>
        <div><span style="color:#64748b;display:block">Denda Rusak/Hilang</span><strong style="color:#dc2626">{{ money(detailOrderModal.invoice.total_klaim) }}</strong></div>
        <div><span style="color:#64748b;display:block">Total Tagihan</span><strong style="color:#1d4ed8">{{ money(detailOrderModal.invoice.total_tagihan) }}</strong></div>
        <div><span style="color:#64748b;display:block">Terbayar (DP/Lunas)</span><strong style="color:#166534">{{ money(invPaid(detailOrderModal.invoice)) }}</strong></div>
        <div><span style="color:#64748b;display:block">Sisa Tagihan</span><strong style="color:#dc2626">{{ money(invRemaining(detailOrderModal.invoice)) }}</strong></div>
      </div>
      <div v-if="!detailOrderModal.invoice?.pembayaran?.length" style="font-size:12px;color:#64748b;margin:4px 0 14px">Belum ada riwayat pembayaran.</div>
      <table v-else style="width:100%;font-size:12px;margin:6px 0 14px;border-collapse:collapse">
        <thead><tr style="background:#f1f5f9"><th style="padding:6px;text-align:left">Tanggal</th><th>Metode</th><th>Keterangan (DP/Pelunasan)</th><th>Status</th><th style="text-align:right;padding:6px">Nominal</th></tr></thead>
        <tbody><tr v-for="py in detailOrderModal.invoice.pembayaran" :key="py.id_pembayaran" style="border-bottom:1px solid #e2e8f0">
          <td style="padding:6px">{{ (py.tgl_bayar || '').slice(0,16) }}</td><td style="text-transform:uppercase">{{ py.metode }}</td><td>{{ py.catatan || '-' }}</td><td>{{ py.status }}</td><td style="text-align:right;padding:6px">{{ money(py.jumlah) }}</td>
        </tr></tbody>
      </table>

      <strong style="font-size:13px">3. Hasil Inspeksi & Kondisi Barang (Rusak / Hilang per Item)</strong>
      <div v-for="j in detailOrderModal.jadwal || []" :key="j.id_jadwal" style="font-size:12px;margin-top:6px">
        <div v-if="j.inspeksi?.detail_inspeksi?.length" style="background:#fff7ed;border:1px solid #fed7aa;padding:8px 10px;border-radius:8px">
          <div style="font-weight:700;margin-bottom:4px;text-transform:capitalize">Inspeksi {{ j.jenis }} ({{ j.tgl_jadwal }}) — Mandor: {{ j.mandor?.nama || '-' }}</div>
          <div v-for="di in j.inspeksi.detail_inspeksi" :key="di.id_detail_inspeksi" style="display:flex;justify-content:space-between;padding:2px 0">
            <span>• {{ di.barang?.nama_barang }}</span>
            <span>Baik: <strong style="color:#166534">{{ di.jumlah_baik }}</strong> | Rusak: <strong style="color:#d97706">{{ di.jumlah_rusak }}</strong> | Hilang: <strong style="color:#dc2626">{{ di.jumlah_hilang }}</strong></span>
          </div>
        </div>
      </div>
    </div>
  </div>

  <!-- MODAL MANDIRI: PROSES PENGEMBALIAN DANA (REFUND) -->
  <div v-if="refundModal" class="modal-overlay" @click.self="refundModal = null">
    <div class="modal-dialog" style="width:100%;max-width:480px;background:#ffffff;border-radius:16px;padding:24px;box-shadow:0 20px 25px -5px rgba(0,0,0,0.2)">
      <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:12px;margin-bottom:14px">
        <div>
          <h3 style="margin:0 0 4px;font-size:17px;color:#0f172a">Proses Pengembalian Dana (Refund)</h3>
          <p style="margin:0;font-size:13px;color:#64748b">
            Pesanan {{ refundModal.no_pesanan }} · {{ refundModal.pelanggan?.perusahaan || refundModal.pelanggan?.nama_pelanggan }}
          </p>
        </div>
        <button class="icon-button" style="flex-shrink:0" @click="refundModal = null"><X :size="18" /></button>
      </div>

      <div style="display:flex;flex-direction:column;gap:12px">
        <div style="background:#fff1f2;border:1px solid #fecdd3;border-radius:10px;padding:10px 12px;font-size:13px;color:#881337">
          <strong>Alasan Pembatalan Pelanggan:</strong> {{ refundModal.alasan_batal || '-' }}
        </div>
        <div style="background:#fef3c7;border:1px solid #fcd34d;border-radius:10px;padding:10px 12px;font-size:13px;color:#92400e">
          Nominal Dana yang Dikembalikan: <strong>Rp{{ Number(refundModal.nominal_refund || 0).toLocaleString('id-ID') }}</strong>
        </div>
        <div style="width:100%">
          <label style="display:block;font-size:12px;font-weight:700;margin-bottom:6px;color:#1e293b">
            Bukti / Catatan Referensi Transfer Pengembalian <span style="color:#dc2626">*</span>
          </label>
          <textarea
            v-model="refundNote"
            rows="3"
            style="display:block;width:100%;min-width:100%;padding:10px 12px;border:1px solid #cbd5e1;border-radius:9px;font-size:13px;font-family:inherit;background:#ffffff;color:#0f172a;box-sizing:border-box;resize:vertical"
            placeholder="Contoh: Dana telah ditransfer balik ke rekening BCA pelanggan a.n. Budi (Ref: TRF-20261211)"
          ></textarea>
        </div>
      </div>

      <div style="display:flex;justify-content:flex-end;gap:10px;margin-top:16px">
        <button type="button" class="filter-button" @click="refundModal = null">Batal</button>
        <button type="button" class="button button-primary" :disabled="refundBusy" @click="submitRefund">
          {{ refundBusy ? 'Menyimpan...' : 'Tandai Dana Dikembalikan' }}
        </button>
      </div>
    </div>
  </div>

  <!-- MODAL MANDIRI: KONFIRMASI PEMBATALAN JADWAL OLEH ADMIN -->
  <div v-if="cancelScheduleModal" class="modal-overlay" @click.self="cancelScheduleModal = null">
    <div class="modal-dialog" style="width:100%;max-width:450px;background:#ffffff;border-radius:16px;padding:24px;box-shadow:0 20px 25px -5px rgba(0,0,0,0.2)">
      <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:12px;margin-bottom:14px">
        <div>
          <h3 style="margin:0 0 4px;font-size:17px;color:#0f172a">Batalkan Jadwal Operasional?</h3>
          <p style="margin:0;font-size:13px;color:#64748b">
            Pesanan {{ cancelScheduleModal.pesanan?.no_pesanan }} · Tanggal {{ cancelScheduleModal.tgl_jadwal }}
          </p>
        </div>
        <button class="icon-button" style="flex-shrink:0" @click="cancelScheduleModal = null"><X :size="18" /></button>
      </div>

      <div style="display:flex;flex-direction:column;gap:10px">
        <p style="margin:0;font-size:13px;color:#475569;line-height:1.45">
          Jadwal yang dibatalkan akan menonaktifkan Surat Jalan terkait dan mengembalikan status pesanan ke <strong>Diproses</strong>.
        </p>
        <div style="width:100%">
          <label style="display:block;font-size:12px;font-weight:700;margin-bottom:6px;color:#1e293b">Alasan Pembatalan Jadwal (Opsional)</label>
          <input
            v-model="cancelScheduleNote"
            type="text"
            style="display:block;width:100%;padding:9px 12px;border:1px solid #cbd5e1;border-radius:9px;font-size:13px;background:#ffffff;color:#0f172a;box-sizing:border-box"
            placeholder="Contoh: Jadwal uji / perubahan armada"
          />
        </div>
      </div>

      <div style="display:flex;justify-content:flex-end;gap:10px;margin-top:16px">
        <button type="button" class="filter-button" @click="cancelScheduleModal = null">Tutup</button>
        <button
          type="button"
          class="button button-primary"
          style="background:#dc2626;border-color:#dc2626"
          :disabled="cancelScheduleBusy"
          @click="submitCancelSchedule"
        >
          {{ cancelScheduleBusy ? 'Memproses...' : 'Ya, Batalkan Jadwal' }}
        </button>
      </div>
    </div>
  </div>

  <!-- MODAL MANDIRI: INPUT HASIL INSPEKSI BARANG -->
  <div v-if="inspectionModal" class="modal-overlay" @click.self="inspectionModal = null">
    <div class="modal-dialog" style="width:100%;max-width:560px;background:#ffffff;border-radius:16px;padding:24px;box-shadow:0 20px 25px -5px rgba(0,0,0,0.2)">
      <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:12px;margin-bottom:14px">
        <div>
          <h3 style="margin:0 0 4px;font-size:17px;color:#0f172a">Input Hasil Inspeksi Barang</h3>
          <p style="margin:0;font-size:13px;color:#64748b">
            Pesanan {{ inspectionModal.pesanan?.no_pesanan || '-' }} · Jenis: <strong style="text-transform:capitalize">{{ inspectionModal.jenis }}</strong> · Tanggal: {{ inspectionModal.tgl_jadwal }}
          </p>
        </div>
        <button class="icon-button" style="flex-shrink:0" @click="inspectionModal = null"><X :size="18" /></button>
      </div>

      <div style="display:flex;flex-direction:column;gap:10px">
        <div v-for="(it, idx) in inspectionItems" :key="idx" style="border:1px solid #e2e8f0;border-radius:10px;padding:10px 12px;background:#f8fafc">
          <div style="font-size:13px;font-weight:700;color:#0f172a;margin-bottom:8px">
            {{ it.nama_barang }} <span style="font-weight:400;color:#64748b">(Pesanan: {{ it.jumlah_pesanan }} unit)</span>
          </div>
          <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(95px,1fr));gap:8px">
            <div>
              <label style="display:block;font-size:11px;font-weight:700;color:#166534;margin-bottom:4px">Baik</label>
              <input v-model.number="it.jumlah_baik" type="number" min="0" style="width:100%;padding:7px 9px;border:1px solid #cbd5e1;border-radius:8px;font-size:13px;background:#ffffff;color:#0f172a;box-sizing:border-box" />
            </div>
            <div>
              <label style="display:block;font-size:11px;font-weight:700;color:#d97706;margin-bottom:4px">Rusak</label>
              <input v-model.number="it.jumlah_rusak" type="number" min="0" style="width:100%;padding:7px 9px;border:1px solid #cbd5e1;border-radius:8px;font-size:13px;background:#ffffff;color:#0f172a;box-sizing:border-box" />
            </div>
            <div>
              <label style="display:block;font-size:11px;font-weight:700;color:#dc2626;margin-bottom:4px">Hilang</label>
              <input v-model.number="it.jumlah_hilang" type="number" min="0" style="width:100%;padding:7px 9px;border:1px solid #cbd5e1;border-radius:8px;font-size:13px;background:#ffffff;color:#0f172a;box-sizing:border-box" />
            </div>
          </div>
        </div>

        <div style="width:100%">
          <label style="display:block;font-size:12px;font-weight:700;margin-bottom:6px;color:#1e293b">Catatan Inspeksi (Opsional)</label>
          <input
            v-model="inspectionNote"
            type="text"
            style="display:block;width:100%;padding:9px 12px;border:1px solid #cbd5e1;border-radius:9px;font-size:13px;background:#ffffff;color:#0f172a;box-sizing:border-box"
            placeholder="Catatan kondisi barang di lapangan"
          />
        </div>
      </div>

      <div style="display:flex;justify-content:flex-end;gap:10px;margin-top:16px">
        <button type="button" class="filter-button" @click="inspectionModal = null">Batal</button>
        <button
          type="button"
          class="button button-primary"
          :disabled="inspectionBusy"
          @click="submitInspection"
        >
          {{ inspectionBusy ? 'Menyimpan...' : 'Simpan Inspeksi' }}
        </button>
      </div>
    </div>
  </div>


  <!-- MODAL MANDIRI: JADWALKAN ULANG JADWAL GAGAL -->
  <div v-if="rescheduleModal" class="modal-overlay" @click.self="rescheduleModal = null">
    <div class="modal-dialog" style="width:100%;max-width:460px;background:#ffffff;border-radius:16px;padding:24px;box-shadow:0 20px 25px -5px rgba(0,0,0,0.2)">
      <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:12px;margin-bottom:14px">
        <div>
          <h3 style="margin:0 0 4px;font-size:17px;color:#0f172a">Jadwalkan Ulang Jadwal Gagal</h3>
          <p style="margin:0;font-size:13px;color:#64748b">
            Pesanan {{ rescheduleModal.pesanan?.no_pesanan || '-' }} · Jenis: <strong style="text-transform:capitalize">{{ rescheduleModal.jenis }}</strong>
          </p>
        </div>
        <button class="icon-button" style="flex-shrink:0" @click="rescheduleModal = null"><X :size="18" /></button>
      </div>

      <div style="display:flex;flex-direction:column;gap:10px">
        <div>
          <label style="display:block;font-size:12px;font-weight:700;margin-bottom:6px;color:#1e293b">Tanggal Jadwal Baru</label>
          <input v-model="rescheduleDate" type="date" style="display:block;width:100%;padding:9px 12px;border:1px solid #cbd5e1;border-radius:9px;font-size:13px;background:#ffffff;color:#0f172a;box-sizing:border-box" />
        </div>
        <div>
          <label style="display:block;font-size:12px;font-weight:700;margin-bottom:6px;color:#1e293b">Mandor Bertugas</label>
          <select v-model="rescheduleMandorId" style="display:block;width:100%;padding:9px 12px;border:1px solid #cbd5e1;border-radius:9px;font-size:13px;background:#ffffff;color:#0f172a;box-sizing:border-box">
            <option value="">-- Pilih Mandor --</option>
            <option v-for="m in mandorList" :key="m.id_user" :value="m.id_user">{{ m.nama }} ({{ m.role }})</option>
          </select>
        </div>
        <div>
          <label style="display:block;font-size:12px;font-weight:700;margin-bottom:6px;color:#1e293b">Catatan (Opsional)</label>
          <input v-model="rescheduleNote" type="text" style="display:block;width:100%;padding:9px 12px;border:1px solid #cbd5e1;border-radius:9px;font-size:13px;background:#ffffff;color:#0f172a;box-sizing:border-box" placeholder="Contoh: Kirim ulang" />
        </div>
      </div>

      <div style="display:flex;justify-content:flex-end;gap:10px;margin-top:16px">
        <button type="button" class="filter-button" @click="rescheduleModal = null">Batal</button>
        <button type="button" class="button button-primary" :disabled="rescheduleBusy" @click="submitReschedule">
          {{ rescheduleBusy ? 'Menyimpan...' : 'Simpan Jadwal Ulang' }}
        </button>
      </div>
    </div>
  </div>


  <!-- MODAL FOTO BUKTI SERAH TERIMA -->
  <div v-if="proofPhotoModal" class="modal-overlay" style="z-index:120" @click.self="proofPhotoModal = null">
    <div class="modal-dialog" style="width:100%;max-width:520px;background:#ffffff;border-radius:16px;padding:24px">
      <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:12px;margin-bottom:12px">
        <div>
          <h3 style="margin:0 0 4px;font-size:17px;color:#0f172a">Bukti Foto Serah Terima</h3>
          <p style="margin:0;font-size:12px;color:#64748b">
            {{ proofPhotoModal.sch?.pesanan?.no_pesanan || '-' }} · {{ proofPhotoModal.sch?.catatan || '' }}
          </p>
        </div>
        <button class="icon-button" @click="proofPhotoModal = null"><X :size="18" /></button>
      </div>
      <img
        :src="proofPhotoModal.url"
        alt="Bukti Foto Serah Terima"
        style="width:100%;max-height:380px;object-fit:contain;border-radius:10px;border:1px solid #e2e8f0;background:#f8fafc"
      />
    </div>
  </div>

  <!-- MODAL MANDIRI: KONFIRMASI SERAH TERIMA BARANG -->
  <div v-if="handoverModal" class="modal-overlay" @click.self="handoverModal = null">
    <div class="modal-dialog" style="width:100%;max-width:480px;background:#ffffff;border-radius:16px;padding:24px;box-shadow:0 20px 25px -5px rgba(0,0,0,0.2)">
      <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:12px;margin-bottom:14px">
        <div>
          <h3 style="margin:0 0 4px;font-size:17px;color:#0f172a">Konfirmasi Serah Terima Barang</h3>
          <p style="margin:0;font-size:13px;color:#64748b">
            Pesanan {{ handoverModal.pesanan?.no_pesanan || '-' }} · Tanggal: {{ handoverModal.tgl_jadwal }}
          </p>
        </div>
        <button class="icon-button" style="flex-shrink:0" @click="handoverModal = null"><X :size="18" /></button>
      </div>

      <div style="display:flex;flex-direction:column;gap:10px">
        <div>
          <label style="display:block;font-size:12px;font-weight:700;margin-bottom:6px;color:#1e293b">Nama Penerima Lapangan</label>
          <input
            v-model="handoverRecipient"
            type="text"
            style="display:block;width:100%;padding:9px 12px;border:1px solid #cbd5e1;border-radius:9px;font-size:13px;background:#ffffff;color:#0f172a;box-sizing:border-box"
            placeholder="Contoh: Pak Joko (Site Manager)"
          />
        </div>

        <div>
          <label style="display:block;font-size:12px;font-weight:700;margin-bottom:6px;color:#1e293b">Bukti Foto Serah Terima</label>
          <input
            type="file"
            accept="image/*"
            style="display:block;width:100%;padding:8px 10px;border:1px solid #cbd5e1;border-radius:9px;font-size:12px;background:#ffffff;color:#0f172a;box-sizing:border-box"
            @change="onHandoverPhotoChange"
          />
        </div>

        <div>
          <label style="display:block;font-size:12px;font-weight:700;margin-bottom:6px;color:#1e293b">Catatan Serah Terima (Opsional)</label>
          <input
            v-model="handoverNote"
            type="text"
            style="display:block;width:100%;padding:9px 12px;border:1px solid #cbd5e1;border-radius:9px;font-size:13px;background:#ffffff;color:#0f172a;box-sizing:border-box"
            placeholder="Catatan serah terima di lokasi proyek"
          />
        </div>
      </div>

      <div style="display:flex;justify-content:flex-end;gap:10px;margin-top:16px">
        <button type="button" class="filter-button" @click="handoverModal = null">Batal</button>
        <button type="button" class="button button-primary" :disabled="handoverBusy" @click="submitHandover">
          {{ handoverBusy ? 'Menyimpan...' : 'Konfirmasi Serah Terima' }}
        </button>
      </div>
    </div>
  </div>

</template>

<style scoped>
:deep(.modal-overlay) {
  position: fixed;
  inset: 0;
  background: rgba(15, 23, 42, 0.55);
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px;
  z-index: 90;
}

:deep(.modal-dialog) {
  background: #ffffff;
  color: #0f172a;
  border-radius: 16px;
  padding: 24px;
  box-shadow: 0 24px 48px -12px rgba(15, 23, 42, 0.28);
  max-height: 90vh;
  overflow-y: auto;
  position: relative;
  z-index: 91;
}
</style>
