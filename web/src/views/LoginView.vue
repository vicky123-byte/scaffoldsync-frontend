<script setup>
// 1. IMPORT LIBRARY, STORE, & KOMPONEN PENDUKUNG
// ref() dari Vue: membuat variabel reaktif (kalau nilainya berubah, layar otomatis ikut update)
import { ref } from 'vue'
// useRouter() untuk pindah halaman lewat kode; useRoute() untuk baca parameter URL; RouterLink untuk tag link
import { useRouter, useRoute, RouterLink } from 'vue-router'
// Ikon-ikon antarmuka dari library lucide-vue-next
import { ArrowRight, Mail, LockKeyhole, Eye, EyeOff } from 'lucide-vue-next'
// Mengambil Pinia Store 'auth' (pusat fungsi login & penyimpanan sesi/token)
import { useAuthStore } from '../stores/auth'
// Mengambil komponen logo & komponen CAPTCHA agar bisa dipakai di dalam <template>
import BrandLogo from '../components/BrandLogo.vue'
import CaptchaWidget from '../components/CaptchaWidget.vue'

// Inisialisasi router, informasi URL aktif, dan gudang sesi auth
const router = useRouter()
const route = useRoute()
const auth = useAuthStore()

// 2. DEKLARASI STATE / VARIABEL REAKTIF (PENAMPUNG DATA FORM)
const email = ref('')               // Menampung ketikan email user
const password = ref('')            // Menampung ketikan password user
const showPassword = ref(false)     // Penanda toggle ikon mata (false = titik-titik, true = teks terlihat)

// Menampung token & jawaban CAPTCHA yang dikirim oleh komponen <CaptchaWidget>
const captchaPayload = ref({ captcha_token: '', captcha_answer: '' })
// Referensi untuk mengakses fungsi di dalam <CaptchaWidget> (seperti fungsi reload())
const captchaRef = ref(null)

const error = ref('')               // Menampung teks pesan error merah jika login gagal
const busy = ref(false)             // Penanda loading (true = tombol disabled & tulisan jadi 'Memeriksa...')

// 3. FUNGSI UTAMA SAAT FORM DISUBMIT (@submit.prevent="submit")
// Handler saat tombol 'Masuk' diklik: validasi CAPTCHA -> kirim ke auth.login() -> pindah ke katalog
async function submit() {
  // Bersihkan pesan error lama setiap kali tombol Masuk ditekan ulang
  error.value = ''

  // Validasi awal di sisi klien: pastikan token CAPTCHA sudah terisi sebelum kirim ke server
  if (!captchaPayload.value.captcha_token) {
    error.value = 'Selesaikan verifikasi CAPTCHA terlebih dahulu.'
    return
  }

  // Aktifkan status loading agar user tidak klik tombol berkali-kali (double submit)
  busy.value = true

  // Panggil fungsi login() di src/stores/auth.js (yang memanggil POST /api/login lewat Axios)
  const result = await auth.login({
    email: email.value,
    password: password.value,
    portal: 'customer',             // Penanda pintu masuk: backend akan menolak jika akun internal (admin/pemilik) login di sini
    ...captchaPayload.value,        // Menyebarkan isi captcha_token dan captcha_answer ke dalam payload
  })

  // Matikan status loading setelah server membalas
  busy.value = false

  // Jika backend menolak (misal sandi salah, CAPTCHA salah, atau bukan role pelanggan)
  if (!result.ok) {
    error.value = result.message    // Tampilkan pesan error dari Laravel ke kotak merah di layar
    captchaRef.value?.reload()      // Paksa komponen CaptchaWidget memuat soal baru agar tidak di-brute force
    return
  }

  // Jika berhasil: pindah ke halaman tujuan awal (jika ada query ?redirect=...) atau default ke '/store/catalog'
  router.push(route.query.redirect?.toString() || '/store/catalog')
}
</script>

<template>
  <main class="auth-page">
    <!-- PANEL KIRI: Ilustrasi visual & informasi Portal Pelanggan -->
    <section class="auth-visual">
      <div class="auth-visual-brand"><BrandLogo /></div>
      <div class="visual-copy">
        <div class="eyebrow light-eyebrow"><span></span> PORTAL PELANGGAN</div>
        <h1>Ajukan sewa scaffolding<br/>lebih <em>praktis.</em></h1>
        <p>Masuk ke akun pelanggan untuk memilih perlengkapan proyek, memantau jadwal pengiriman, dan menyelesaikan pembayaran invoice.</p>
      </div>
      <div class="visual-orbit orbit-one"></div>
      <div class="visual-grid"></div>
    </section>

    <!-- PANEL KANAN: Kartu Form Login -->
    <section class="auth-panel">
      <div class="auth-card">
        <div class="auth-mobile-brand"><BrandLogo /></div>
        <div class="auth-kicker">MASUK PELANGGAN</div>
        <h2>Masuk ke akun Anda</h2>
        <p class="auth-subtitle">Gunakan email dan kata sandi pelanggan yang telah terdaftar.</p>

        <!-- @submit.prevent: cegah browser reload halaman saat form dikirim, lalu jalankan fungsi submit() -->
        <form @submit.prevent="submit" autocomplete="off">
          <!-- Input Email: v-model menghubungkan isi kotak input langsung ke variabel 'email' -->
          <label class="field-label">Alamat email</label>
          <div class="input-wrap">
            <Mail :size="18" />
            <input v-model="email" type="email" required placeholder="nama@perusahaan.com" />
          </div>

          <!-- Input Password: :type berubah dinamis antara 'text' dan 'password' sesuai nilai showPassword -->
          <label class="field-label field-label-spaced">Kata sandi</label>
          <div class="input-wrap">
            <LockKeyhole :size="18" />
            <input v-model="password" :type="showPassword ? 'text' : 'password'" required placeholder="Masukkan kata sandi" />
            <!-- Tombol ikon mata untuk mengintip password (type="button" agar tidak men-submit form) -->
            <button type="button" class="reveal-button" @click="showPassword = !showPassword">
              <Eye v-if="!showPassword" :size="17" />
              <EyeOff v-else :size="17" />
            </button>
          </div>

          <!-- Komponen CAPTCHA: @update:payload menangkap data token & jawaban yang dikirim anak komponen -->
          <CaptchaWidget ref="captchaRef" @update:payload="captchaPayload = $event" />

          <!-- Navigasi bantuan: kembali ke beranda atau ke halaman reset password -->
          <div class="form-meta">
            <RouterLink to="/">← Kembali ke Beranda</RouterLink>
            <RouterLink to="/forgot-password">Lupa kata sandi?</RouterLink>
          </div>

          <!-- Kotak pesan error: hanya muncul di layar jika variabel 'error' ada isinya (v-if="error") -->
          <div v-if="error" class="form-error">{{ error }}</div>

          <!-- Tombol Submit: terkunci (:disabled="busy") dan teks berubah saat sedang memproses ke server -->
          <button class="button button-primary button-full" :disabled="busy">
            {{ busy ? 'Memeriksa...' : 'Masuk' }} <ArrowRight :size="17" />
          </button>
        </form>

        <!-- Link ke halaman pendaftaran pelanggan baru (/register) -->
        <p class="auth-footnote">
          Belum memiliki akun pelanggan? <RouterLink class="inline-link" to="/register">Daftar sekarang</RouterLink>.
        </p>
      </div>
    </section>
  </main>
</template>