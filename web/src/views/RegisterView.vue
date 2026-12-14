<script setup>
import { reactive, ref } from 'vue'
import { useRouter, RouterLink } from 'vue-router'
import { ArrowRight, Send } from 'lucide-vue-next'
import { useAuthStore } from '../stores/auth'
import { authApi } from '../services/resources'
import BrandLogo from '../components/BrandLogo.vue'
import CaptchaWidget from '../components/CaptchaWidget.vue'

const router = useRouter()
const auth = useAuthStore()

const form = reactive({
  name: '',
  company: '',
  phone: '',
  address: '',
  email: '',
  password: '',
  otp_code: '',
})
const captchaPayload = ref({ captcha_token: '', captcha_answer: '' })
const captchaRef = ref(null)
const otpSent = ref(false)
const sendingOtp = ref(false)
const busy = ref(false)
const info = ref('')
const error = ref('')

// Tahap 1 Registrasi: validasi CAPTCHA lalu minta server mengirim 6-digit OTP ke email calon pelanggan
async function requestOtp() {
  error.value = ''
  info.value = ''
  if (!form.email) {
    error.value = 'Isi alamat email terlebih dahulu.'
    return
  }
  if (!captchaPayload.value.captcha_token) {
    error.value = 'Selesaikan CAPTCHA sebelum meminta kode OTP.'
    return
  }

  sendingOtp.value = true
  const res = await authApi.sendOtp({
    email: form.email.trim().toLowerCase(),
    type: 'register',
    ...captchaPayload.value,
  })
  sendingOtp.value = false

  if (!res.ok) {
    error.value = res.message
    captchaRef.value?.reload()
    return
  }

  otpSent.value = true
  info.value = res.data.message
}

// Tahap 2 Registrasi: kirim biodata lengkap + kode OTP ke POST /api/register & otomatis masuk ke katalog
async function submit() {
  error.value = ''
  busy.value = true
  const res = await auth.registerCustomer(form)
  busy.value = false

  if (!res.ok) {
    error.value = res.message
    return
  }

  router.push('/store/catalog')
}
</script>

<template>
  <main class="auth-page">
    <section class="auth-visual">
      <div class="auth-visual-brand"><BrandLogo /></div>
      <div class="visual-copy">
        <div class="eyebrow light-eyebrow"><span></span> REGISTRASI PELANGGAN</div>
        <h1>Buat akun penyewaan<br/>dengan <em>verifikasi email.</em></h1>
        <p>Lengkapi profil penanggung jawab dan verifikasi kode OTP yang dikirim ke email Anda.</p>
      </div>
    </section>

    <section class="auth-panel">
      <div class="auth-card">
        <div class="auth-mobile-brand"><BrandLogo /></div>
        <div class="auth-kicker">PENDAFTARAN BARU</div>
        <h2>Daftar sebagai pelanggan</h2>

        <form @submit.prevent="submit" autocomplete="off">
          <label class="field-label">Nama Penanggung Jawab</label>
          <div class="input-wrap"><input v-model="form.name" required placeholder="Nama lengkap" /></div>

          <label class="field-label field-label-spaced">Nama Perusahaan / Kontraktor</label>
          <div class="input-wrap"><input v-model="form.company" required placeholder="Contoh: PT Karya Konstruksi" /></div>

          <label class="field-label field-label-spaced">Nomor Telepon / WhatsApp</label>
          <div class="input-wrap"><input v-model="form.phone" required placeholder="08xxxxxxxxxx" /></div>

          <label class="field-label field-label-spaced">Alamat Kantor / Domisili</label>
          <div class="input-wrap"><input v-model="form.address" required placeholder="Alamat lengkap" /></div>

          <label class="field-label field-label-spaced">Alamat Email</label>
          <div class="input-wrap"><input v-model="form.email" type="email" required placeholder="nama@perusahaan.com" /></div>

          <CaptchaWidget ref="captchaRef" @update:payload="captchaPayload = $event" />

          <button type="button" class="button button-full" style="margin-bottom: 12px; background:#eff6ff; color:#1d4ed8; border:1px solid #bfdbfe" :disabled="sendingOtp" @click="requestOtp">
            <Send :size="15" /> {{ sendingOtp ? 'Mengirim OTP...' : (otpSent ? 'Kirim Ulang Kode OTP' : 'Kirim Kode OTP ke Email') }}
          </button>

          <div v-if="info" style="background:#dcfce7;color:#166534;padding:10px 12px;border-radius:10px;font-size:13px;margin-bottom:12px">{{ info }}</div>

          <template v-if="otpSent">
            <label class="field-label">Kode OTP (6 Digit dari Email)</label>
            <div class="input-wrap"><input v-model="form.otp_code" maxlength="6" required placeholder="Masukkan 6 digit OTP" /></div>

            <label class="field-label field-label-spaced">Buat Kata Sandi</label>
            <div class="input-wrap"><input v-model="form.password" type="password" minlength="6" required placeholder="Minimal 6 karakter" /></div>

            <div v-if="error" class="form-error">{{ error }}</div>

            <button class="button button-primary button-full" style="margin-top:14px" :disabled="busy">
              {{ busy ? 'Mendaftarkan...' : 'Selesaikan Pendaftaran' }} <ArrowRight :size="17" />
            </button>
          </template>
          <div v-else-if="error" class="form-error">{{ error }}</div>
        </form>

        <p class="auth-footnote">
          Sudah punya akun? <RouterLink class="inline-link" to="/login">Masuk di sini</RouterLink>.
        </p>
      </div>
    </section>
  </main>
</template>
