<script setup>
import { ref } from 'vue'
import { useRouter, RouterLink } from 'vue-router'
import { ArrowRight, Mail, LockKeyhole, Eye, EyeOff, ShieldAlert } from 'lucide-vue-next'
import { useAuthStore } from '../stores/auth'
import BrandLogo from '../components/BrandLogo.vue'
import CaptchaWidget from '../components/CaptchaWidget.vue'

const router = useRouter()
const auth = useAuthStore()

const email = ref('')
const password = ref('')
const showPassword = ref(false)
const captchaPayload = ref({ captcha_token: '', captcha_answer: '' })
const captchaRef = ref(null)
const error = ref('')
const busy = ref(false)

// Handler login khusus Admin & Pemilik: mengirim portal: 'internal' agar akun pelanggan ditolak server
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
    portal: 'internal',
    ...captchaPayload.value,
  })
  busy.value = false

  if (!result.ok) {
    error.value = result.message
    captchaRef.value?.reload()
    return
  }

  router.push('/app/dashboard')
}
</script>

<template>
  <main class="auth-page">
    <section class="auth-visual" style="background: linear-gradient(145deg, #091526 0%, #162b4c 100%)">
      <div class="auth-visual-brand"><BrandLogo /></div>
      <div class="visual-copy">
        <div class="eyebrow light-eyebrow"><ShieldAlert :size="14" /> AKSES INTERNAL TERBATAS</div>
        <h1>Manajemen Operasional<br/>& <em>Pengawasan Sistem.</em></h1>
        <p>Pintu masuk khusus Pemilik (Owner) dan Admin operasional ScaffoldSync. Seluruh aktivitas sesi diawasi sistem.</p>
      </div>
    </section>

    <section class="auth-panel">
      <div class="auth-card">
        <div class="auth-mobile-brand"><BrandLogo /></div>
        <div class="auth-kicker">PORTAL INTERNAL</div>
        <h2>Masuk Staf / Pemilik</h2>
        <p class="auth-subtitle">Masukkan kredensial akun internal yang berwenang.</p>

        <form @submit.prevent="submit" autocomplete="off">
          <label class="field-label">Email Internal</label>
          <div class="input-wrap">
            <Mail :size="18" />
            <input v-model="email" type="email" required placeholder="staf@scaffoldsync.com" />
          </div>

          <label class="field-label field-label-spaced">Kata Sandi</label>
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
            <RouterLink to="/">← Halaman Utama</RouterLink>
            <RouterLink to="/forgot-password">Lupa kata sandi?</RouterLink>
          </div>

          <div v-if="error" class="form-error">{{ error }}</div>

          <button class="button button-primary button-full" :disabled="busy">
            {{ busy ? 'Memverifikasi...' : 'Masuk ke Workspace' }} <ArrowRight :size="17" />
          </button>
        </form>
      </div>
    </section>
  </main>
</template>
