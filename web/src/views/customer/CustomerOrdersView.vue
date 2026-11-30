<script setup>
import { onMounted, ref } from 'vue'
import { useRoute } from 'vue-router'
import { FileDown, Package, Truck, User } from 'lucide-vue-next'
import { masterApi, orderApi, scheduleApi } from '../../services/resources'
import { downloadPdfFile } from '../../services/api'
import { useAuthStore } from '../../stores/auth'

const route = useRoute()
const auth = useAuthStore()

const orders = ref([])
const schedules = ref([])
const projects = ref([])

onMounted(async () => {
  const [resOrd, resSch, resProj] = await Promise.all([
    orderApi.list(),
    scheduleApi.list(),
    masterApi.proyek(),
  ])
  if (resOrd.ok) orders.value = resOrd.data.data || []
  if (resSch.ok) schedules.value = resSch.data.data || []
  if (resProj.ok) projects.value = resProj.data.data || []
})

function statusLabel(st) {
  const map = {
    menunggu_pembayaran: 'Menunggu Pembayaran',
    menunggu_verifikasi_bayar: 'Menunggu Verifikasi Bayar',
    diproses: 'Diproses / Siap Kirim',
    dikirim: 'Sedang Dikirim',
    aktif_disewa: 'Sedang Disewa',
    selesai: 'Selesai',
  }
  return map[st] || st
}
</script>

<template>
  <!-- Tab 1: Pesanan & Dokumen Penawaran -->
  <div v-if="route.path === '/store/orders'">
    <div class="head">
      <h1><Package :size="20" /> Riwayat Pesanan & Dokumen</h1>
      <p>Pantau status penyewaan dan unduh dokumen Penawaran resmi.</p>
    </div>

    <div v-if="!orders.length" class="empty">Belum ada pesanan sewa.</div>
    <div v-else class="list">
      <article v-for="ord in orders" :key="ord.id_pesanan" class="card">
        <div class="row-top">
          <div>
            <strong>{{ ord.no_pesanan }}</strong>
            <small>{{ ord.proyek?.nama_proyek }} · {{ ord.tgl_mulai_sewa }} s/d {{ ord.tgl_selesai_sewa }}</small>
          </div>
          <span class="pill">{{ statusLabel(ord.status) }}</span>
        </div>

        <ul class="items-ul">
          <li v-for="d in ord.detail_pesanan" :key="d.id_detail">
            {{ d.barang?.nama_barang }} — <strong>{{ d.jumlah }} unit</strong>
          </li>
        </ul>

        <div class="actions">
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
          <span class="pill">{{ sch.status }}</span>
        </div>
        <p class="note">Petugas Lapangan (Mandor): <strong>{{ sch.mandor?.nama || '-' }}</strong></p>
        <div v-if="sch.surat_jalan" class="actions">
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
.empty { background: #fff; padding: 36px; text-align: center; border-radius: 14px; border: 1px solid #e2e8f0; color: #64748b; }
.list { display: flex; flex-direction: column; gap: 14px; }
.card { background: #fff; border: 1px solid #e2e8f0; border-radius: 14px; padding: 18px; }
.row-top { display: flex; justify-content: space-between; align-items: flex-start; gap: 12px; margin-bottom: 10px; }
.row-top strong { display: block; font-size: 15px; }
.row-top small { color: #64748b; font-size: 13px; }
.pill { background: #eff6ff; color: #1d4ed8; padding: 4px 12px; border-radius: 999px; font-size: 12px; font-weight: 700; text-transform: capitalize; }
.items-ul { margin: 8px 0 12px; padding-left: 18px; font-size: 13px; color: #334155; }
.note { font-size: 13px; color: #475569; margin: 6px 0 12px; }
.actions { display: flex; justify-content: flex-end; }
.btn-doc { display: inline-flex; align-items: center; gap: 6px; padding: 8px 14px; border-radius: 9px; border: 1px solid #cbd5e1; background: #fff; font-size: 13px; font-weight: 600; cursor: pointer; }
</style>
