<script setup>
import { ref } from 'vue'
import { useRouter, RouterLink } from 'vue-router'
import { Send, KeyRound } from 'lucide-vue-next'
import { authApi } from '../services/resources'
import BrandLogo from '../components/BrandLogo.vue'

const router = useRouter()
const email = ref('')
const otpCode = ref('')
const password = ref('')
const passwordConfirmation = ref('')
const step = ref(1)
const busy = ref(false)
const info = ref('')
const error = ref('')

// Langkah 1 Lupa Sandi: kirim kode OTP pemulihan ke email terdaftar (step 1 -> step 2)
async function sendResetOtp() {
  error.value = ''
  info.value = ''
  busy.value = true
  const res = await authApi.sendOtp({ email: email.value.trim().toLowerCase(), type: 'reset_password' })
  busy.value = false

  if (!res.ok) {
    error.value = res.message
    return
  }

  step.value = 2
  info.value = res.data.message
}

// Langkah 2 Lupa Sandi: verifikasi OTP & simpan password baru ke backend, lalu arahkan ke /login
async function submitNewPassword() {
  error.value = ''
  busy.value = true
  const res = await authApi.resetPassword({
    email: email.value.trim().toLowerCase(),
    otp_code: otpCode.value,
    password: password.value,
    password_confirmation: passwordConfirmation.value,
  })
  busy.value = false

  if (!res.ok) {
    error.value = res.message
    return
  }

  alert(res.data.message)
  router.push('/login')
}
</script>

<template>
  <main class="auth-page">
    <section class="auth-visual">
      <div class="auth-visual-brand"><BrandLogo /></div>
      <div class="visual-copy">
        <div class="eyebrow light-eyebrow"><span></span> PEMULIHAN AKUN</div>
        <h1>Atur ulang kata sandi<br/>melalui <em>verifikasi OTP.</em></h1>
        <p>Masukkan email terdaftar untuk menerima kode OTP 6 digit guna mengatur kata sandi baru.</p>
      </div>
    </section>

    <section class="auth-panel">
      <div class="auth-card">
        <div class="auth-mobile-brand"><BrandLogo /></div>
        <div class="auth-kicker">LUPA KATA SANDI</div>
        <h2>Reset Kata Sandi</h2>

        <form v-if="step === 1" @submit.prevent="sendResetOtp">
          <label class="field-label">Alamat Email Terdaftar</label>
          <div class="input-wrap"><input v-model="email" type="email" required placeholder="nama@email.com" /></div>
          <div v-if="error" class="form-error">{{ error }}</div>
          <button class="button button-primary button-full" style="margin-top:14px" :disabled="busy">
            <Send :size="16" /> {{ busy ? 'Mengirim...' : 'Kirim Kode OTP' }}
          </button>
        </form>

        <form v-else @submit.prevent="submitNewPassword">
          <div v-if="info" style="background:#dcfce7;color:#166534;padding:10px 12px;border-radius:10px;font-size:13px;margin-bottom:12px">{{ info }}</div>

          <label class="field-label">Kode OTP (6 Digit)</label>
          <div class="input-wrap"><input v-model="otpCode" maxlength="6" required placeholder="Masukkan 6 digit OTP" /></div>

          <label class="field-label field-label-spaced">Kata Sandi Baru</label>
          <div class="input-wrap"><input v-model="password" type="password" minlength="6" required placeholder="Minimal 6 karakter" /></div>

          <label class="field-label field-label-spaced">Konfirmasi Kata Sandi Baru</label>
          <div class="input-wrap"><input v-model="passwordConfirmation" type="password" minlength="6" required placeholder="Ulangi kata sandi baru" /></div>

          <div v-if="error" class="form-error">{{ error }}</div>
          <button class="button button-primary button-full" style="margin-top:14px" :disabled="busy">
            <KeyRound :size="16" /> {{ busy ? 'Menyimpan...' : 'Simpan Kata Sandi Baru' }}
          </button>
        </form>

        <p class="auth-footnote">
          <RouterLink class="inline-link" to="/login">← Kembali ke halaman masuk</RouterLink>
        </p>
      </div>
    </section>
  </main>
</template>
