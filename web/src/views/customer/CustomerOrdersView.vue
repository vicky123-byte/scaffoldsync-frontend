<script setup>
import { onMounted, ref } from 'vue'
import { useRoute } from 'vue-router'
import { AlertCircle, CheckCircle2, FileDown, Package, RotateCcw, Truck, User, XCircle } from 'lucide-vue-next'
import { masterApi, orderApi, scheduleApi } from '../../services/resources'
import { downloadPdfFile } from '../../services/api'
import { useAuthStore } from '../../stores/auth'

const route = useRoute()
const auth = useAuthStore()

const orders = ref([])
const schedules = ref([])
const projects = ref([])
const cancelTarget = ref(null)
const cancelReason = ref('')
const cancelBusy = ref(false)
const cancelError = ref('')
const noticeMsg = ref('')

async function loadAll() {
  const [resOrd, resSch, resProj] = await Promise.all([
    orderApi.list(),
    scheduleApi.list(),
    masterApi.proyek(),
  ])
  if (resOrd.ok) orders.value = resOrd.data.data || []
  if (resSch.ok) schedules.value = resSch.data.data || []
  if (resProj.ok) projects.value = resProj.data.data || []
}

onMounted(loadAll)

function rupiah(val) {
  return 'Rp' + Number(val || 0).toLocaleString('id-ID')
}

function canCancel(ord) {
  return ['menunggu_pembayaran', 'menunggu_verifikasi_bayar', 'disetujui', 'diproses', 'dijadwalkan'].includes(ord.status)
}

function openCancelModal(ord) {
  cancelTarget.value = ord
  cancelReason.value = ''
  cancelError.value = ''
}

async function submitCancel() {
  if (!cancelReason.value.trim() || cancelReason.value.trim().length < 5) {
    cancelError.value = 'Mohon isi alasan pembatalan minimal 5 karakter.'
    return
  }
  cancelBusy.value = true
  cancelError.value = ''
  const res = await orderApi.cancel(cancelTarget.value.id_pesanan, {
    alasan_batal: cancelReason.value.trim(),
  })
  cancelBusy.value = false
  if (!res.ok) {
    cancelError.value = res.message
    return
  }
  noticeMsg.value = res.data?.message || 'Pesanan berhasil dibatalkan.'
  cancelTarget.value = null
  await loadAll()
}

function statusLabel(st) {
  const map = {
    menunggu_pembayaran: 'Menunggu Pembayaran',
    menunggu_verifikasi_bayar: 'Menunggu Verifikasi Bayar',
    diproses: 'Diproses',
    dijadwalkan: 'Dijadwalkan',
    dikirim: 'Dikirim',
    berjalan: 'Dikirim',
    diterima: 'Diterima',
    dikembalikan: 'Dikembalikan (Menunggu Pelunasan)',
    selesai: 'Selesai',
    dibatalkan: 'Dibatalkan',
  }
  return map[st] || st
}

function statusStyle(st) {
  if (st === 'dibatalkan') return { background: '#fee2e2', color: '#991b1b' }
  if (st === 'selesai') return { background: '#dcfce7', color: '#166534' }
  return { background: '#eff6ff', color: '#1d4ed8' }
}

async function confirmReceived(ord) {
  const res = await orderApi.receive(ord.id_pesanan)
  if (res.ok) {
    await loadAll()
  }
}
</script>

<template>
  <!-- Tab 1: Pesanan & Dokumen Penawaran -->
  <div v-if="route.path === '/store/orders'">
    <div class="head">
      <h1><Package :size="20" /> Riwayat Pesanan & Dokumen</h1>
      <p>Pantau status penyewaan, pembatalan pesanan, pengembalian dana, dan unduh dokumen Penawaran resmi.</p>
    </div>

    <div v-if="noticeMsg" class="notice-ok">
      <CheckCircle2 :size="16" /> {{ noticeMsg }}
    </div>

    <div v-if="!orders.length" class="empty">Belum ada pesanan sewa.</div>
    <div v-else class="list">
      <article v-for="ord in orders" :key="ord.id_pesanan" class="card">
        <div class="row-top">
          <div>
            <strong>{{ ord.no_pesanan }}</strong>
            <small>{{ ord.proyek?.nama_proyek }} · {{ ord.tgl_mulai_sewa }} s/d {{ ord.tgl_selesai_sewa }}</small>
          </div>
          <span class="pill" :style="statusStyle(ord.status)">{{ statusLabel(ord.status) }}</span>
        </div>

        <ul class="items-ul">
          <li v-for="d in ord.detail_pesanan" :key="d.id_detail">
            {{ d.barang?.nama_barang }} — <strong>{{ d.jumlah }} unit</strong>
          </li>
        </ul>

        <!-- Box Informasi Pembatalan & Pemantauan Pengembalian Dana (Refund) -->
        <div v-if="ord.status === 'dibatalkan'" class="cancel-box">
          <div class="cancel-title"><XCircle :size="15" /> Pesanan Dibatalkan</div>
          <p class="cancel-reason"><strong>Alasan Pembatalan:</strong> {{ ord.alasan_batal || '-' }}</p>

          <div v-if="ord.status_refund === 'menunggu_refund'" class="refund-banner pending">
            <RotateCcw :size="15" />
            <div>
              <strong>Status Pengembalian Dana: Menunggu Proses Admin</strong>
              <div>Nominal dana yang akan dikembalikan: <strong>{{ rupiah(ord.nominal_refund) }}</strong></div>
            </div>
          </div>

          <div v-else-if="ord.status_refund === 'selesai_refund'" class="refund-banner done">
            <CheckCircle2 :size="15" />
            <div>
              <strong>Status Pengembalian Dana: Dana Telah Dikembalikan ({{ rupiah(ord.nominal_refund) }})</strong>
              <div v-if="ord.catatan_refund">Catatan Admin: {{ ord.catatan_refund }}</div>
            </div>
          </div>

          <div v-else class="refund-none">
            Tidak ada dana pembayaran terverifikasi yang perlu dikembalikan.
          </div>
        </div>

        <div class="actions">
          <button
            v-if="canCancel(ord)"
            class="btn-danger-outline"
            @click="openCancelModal(ord)"
          >
            <XCircle :size="15" /> Batalkan Pesanan
          </button>

          <button
            v-if="ord.penawaran"
            class="btn-doc"
            @click="downloadPdfFile(`/pdf/penawaran/${ord.penawaran.id_penawaran}`, `${ord.penawaran.no_dokumen}.pdf`)"
          >
            <FileDown :size="15" /> Unduh Penawaran ({{ ord.penawaran.no_dokumen }})
          </button>
        </div>
      </article>
    </div>

    <!-- Modal Konfirmasi Pembatalan Pesanan -->
    <div v-if="cancelTarget" class="modal-backdrop" @click.self="cancelTarget = null">
      <div class="modal-box">
        <h3>Batalkan Pesanan {{ cancelTarget.no_pesanan }}?</h3>
        <p class="modal-desc">
          Pesanan dapat dibatalkan selama armada belum mengirim barang ke lokasi proyek. Jika Anda sudah melakukan pembayaran yang terverifikasi, Admin akan memproses pengembalian dana (<em>refund</em>).
        </p>
        <label class="lbl">Alasan Pembatalan <span style="color:#dc2626">*</span></label>
        <textarea
          v-model="cancelReason"
          rows="3"
          placeholder="Contoh: Perubahan jadwal proyek / salah memilih jumlah barang..."
          class="txt-area"
        ></textarea>
        <div v-if="cancelError" class="err-box"><AlertCircle :size="14" /> {{ cancelError }}</div>
        <div class="modal-foot">
          <button type="button" class="btn-doc" @click="cancelTarget = null">Tutup</button>
          <button type="button" class="btn-danger" :disabled="cancelBusy" @click="submitCancel">
            {{ cancelBusy ? 'Memproses...' : 'Ya, Batalkan Pesanan' }}
          </button>
        </div>
      </div>
    </div>
  </div>

  <!-- Tab 2: Jadwal Pengiriman & Penarikan -->
  <div v-else-if="route.path === '/store/schedules'">
    <div class="head">
      <h1><Truck :size="20" /> Jadwal Pengiriman & Pengambilan</h1>
      <p>Informasi jadwal armada dan unduh Surat Jalan resmi.</p>
    </div>

    <div v-if="!schedules.length" class="empty">Belum ada jadwal pengiriman untuk pesanan Anda.</div>
    <div v-else class="list">
      <article v-for="sch in schedules" :key="sch.id_jadwal" class="card">
        <div class="row-top">
          <div>
            <strong>{{ sch.jenis === 'pengiriman' ? 'Pengiriman ke Proyek' : 'Penarikan dari Proyek' }}</strong>
            <small>Pesanan {{ sch.pesanan?.no_pesanan }} · Tanggal: {{ sch.tgl_jadwal }}</small>
          </div>
          <span class="pill" :style="statusStyle(sch.status)">{{ sch.status }}</span>
        </div>
        <p class="note">Petugas Lapangan (Mandor): <strong>{{ sch.mandor?.nama || '-' }}</strong></p>
        <div v-if="sch.surat_jalan && ['terjadwal', 'selesai'].includes(sch.status)" class="actions">
          <button
            class="btn-doc"
            @click="downloadPdfFile(`/pdf/surat-jalan/${sch.surat_jalan.id_surat_jalan}`, `${sch.surat_jalan.no_dokumen}.pdf`)"
          >
            <FileDown :size="15" /> Unduh Surat Jalan ({{ sch.surat_jalan.no_dokumen }})
          </button>
        </div>
      </article>
    </div>
  </div>

  <!-- Tab 3: Profil Pelanggan -->
  <div v-else>
    <div class="head">
      <h1><User :size="20" /> Profil Pelanggan & Daftar Proyek</h1>
      <p>Informasi akun dan daftar lokasi proyek Anda.</p>
    </div>

    <div class="card" style="margin-bottom:16px">
      <p><strong>Nama:</strong> {{ auth.user?.name }}</p>
      <p><strong>Email:</strong> {{ auth.user?.email }}</p>
      <p><strong>Perusahaan:</strong> {{ auth.user?.pelanggan?.perusahaan || '-' }}</p>
      <p><strong>Telepon:</strong> {{ auth.user?.phone || '-' }}</p>
    </div>

    <div class="card">
      <h3 style="margin-top:0">Lokasi Proyek Terdaftar ({{ projects.length }})</h3>
      <ul class="items-ul">
        <li v-for="p in projects" :key="p.id_proyek">
          <strong>{{ p.nama_proyek }}</strong> — {{ p.alamat_proyek }}
        </li>
      </ul>
    </div>
  </div>
</template>

<style scoped>
.head { margin-bottom: 18px; }
.head h1 { display: flex; align-items: center; gap: 8px; font-size: 1.4rem; margin: 0 0 6px; }
.head p { color: #64748b; font-size: 14px; margin: 0; }
.notice-ok { display: flex; align-items: center; gap: 8px; background: #dcfce7; color: #166534; border: 1px solid #86efac; padding: 10px 14px; border-radius: 10px; font-size: 13px; font-weight: 600; margin-bottom: 14px; }
.empty { background: #fff; padding: 36px; text-align: center; border-radius: 14px; border: 1px solid #e2e8f0; color: #64748b; }
.list { display: flex; flex-direction: column; gap: 14px; }
.card { background: #fff; border: 1px solid #e2e8f0; border-radius: 14px; padding: 18px; }
.row-top { display: flex; justify-content: space-between; align-items: flex-start; gap: 12px; margin-bottom: 10px; }
.row-top strong { display: block; font-size: 15px; }
.row-top small { color: #64748b; font-size: 13px; }
.pill { padding: 4px 12px; border-radius: 999px; font-size: 12px; font-weight: 700; text-transform: capitalize; }
.items-ul { margin: 8px 0 12px; padding-left: 18px; font-size: 13px; color: #334155; }
.note { font-size: 13px; color: #475569; margin: 6px 0 12px; }
.cancel-box { background: #fff1f2; border: 1px solid #fecdd3; border-radius: 10px; padding: 12px; margin: 10px 0 12px; font-size: 13px; color: #881337; }
.cancel-title { display: flex; align-items: center; gap: 6px; font-weight: 700; margin-bottom: 4px; }
.cancel-reason { margin: 0 0 8px; color: #4c0519; }
.refund-banner { display: flex; align-items: flex-start; gap: 8px; padding: 9px 11px; border-radius: 8px; font-size: 12px; }
.refund-banner.pending { background: #fef3c7; color: #92400e; border: 1px solid #fcd34d; }
.refund-banner.done { background: #dcfce7; color: #166534; border: 1px solid #86efac; }
.refund-none { font-size: 12px; color: #64748b; }
.actions { display: flex; flex-wrap: wrap; justify-content: flex-end; gap: 8px; }
.btn-doc { display: inline-flex; align-items: center; gap: 6px; padding: 8px 14px; border-radius: 9px; border: 1px solid #cbd5e1; background: #fff; font-size: 13px; font-weight: 600; cursor: pointer; }
.btn-danger-outline { display: inline-flex; align-items: center; gap: 6px; padding: 8px 14px; border-radius: 9px; border: 1px solid #fca5a5; background: #fff; color: #dc2626; font-size: 13px; font-weight: 600; cursor: pointer; }
.btn-danger { display: inline-flex; align-items: center; gap: 6px; padding: 8px 16px; border-radius: 9px; border: none; background: #dc2626; color: #fff; font-size: 13px; font-weight: 600; cursor: pointer; }
.modal-backdrop { position: fixed; inset: 0; background: rgba(15,23,42,.55); display: grid; place-items: center; padding: 16px; z-index: 60; }
.modal-box { width: 100%; max-width: 440px; background: #fff; border-radius: 16px; padding: 20px; }
.modal-box h3 { margin: 0 0 6px; font-size: 17px; }
.modal-desc { margin: 0 0 12px; font-size: 13px; color: #475569; line-height: 1.45; }
.lbl { display: block; font-size: 12px; font-weight: 700; margin-bottom: 6px; }
.txt-area { width: 100%; padding: 9px 11px; border: 1px solid #cbd5e1; border-radius: 9px; font-size: 13px; font-family: inherit; box-sizing: border-box; }
.err-box { display: flex; align-items: center; gap: 6px; background: #fee2e2; color: #991b1b; padding: 8px 10px; border-radius: 8px; font-size: 12px; margin-top: 8px; }
.modal-foot { display: flex; justify-content: flex-end; gap: 8px; margin-top: 14px; }
</style>
