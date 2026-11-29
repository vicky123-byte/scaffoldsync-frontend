<script setup>
import { computed } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import { useWorkspaceStore } from '../stores/workspace'
import {
  ArrowUpRight, ArrowRight, Package, Wallet, Truck,
  AlertTriangle, ClipboardList, Users, CheckCircle2,
} from 'lucide-vue-next'

const auth = useAuthStore()
const workspace = useWorkspaceStore()
const router = useRouter()

const role = computed(() => auth.role)
const recentOrders = computed(() => (workspace.data.orders || []).slice(0, 6))
const pendingPayments = computed(() =>
  (workspace.data.invoices || []).filter((inv) => inv.status === 'menunggu_verifikasi')
)

const stokTotal = computed(() => Number(workspace.dashboard.stok_inventaris?.total || 0))
const stokTersedia = computed(() => Number(workspace.dashboard.stok_inventaris?.tersedia || 0))
const stokDisewa = computed(() => Number(workspace.dashboard.stok_inventaris?.disewa || 0))
const stokRusak = computed(() => Number(workspace.dashboard.stok_inventaris?.rusak || 0))

const pct = (val) => (stokTotal.value > 0 ? Math.round((val / stokTotal.value) * 100) : 0)

const money = (v) =>
  new Intl.NumberFormat('id-ID', {
    style: 'currency',
    currency: 'IDR',
    maximumFractionDigits: 0,
  }).format(Number(v || 0))

function statusText(st) {
  const map = {
    menunggu_pembayaran: 'Menunggu Pembayaran',
    menunggu_verifikasi_bayar: 'Perlu Verifikasi Bayar',
    diproses: 'Diproses',
    dikirim: 'Dikirim',
    aktif_disewa: 'Sedang Disewa',
    selesai: 'Selesai',
  }
  return map[st] || st
}
</script>

<template>
  <div class="page-heading">
    <div>
      <div class="eyebrow">{{ role === 'pemilik' ? 'RINGKASAN EKSEKUTIF' : 'OPERASIONAL HARIAN' }}</div>
      <h1>{{ role === 'pemilik' ? 'Ringkasan Usaha ScaffoldSync' : 'Dashboard Operasional Admin' }}</h1>
      <p>
        {{
          role === 'pemilik'
            ? 'Pantau pendapatan sewa, piutang berjalan, tingkat penggunaan aset, dan status akun staf.'
            : 'Kelola verifikasi pembayaran pelanggan, penjadwalan pengiriman mandor, dan stok inventaris.'
        }}
      </p>
    </div>

    <div style="display:flex;gap:10px;flex-wrap:wrap">
      <button
        v-if="role === 'admin'"
        class="button button-primary"
        @click="router.push('/app/payments')"
      >
        <CheckCircle2 :size="17" />
        Verifikasi Pembayaran ({{ pendingPayments.length }})
      </button>
      <button
        v-else
        class="button button-primary"
        @click="router.push('/app/users')"
      >
        <Users :size="17" />
        Kelola Akun Staf
      </button>
    </div>
  </div>

  <!-- 4 Kartu Metrik Utama -->
  <div class="metrics-grid">
    <article class="metric-card">
      <div class="metric-top">
        <span>Total Pendapatan Lunas</span>
        <span class="metric-icon icon-green"><Wallet :size="19" /></span>
      </div>
      <strong>{{ money(workspace.dashboard.keuangan?.total_pendapatan) }}</strong>
      <div class="metric-foot warning">
        <AlertTriangle :size="14" /> Belum lunas: {{ money(workspace.dashboard.keuangan?.total_piutang_menunggak) }}
      </div>
    </article>

    <article class="metric-card">
      <div class="metric-top">
        <span>Stok Tersedia di Gudang</span>
        <span class="metric-icon icon-blue"><Package :size="19" /></span>
      </div>
      <strong>{{ stokTersedia.toLocaleString('id-ID') }} <small>unit</small></strong>
      <div class="metric-foot positive">
        <ArrowUpRight :size="14" /> Total keseluruhan {{ stokTotal.toLocaleString('id-ID') }} unit
      </div>
    </article>

    <article class="metric-card">
      <div class="metric-top">
        <span>Unit Sedang Disewa</span>
        <span class="metric-icon icon-orange"><Truck :size="19" /></span>
      </div>
      <strong>{{ stokDisewa.toLocaleString('id-ID') }} <small>unit</small></strong>
      <div class="metric-foot neutral">Unit rusak/perbaikan: {{ stokRusak }} unit</div>
    </article>

    <article class="metric-card">
      <div class="metric-top">
        <span>Pesanan Aktif</span>
        <span class="metric-icon icon-purple"><ClipboardList :size="19" /></span>
      </div>
      <strong>{{ workspace.dashboard.pesanan?.aktif || 0 }} <small>proyek</small></strong>
      <div class="metric-foot positive">
        <ArrowUpRight :size="14" /> Selesai: {{ workspace.dashboard.pesanan?.selesai || 0 }} pesanan
      </div>
    </article>
  </div>

  <!-- Komposisi Aset Gudang (Sangat membantu tampilan Owner & Admin) -->
  <section class="surface-card" style="padding:20px;margin-bottom:20px">
    <div class="section-head" style="margin-bottom:14px">
      <div>
        <h3>Komposisi Status Inventaris</h3>
        <p>Proporsi unit scaffolding berdasarkan kondisi saat ini.</p>
      </div>
      <button class="text-action" @click="router.push('/app/inventory')">
        Detail Inventaris <ArrowRight :size="14" />
      </button>
    </div>

    <div class="asset-bars">
      <div class="bar-item">
        <div class="bar-label">
          <span>Tersedia di Gudang</span>
          <strong>{{ stokTersedia }} unit ({{ pct(stokTersedia) }}%)</strong>
        </div>
        <div class="bar-track"><div class="bar-fill blue" :style="{ width: pct(stokTersedia) + '%' }"></div></div>
      </div>

      <div class="bar-item">
        <div class="bar-label">
          <span>Sedang Disewa Proyek</span>
          <strong>{{ stokDisewa }} unit ({{ pct(stokDisewa) }}%)</strong>
        </div>
        <div class="bar-track"><div class="bar-fill orange" :style="{ width: pct(stokDisewa) + '%' }"></div></div>
      </div>

      <div class="bar-item">
        <div class="bar-label">
          <span>Rusak / Dalam Perawatan</span>
          <strong>{{ stokRusak }} unit ({{ pct(stokRusak) }}%)</strong>
        </div>
        <div class="bar-track"><div class="bar-fill red" :style="{ width: pct(stokRusak) + '%' }"></div></div>
      </div>
    </div>
  </section>

  <!-- Tabel Pesanan Terbaru -->
  <section class="surface-card table-card">
    <div class="section-head">
      <div>
        <h3>Pesanan Sewa Terbaru</h3>
        <p>Klik lihat semua untuk memproses penjadwalan atau melihat dokumen.</p>
      </div>
      <button
        class="text-action"
        @click="router.push(role === 'pemilik' ? '/app/payments' : '/app/orders')"
      >
        Lihat semua <ArrowRight :size="14" />
      </button>
    </div>

    <div class="table-scroll">
      <table>
        <thead>
          <tr>
            <th>No. Pesanan</th>
            <th>Pelanggan</th>
            <th>Proyek</th>
            <th>Periode Sewa</th>
            <th>Total Sewa</th>
            <th>Status</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="row in recentOrders" :key="row.id_pesanan">
            <td class="id-cell">{{ row.no_pesanan }}</td>
            <td>{{ row.pelanggan?.perusahaan || row.pelanggan?.nama_pelanggan || '-' }}</td>
            <td>{{ row.proyek?.nama_proyek || '-' }}</td>
            <td>{{ row.tgl_mulai_sewa }} s.d. {{ row.tgl_selesai_sewa }}</td>
            <td>{{ row.penawaran ? money(row.penawaran.total) : '-' }}</td>
            <td><span class="status-pill">{{ statusText(row.status) }}</span></td>
          </tr>
          <tr v-if="!recentOrders.length">
            <td colspan="6" class="empty-cell">Belum ada data pesanan masuk.</td>
          </tr>
        </tbody>
      </table>
    </div>
  </section>
</template>

<style scoped>
.asset-bars { display: flex; flex-direction: column; gap: 14px; }
.bar-label { display: flex; justify-content: space-between; font-size: 13px; margin-bottom: 6px; color: #334155; }
.bar-track { height: 10px; background: #f1f5f9; border-radius: 999px; overflow: hidden; }
.bar-fill { height: 100%; border-radius: 999px; transition: width 0.3s ease; }
.bar-fill.blue { background: #1d4ed8; }
.bar-fill.orange { background: #f59e0b; }
.bar-fill.red { background: #dc2626; }
</style>
