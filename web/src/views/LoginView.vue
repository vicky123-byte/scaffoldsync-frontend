<script setup>
import { ref } from 'vue'
import { useRouter, useRoute, RouterLink } from 'vue-router'
import { ArrowRight, Mail, LockKeyhole, Eye, EyeOff } from 'lucide-vue-next'
import { useAuthStore } from '../stores/auth'
import BrandLogo from '../components/BrandLogo.vue'
import CaptchaWidget from '../components/CaptchaWidget.vue'

const router = useRouter()
const route = useRoute()
const auth = useAuthStore()

const email = ref('')
const password = ref('')
const showPassword = ref(false)
// =========================================================================
// [CAPTCHA-3 & OTP-3] PENGIRIMAN JAWABAN CAPTCHA & VERIFIKASI 6-DIGIT OTP
// Logika: Tahap autentikasi berlapis di sisi klien sebelum menyimpan sesi login.
// =========================================================================
const captchaPayload = ref({ captcha_token: '', captcha_answer: '' })
const captchaRef = ref(null)
const error = ref('')
const busy = ref(false)

async function submit() {
  error.value = ''
  if (!captchaPayload.value.captcha_token) {
    error.value = 'Selesaikan verifikasi CAPTCHA terlebih dahulu.'
    return
  }

  busy.value = true
  const result = await auth.login({
    email: email.value,
    password: password.value,
    portal: 'customer',
    ...captchaPayload.value,
  })
  busy.value = false

  if (!result.ok) {
    error.value = result.message
    captchaRef.value?.reload()
    return
  }

  router.push(route.query.redirect?.toString() || '/store/catalog')
}
</script>

<template>
  <main class="auth-page">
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

    <section class="auth-panel">
      <div class="auth-card">
        <div class="auth-mobile-brand"><BrandLogo /></div>
        <div class="auth-kicker">MASUK PELANGGAN</div>
        <h2>Masuk ke akun Anda</h2>
        <p class="auth-subtitle">Gunakan email dan kata sandi pelanggan yang telah terdaftar.</p>

        <form @submit.prevent="submit" autocomplete="off">
          <label class="field-label">Alamat email</label>
          <div class="input-wrap">
            <Mail :size="18" />
            <input v-model="email" type="email" required placeholder="nama@perusahaan.com" />
          </div>

          <label class="field-label field-label-spaced">Kata sandi</label>
          <div class="input-wrap">
            <LockKeyhole :size="18" />
            <input v-model="password" :type="showPassword ? 'text' : 'password'" required placeholder="Masukkan kata sandi" />
            <button type="button" class="reveal-button" @click="showPassword = !showPassword">
              <Eye v-if="!showPassword" :size="17" />
              <EyeOff v-else :size="17" />
            </button>
          </div>

          <CaptchaWidget ref="captchaRef" @update:payload="captchaPayload = $event" />

          <div class="form-meta">
            <RouterLink to="/">← Kembali ke Beranda</RouterLink>
            <RouterLink to="/forgot-password">Lupa kata sandi?</RouterLink>
          </div>

          <div v-if="error" class="form-error">{{ error }}</div>

          <button class="button button-primary button-full" :disabled="busy">
            {{ busy ? 'Memeriksa...' : 'Masuk' }} <ArrowRight :size="17" />
          </button>
        </form>

        <p class="auth-footnote">
          Belum memiliki akun pelanggan? <RouterLink class="inline-link" to="/register">Daftar sekarang</RouterLink>.
        </p>
      </div>
    </section>
  </main>
</template>
