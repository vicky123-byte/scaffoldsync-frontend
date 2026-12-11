<script setup>
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import { Search, ShoppingCart, Plus, Minus, Trash2, Calendar, MapPin, CheckCircle2, ImageOff } from 'lucide-vue-next'
import { barangApi, masterApi, orderApi } from '../../services/resources'
import { useAuthStore } from '../../stores/auth'

const router = useRouter()
const auth = useAuthStore()

const items = ref([])
const projects = ref([])
const loading = ref(true)
const category = ref('semua')
const search = ref('')
const cart = ref([])
const showNewProject = ref(false)
const busy = ref(false)
const error = ref('')

const checkout = reactive({
  id_proyek: '',
  tgl_mulai_sewa: new Date(Date.now() + 86400000).toISOString().slice(0, 10),
  tgl_selesai_sewa: new Date(Date.now() + 86400000 * 7).toISOString().slice(0, 10),
})

const newProject = reactive({
  nama_proyek: '',
  alamat_proyek: '',
})

async function refreshStockByDate() {
  if (!checkout.tgl_mulai_sewa || !checkout.tgl_selesai_sewa) return
  if (checkout.tgl_selesai_sewa < checkout.tgl_mulai_sewa) checkout.tgl_selesai_sewa = checkout.tgl_mulai_sewa
  const res = await barangApi.list({ tgl_mulai_sewa: checkout.tgl_mulai_sewa, tgl_selesai_sewa: checkout.tgl_selesai_sewa })
  if (res.ok) {
    items.value = res.data.data || []
    cart.value = cart.value.map((c) => {
      const f = items.value.find((i) => i.id_barang === c.id_barang)
      const maxS = f ? Number(f.stok_tersedia) : 0
      return { ...c, stok_tersedia: maxS, qty: Math.min(c.qty, maxS) }
    }).filter((c) => c.qty > 0)
  }
}
watch(() => [checkout.tgl_mulai_sewa, checkout.tgl_selesai_sewa], refreshStockByDate)
async function loadData() {
  loading.value = true
  const [resItems, resProj] = await Promise.all([barangApi.list({ tgl_mulai_sewa: checkout.tgl_mulai_sewa, tgl_selesai_sewa: checkout.tgl_selesai_sewa }), masterApi.proyek()])
  if (resItems.ok) items.value = resItems.data.data || []
  if (resProj.ok) {
    projects.value = resProj.data.data || []
    if (projects.value.length && !checkout.id_proyek) {
      checkout.id_proyek = projects.value[0].id_proyek
    }
  }
  loading.value = false
}

onMounted(loadData)

const filtered = computed(() =>
  items.value.filter((item) => {
    const matchCat = category.value === 'semua' || item.kategori === category.value
    const matchText = `${item.nama_barang} ${item.kode_barang}`.toLowerCase().includes(search.value.toLowerCase())
    return matchCat && matchText
  })
)

const durationDays = computed(() => {
  const start = new Date(checkout.tgl_mulai_sewa)
  const end = new Date(checkout.tgl_selesai_sewa)
  const diff = Math.floor((end - start) / 86400000) + 1
  return diff > 0 ? diff : 1
})

const grandTotal = computed(() =>
  cart.value.reduce((sum, c) => sum + Number(c.harga_sewa_per_hari) * c.qty * durationDays.value, 0)
)

function rupiah(val) {
  return 'Rp' + Number(val || 0).toLocaleString('id-ID')
}

function addToCart(item) {
  const found = cart.value.find((c) => c.id_barang === item.id_barang)
  if (found) {
    if (found.qty < item.stok_tersedia) found.qty += 1
  } else {
    cart.value.push({ ...item, qty: 1 })
  }
}

function updateQty(id, delta) {
  const idx = cart.value.findIndex((c) => c.id_barang === id)
  if (idx === -1) return
  const next = cart.value[idx].qty + delta
  if (next <= 0) cart.value.splice(idx, 1)
  else if (next <= cart.value[idx].stok_tersedia) cart.value[idx].qty = next
}

async function saveProject() {
  if (!newProject.nama_proyek || !newProject.alamat_proyek) return
  const res = await masterApi.createProyek(newProject)
  if (res.ok) {
    projects.value.unshift(res.data.data)
    checkout.id_proyek = res.data.data.id_proyek
    newProject.nama_proyek = ''
    newProject.alamat_proyek = ''
    showNewProject.value = false
  }
}

async function submitOrder() {
  error.value = ''
  if (!cart.value.length) {
    error.value = 'Keranjang sewa masih kosong.'
    return
  }
  if (!checkout.id_proyek) {
    error.value = 'Pilih atau tambahkan lokasi proyek terlebih dahulu.'
    return
  }

  let idPelanggan = auth.user?.pelanggan?.id_pelanggan
  if (!idPelanggan) {
    const resPel = await masterApi.pelanggan()
    idPelanggan = resPel.data?.data?.[0]?.id_pelanggan
  }

  busy.value = true
  const res = await orderApi.create({
    id_pelanggan: idPelanggan,
    id_proyek: checkout.id_proyek,
    tgl_mulai_sewa: checkout.tgl_mulai_sewa,
    tgl_selesai_sewa: checkout.tgl_selesai_sewa,
    items: cart.value.map((c) => ({ id_barang: c.id_barang, jumlah: c.qty })),
  })
  busy.value = false

  if (!res.ok) {
    error.value = res.message
    return
  }

  cart.value = []
  router.push('/store/invoices')
}
</script>

<template>
  <div class="catalog-layout">
    <section class="catalog-main">
      <div class="top-bar">
        <div>
          <h1>Katalog Peralatan Scaffolding</h1>
          <p>Pilih unit yang dibutuhkan untuk proyek Anda, lalu atur durasi sewa di panel kanan.</p>
        </div>
        <div class="filters">
          <div class="search-input">
            <Search :size="16" />
            <input v-model="search" type="text" placeholder="Cari barang..." />
          </div>
          <div class="pills">
            <button
              v-for="cat in ['semua', 'scaffolding', 'jackbase', 'clamp']"
              :key="cat"
              :class="{ active: category === cat }"
              @click="category = cat"
            >
              {{ cat === 'semua' ? 'Semua' : cat.charAt(0).toUpperCase() + cat.slice(1) }}
            </button>
          </div>
        </div>
      </div>

      <div v-if="loading" class="box-empty">Memuat katalog...</div>
      <div v-else class="grid-products">
        <article v-for="item in filtered" :key="item.id_barang" class="card-item">
          <div class="thumb">
            <img v-if="item.gambar_url" :src="item.gambar_url" :alt="item.nama_barang" />
            <div v-else class="no-photo-placeholder">
              <ImageOff :size="26" />
              <span>Belum ada foto</span>
            </div>
            <span class="tag">{{ item.kategori }}</span>
          </div>
          <div class="info">
            <small>{{ item.kode_barang }}</small>
            <h3>{{ item.nama_barang }}</h3>
            <div class="meta">
              <strong>{{ rupiah(item.harga_sewa_per_hari) }}<span>/hari</span></strong>
              <span class="stok" :class="{ empty: item.stok_tersedia <= 0 }">
                Stok: {{ item.stok_tersedia }}
              </span>
            </div>
            <button
              class="btn-add"
              :disabled="item.stok_tersedia <= 0 || (cart.find(c => c.id_barang === item.id_barang)?.qty || 0) >= item.stok_tersedia"
              @click="addToCart(item)"
            >
              <Plus :size="16" /> Tambah ke Keranjang
            </button>
          </div>
        </article>
      </div>
    </section>

    <aside class="cart-sidebar">
      <div class="cart-card">
        <div class="cart-head">
          <h2><ShoppingCart :size="18" /> Keranjang Sewa</h2>
          <span class="badge-count">{{ cart.length }} item</span>
        </div>

        <div style="background:#eff6ff;border:1px solid #bfdbfe;border-radius:10px;padding:10px;margin-bottom:12px;display:grid;grid-template-columns:1fr 1fr;gap:8px">
<div><label style="font-size:11px;font-weight:700;color:#1e40af;display:block;margin-bottom:3px">1. Mulai Sewa</label><input v-model="checkout.tgl_mulai_sewa" type="date" style="width:100%;padding:6px;border:1px solid #93c5fd;border-radius:6px;font-size:12px;background:#fff" /></div>
<div><label style="font-size:11px;font-weight:700;color:#1e40af;display:block;margin-bottom:3px">2. Selesai Sewa</label><input v-model="checkout.tgl_selesai_sewa" type="date" style="width:100%;padding:6px;border:1px solid #93c5fd;border-radius:6px;font-size:12px;background:#fff" /></div>
</div><div v-if="!cart.length" class="cart-empty">
          Belum ada barang dipilih. Klik "Tambah ke Keranjang" pada katalog.
        </div>

        <div v-else class="cart-list">
          <div v-for="c in cart" :key="c.id_barang" class="cart-row">
            <div class="cart-info">
              <strong>{{ c.nama_barang }}</strong>
              <small>{{ rupiah(c.harga_sewa_per_hari) }}/hari</small>
            </div>
            <div class="qty-ctrl">
              <button @click="updateQty(c.id_barang, -1)"><Minus :size="13" /></button>
              <span>{{ c.qty }}</span>
              <button :disabled="c.qty >= c.stok_tersedia" @click="updateQty(c.id_barang, 1)"><Plus :size="13" /></button>
              <button class="del" @click="updateQty(c.id_barang, -c.qty)"><Trash2 :size="13" /></button>
            </div>
          </div>
        </div>

        <div class="checkout-fields">
          <label><MapPin :size="14" /> Lokasi Proyek</label>
          <select v-model="checkout.id_proyek">
            <option value="" disabled>-- Pilih Proyek --</option>
            <option v-for="p in projects" :key="p.id_proyek" :value="p.id_proyek">
              {{ p.nama_proyek }}
            </option>
          </select>
          <button type="button" class="link-add-proj" @click="showNewProject = !showNewProject">
            + Tambah Alamat Proyek Baru
          </button>

          <div v-if="showNewProject" class="new-proj-box">
            <input v-model="newProject.nama_proyek" placeholder="Nama Proyek (misal: Ruko Solo Baru)" />
            <input v-model="newProject.alamat_proyek" placeholder="Alamat lengkap pengiriman" />
            <button type="button" class="btn-save-proj" @click="saveProject">Simpan Proyek</button>
          </div>

          
        </div>

        <div class="summary-box">
          <div><span>Durasi Sewa</span><strong>{{ durationDays }} Hari</strong></div>
          <div class="total-line"><span>Estimasi Tagihan</span><strong>{{ rupiah(grandTotal) }}</strong></div>
        </div>

        <div v-if="error" class="err-box">{{ error }}</div>

        <button class="btn-checkout" :disabled="busy || !cart.length" @click="submitOrder">
          <CheckCircle2 :size="17" /> {{ busy ? 'Memproses Pesanan...' : 'Buat Pesanan & Lanjut Bayar' }}
        </button>
      </div>
    </aside>
  </div>
</template>

<style scoped>
.catalog-layout { display: grid; grid-template-columns: 1fr 360px; gap: 24px; align-items: start; }
.top-bar { margin-bottom: 20px; }
.top-bar h1 { font-size: 1.45rem; margin: 0 0 6px; }
.top-bar p { color: #64748b; font-size: 14px; margin: 0 0 14px; }
.filters { display: flex; flex-wrap: wrap; gap: 10px; align-items: center; }
.search-input { display: flex; align-items: center; gap: 8px; background: #fff; border: 1px solid #cbd5e1; border-radius: 10px; padding: 0 12px; height: 38px; }
.search-input input { border: none; outline: none; font-size: 13px; }
.pills { display: flex; flex-wrap: wrap; gap: 6px; }
.pills button { padding: 7px 13px; border-radius: 999px; border: 1px solid #cbd5e1; background: #fff; font-size: 12px; font-weight: 600; cursor: pointer; }
.pills button.active { background: #1d4ed8; color: #fff; border-color: #1d4ed8; }

.grid-products { display: grid; grid-template-columns: repeat(auto-fill, minmax(220px, 1fr)); gap: 16px; }
.card-item { background: #fff; border: 1px solid #e2e8f0; border-radius: 14px; overflow: hidden; display: flex; flex-direction: column; }
.thumb { position: relative; height: 150px; background: #f1f5f9; display: grid; place-items: center; padding: 12px; }
.thumb img { max-height: 120px; max-width: 100%; object-fit: contain; }
.tag { position: absolute; top: 8px; left: 8px; background: #fff; padding: 3px 9px; border-radius: 999px; font-size: 10px; font-weight: 700; text-transform: uppercase; }
.info { padding: 14px; display: flex; flex-direction: column; flex: 1; }
.info small { color: #64748b; font-size: 11px; }
.info h3 { font-size: 14px; margin: 4px 0 10px; flex: 1; }
.meta { display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px; }
.meta strong { color: #1d4ed8; font-size: 14px; }
.meta strong span { font-size: 11px; color: #64748b; font-weight: 400; }
.stok { font-size: 11px; font-weight: 600; color: #166534; background: #dcfce7; padding: 2px 8px; border-radius: 999px; }
.stok.empty { color: #991b1b; background: #fee2e2; }
.btn-add { display: flex; align-items: center; justify-content: center; gap: 6px; padding: 9px; border-radius: 9px; border: none; background: #0f172a; color: #fff; font-size: 13px; font-weight: 600; cursor: pointer; }
.btn-add:disabled { background: #cbd5e1; cursor: not-allowed; }

.cart-card { position: sticky; top: 82px; background: #fff; border: 1px solid #e2e8f0; border-radius: 16px; padding: 18px; }
.cart-head { display: flex; justify-content: space-between; align-items: center; border-bottom: 1px solid #f1f5f9; padding-bottom: 12px; margin-bottom: 14px; }
.cart-head h2 { font-size: 16px; display: flex; align-items: center; gap: 8px; margin: 0; }
.badge-count { background: #eff6ff; color: #1d4ed8; font-size: 12px; font-weight: 700; padding: 3px 10px; border-radius: 999px; }
.cart-empty { font-size: 13px; color: #64748b; text-align: center; padding: 20px 8px; }
.cart-list { display: flex; flex-direction: column; gap: 10px; max-height: 220px; overflow-y: auto; margin-bottom: 14px; }
.cart-row { display: flex; justify-content: space-between; align-items: center; gap: 8px; padding-bottom: 8px; border-bottom: 1px solid #f8fafc; }
.cart-info strong { display: block; font-size: 13px; }
.cart-info small { color: #64748b; font-size: 11px; }
.qty-ctrl { display: flex; align-items: center; gap: 6px; }
.qty-ctrl button { width: 24px; height: 24px; border-radius: 6px; border: 1px solid #cbd5e1; background: #fff; display: grid; place-items: center; cursor: pointer; }
.qty-ctrl button.del { color: #dc2626; border-color: #fecaca; }
.qty-ctrl span { font-size: 13px; font-weight: 700; min-width: 18px; text-align: center; }

.checkout-fields { display: flex; flex-direction: column; gap: 8px; border-top: 1px solid #f1f5f9; padding-top: 12px; }
.checkout-fields label { font-size: 12px; font-weight: 600; color: #334155; display: flex; align-items: center; gap: 5px; }
.checkout-fields select, .checkout-fields input { width: 100%; padding: 8px 10px; border: 1px solid #cbd5e1; border-radius: 8px; font-size: 13px; }
.link-add-proj { background: none; border: none; color: #1d4ed8; font-size: 12px; font-weight: 600; text-align: left; cursor: pointer; padding: 0; }
.new-proj-box { background: #f8fafc; padding: 10px; border-radius: 10px; display: flex; flex-direction: column; gap: 6px; }
.btn-save-proj { padding: 7px; border-radius: 8px; border: none; background: #1d4ed8; color: #fff; font-size: 12px; font-weight: 600; cursor: pointer; }
.date-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-top: 4px; }

.summary-box { margin: 14px 0; padding: 12px; background: #f8fafc; border-radius: 10px; display: flex; flex-direction: column; gap: 6px; font-size: 13px; }
.summary-box div { display: flex; justify-content: space-between; }
.total-line strong { color: #1d4ed8; font-size: 15px; }
.err-box { background: #fee2e2; color: #991b1b; padding: 8px 10px; border-radius: 8px; font-size: 12px; margin-bottom: 10px; }
.btn-checkout { width: 100%; display: flex; align-items: center; justify-content: center; gap: 8px; padding: 11px; border-radius: 10px; border: none; background: #1d4ed8; color: #fff; font-weight: 700; cursor: pointer; }
.btn-checkout:disabled { background: #94a3b8; cursor: not-allowed; }
.box-empty { background: #fff; padding: 36px; text-align: center; border-radius: 12px; color: #64748b; }
.no-photo-placeholder { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 6px; color: #94a3b8; font-size: 12px; font-weight: 500; }

@media (max-width: 960px) {
  .catalog-layout { grid-template-columns: 1fr; }
  .cart-card { position: static; }
}
</style>
