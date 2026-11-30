<script setup>
import { computed, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { Search, ShieldCheck, Truck, PackageCheck, ArrowRight, ShoppingBag, ImageOff } from 'lucide-vue-next'
import BrandLogo from '../components/BrandLogo.vue'
import { publicApi } from '../services/resources'
import { useAuthStore } from '../stores/auth'

const router = useRouter()
const auth = useAuthStore()
const items = ref([])
const loading = ref(true)
const category = ref('semua')
const search = ref('')

onMounted(async () => {
  const res = await publicApi.catalog()
  if (res.ok) items.value = res.data.data || []
  loading.value = false
})

const filtered = computed(() =>
  items.value.filter((item) => {
    const matchCat = category.value === 'semua' || item.kategori === category.value
    const matchText = `${item.nama_barang} ${item.kode_barang}`.toLowerCase().includes(search.value.toLowerCase())
    return matchCat && matchText
  })
)

function rupiah(val) {
  return 'Rp' + Number(val || 0).toLocaleString('id-ID')
}

function handleOrderClick(item) {
  if (!auth.isAuthenticated) {
    router.push({ path: '/login', query: { redirect: '/store/catalog', item: item.id_barang } })
    return
  }
  if (auth.role === 'pelanggan') {
    router.push('/store/catalog')
  } else {
    router.push('/app/dashboard')
  }
}
</script>

<template>
  <div class="landing-root">
    <header class="landing-nav">
      <div class="nav-inner">
        <BrandLogo />
        <div class="nav-actions">
          <template v-if="auth.isAuthenticated">
            <button class="btn-primary" @click="router.push(auth.role === 'pelanggan' ? '/store/catalog' : '/app/dashboard')">
              Buka Portal <ArrowRight :size="16" />
            </button>
          </template>
          <template v-else>
            <router-link to="/login" class="btn-ghost">Masuk</router-link>
            <router-link to="/register" class="btn-primary">Daftar Pelanggan</router-link>
          </template>
        </div>
      </div>
    </header>

    <section class="hero-section">
      <div class="hero-inner">
        <span class="hero-badge">SEWA PERANCAH & PERALATAN KONSTRUKSI</span>
        <h1>Solusi Sewa Scaffolding Terstandar untuk Proyek Konstruksi Anda.</h1>
        <p>
          Cek ketersediaan stok secara langsung, ajukan kebutuhan proyek, dan pantau pengiriman lapangan dengan dokumen penawaran, surat jalan, serta invoice yang transparan.
        </p>
        <div class="hero-cta">
          <a href="#katalog" class="btn-primary">Lihat Katalog Sewa <ShoppingBag :size="17" /></a>
          <router-link to="/register" class="btn-outline">Buat Akun Proyek</router-link>
        </div>
        <div class="trust-row">
          <div><ShieldCheck :size="18" /> Material Terinspeksi</div>
          <div><Truck :size="18" /> Pengiriman Terjadwal</div>
          <div><PackageCheck :size="18" /> Stok Real-Time</div>
        </div>
      </div>
    </section>

    <section id="katalog" class="catalog-section">
      <div class="section-head">
        <div>
          <h2>Katalog Perlengkapan Scaffolding</h2>
          <p>Pilih unit yang dibutuhkan untuk proyek Anda. Masuk terlebih dahulu untuk mulai memesan.</p>
        </div>
        <div class="filter-bar">
          <div class="search-box">
            <Search :size="16" />
            <input v-model="search" type="text" placeholder="Cari nama atau kode barang..." />
          </div>
          <div class="cat-pills">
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

      <div v-if="loading" class="empty-state">Memuat katalog barang...</div>
      <div v-else-if="!filtered.length" class="empty-state">Barang tidak ditemukan.</div>
      <div v-else class="product-grid">
        <article v-for="item in filtered" :key="item.id_barang" class="product-card">
          <div class="product-thumb">
            <img v-if="item.gambar_url" :src="item.gambar_url" :alt="item.nama_barang" />
            <div v-else class="no-photo-placeholder">
              <ImageOff :size="28" />
              <span>Belum ada foto</span>
            </div>
            <span class="cat-tag">{{ item.kategori }}</span>
          </div>
          <div class="product-body">
            <small class="code-text">{{ item.kode_barang }}</small>
            <h3>{{ item.nama_barang }}</h3>
            <div class="price-row">
              <strong>{{ rupiah(item.harga_sewa_per_hari) }}<span>/hari</span></strong>
              <span class="stock-pill" :class="{ out: item.stok_tersedia <= 0 }">
                {{ item.stok_tersedia > 0 ? `Tersedia ${item.stok_tersedia}` : 'Stok Habis' }}
              </span>
            </div>
            <button
              class="btn-order"
              :disabled="item.stok_tersedia <= 0"
              @click="handleOrderClick(item)"
            >
              {{ item.stok_tersedia > 0 ? 'Sewa Sekarang' : 'Tidak Tersedia' }}
            </button>
          </div>
        </article>
      </div>
    </section>

    <footer class="landing-footer">
      <p>© 2026 ScaffoldSync · Layanan Penyewaan Scaffolding & Peralatan Konstruksi</p>
    </footer>
  </div>
</template>

<style scoped>
.landing-root { min-height: 100vh; background: #f8fafc; color: #0f172a; }
.landing-nav { position: sticky; top: 0; z-index: 30; background: rgba(255,255,255,.95); backdrop-filter: blur(8px); border-bottom: 1px solid #e2e8f0; }
.nav-inner { max-width: 1180px; margin: 0 auto; padding: 14px 20px; display: flex; align-items: center; justify-content: space-between; gap: 12px; }
.nav-actions { display: flex; align-items: center; gap: 10px; }
.btn-ghost { padding: 9px 16px; border-radius: 10px; font-weight: 600; color: #334155; text-decoration: none; }
.btn-primary { display: inline-flex; align-items: center; gap: 8px; padding: 10px 18px; border-radius: 10px; background: #1d4ed8; color: #fff; font-weight: 600; border: none; cursor: pointer; text-decoration: none; }
.btn-outline { display: inline-flex; align-items: center; padding: 10px 18px; border-radius: 10px; border: 1px solid #cbd5e1; background: #fff; color: #0f172a; font-weight: 600; text-decoration: none; }

.hero-section { background: linear-gradient(135deg, #0f294a 0%, #1e3a8a 100%); color: #fff; padding: 64px 20px; }
.hero-inner { max-width: 1180px; margin: 0 auto; }
.hero-badge { display: inline-block; padding: 6px 12px; border-radius: 999px; background: rgba(255,255,255,.14); font-size: 11px; font-weight: 700; letter-spacing: .08em; }
.hero-inner h1 { font-size: clamp(1.8rem, 3.6vw, 2.8rem); line-height: 1.2; max-width: 720px; margin: 16px 0; }
.hero-inner p { max-width: 620px; color: #cbd5e1; line-height: 1.6; margin-bottom: 24px; }
.hero-cta { display: flex; flex-wrap: wrap; gap: 12px; margin-bottom: 32px; }
.trust-row { display: flex; flex-wrap: wrap; gap: 20px; font-size: 13px; color: #e2e8f0; }
.trust-row div { display: flex; align-items: center; gap: 7px; }

.catalog-section { max-width: 1180px; margin: 0 auto; padding: 48px 20px; }
.section-head { display: flex; flex-wrap: wrap; justify-content: space-between; align-items: flex-end; gap: 16px; margin-bottom: 28px; }
.section-head h2 { font-size: 1.5rem; margin: 0 0 6px; }
.section-head p { color: #64748b; margin: 0; font-size: 14px; }
.filter-bar { display: flex; flex-wrap: wrap; gap: 10px; align-items: center; }
.search-box { display: flex; align-items: center; gap: 8px; background: #fff; border: 1px solid #cbd5e1; border-radius: 10px; padding: 0 12px; height: 40px; }
.search-box input { border: none; outline: none; font-size: 13px; width: 200px; }
.cat-pills { display: flex; flex-wrap: wrap; gap: 6px; }
.cat-pills button { padding: 8px 14px; border-radius: 999px; border: 1px solid #cbd5e1; background: #fff; font-size: 12px; font-weight: 600; cursor: pointer; }
.cat-pills button.active { background: #1d4ed8; color: #fff; border-color: #1d4ed8; }

.product-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(240px, 1fr)); gap: 18px; }
.product-card { background: #fff; border: 1px solid #e2e8f0; border-radius: 14px; overflow: hidden; display: flex; flex-direction: column; }
.product-thumb { position: relative; height: 170px; background: #f1f5f9; display: grid; place-items: center; padding: 14px; }
.product-thumb img { max-height: 135px; max-width: 100%; object-fit: contain; }
.cat-tag { position: absolute; top: 10px; left: 10px; background: #fff; padding: 4px 10px; border-radius: 999px; font-size: 11px; font-weight: 700; text-transform: uppercase; color: #334155; }
.product-body { padding: 16px; display: flex; flex-direction: column; flex: 1; }
.code-text { color: #64748b; font-size: 11px; }
.product-body h3 { font-size: 15px; margin: 4px 0 12px; line-height: 1.4; flex: 1; }
.price-row { display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px; gap: 8px; }
.price-row strong { color: #1d4ed8; font-size: 15px; }
.price-row strong span { font-size: 11px; color: #64748b; font-weight: 500; }
.stock-pill { font-size: 11px; font-weight: 600; background: #dcfce7; color: #166534; padding: 3px 8px; border-radius: 999px; }
.stock-pill.out { background: #fee2e2; color: #991b1b; }
.btn-order { width: 100%; padding: 10px; border-radius: 10px; border: none; background: #0f172a; color: #fff; font-weight: 600; cursor: pointer; }
.btn-order:disabled { background: #cbd5e1; cursor: not-allowed; }
.empty-state { text-align: center; padding: 48px; color: #64748b; background: #fff; border-radius: 12px; border: 1px solid #e2e8f0; }
.landing-footer { border-top: 1px solid #e2e8f0; padding: 24px 20px; text-align: center; color: #64748b; font-size: 13px; background: #fff; }
.no-photo-placeholder { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 6px; color: #94a3b8; font-size: 12px; font-weight: 500; }
</style>