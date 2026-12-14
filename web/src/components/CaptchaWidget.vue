<script setup>
import { onMounted, ref } from 'vue'
import { RefreshCw, ShieldCheck } from 'lucide-vue-next'
import { authApi } from '../services/resources'

const emit = defineEmits(['update:payload'])

const provider = ref('loading')
const siteKey = ref('')
const token = ref('')
const svg = ref('')
const answer = ref('')
const verified = ref(false)

// BAGIAN 1: loadChallenge() — Minta tipe & soal CAPTCHA ke Backend Laravel
async function loadChallenge() {
  // 1. Reset semua nilai lama setiap kali CAPTCHA dimuat/di-refresh
  answer.value = ''
  token.value = ''
  verified.value = false
  // Kirim sinyal ke halaman induk (Login/Register) bahwa token sedang kosong
  emit('update:payload', { captcha_token: '', captcha_answer: '' })

  // 2. Panggil GET /api/captcha ke backend
  const res = await authApi.captcha()
  if (!res.ok) return

  // 3. Cek provider mana yang diatur di .env Laravel ('google_recaptcha' atau 'token_math')
  provider.value = res.data.provider
  if (res.data.provider === 'google_recaptcha') {
    siteKey.value = res.data.site_key // Simpan Public Site Key dari Google
    executeRecaptchaV3()              // Panggil fungsi pemuat script Google di bawah
  } else {
    // Jika mode offline/lokal, pakai soal hitungan matematika SVG
    token.value = res.data.captcha_token
    svg.value = res.data.captcha_svg
  }
}

// BAGIAN 2: executeRecaptchaV3() — Memuat & Menjalankan Google reCAPTCHA v3
function executeRecaptchaV3() {
  // Fungsi pembantu 'run' untuk meminta token verifikasi ke Google
  const run = () => {
    if (!window.grecaptcha?.execute) return
    window.grecaptcha.ready(() => {
      // Minta Google menilai perilaku user (skor bot vs manusia) dan kembalikan responseToken
      window.grecaptcha.execute(siteKey.value, { action: 'submit' }).then((responseToken) => {
        verified.value = true // Ubah ikon perisai di layar jadi hijau ("Dilindungi Google reCAPTCHA v3")
        // Kirim responseToken ke form Login/Register (captcha_answer kosong karena v3 tanpa ketik)
        emit('update:payload', { captcha_token: responseToken, captcha_answer: '' })
      })
    })
  }

  // Kondisi A: Jika library Google sudah pernah dimuat sebelumnya, langsung jalankan 'run()'
  if (window.grecaptcha?.execute) {
    run()
    return
  }

  // Kondisi B: Jika tag <script> Google belum ada di halaman HTML, buat & tempelkan ke <head>
  if (!document.getElementById('google-recaptcha-v3-script')) {
    const script = document.createElement('script')
    script.id = 'google-recaptcha-v3-script'
    script.src = `https://www.google.com/recaptcha/api.js?render=${siteKey.value}`
    script.async = true
    script.defer = true
    script.onload = run // Setelah file JS Google selesai diunduh browser, jalankan 'run()'
    document.head.appendChild(script)
  } else {
    // Kondisi C: Tag <script> sudah ditempel tapi masih proses download, cek tiap 200ms sampai siap
    const timer = setInterval(() => {
      if (window.grecaptcha?.execute) {
        clearInterval(timer)
        run()
      }
    }, 200)
  }
}

// BAGIAN 3: Handler Input Manual & Siklus Hidup Komponen
function onMathInput() {
  // Khusus mode 'token_math': setiap user mengetik angka, kirim token + jawaban ke form induk
  emit('update:payload', { captcha_token: token.value, captcha_answer: answer.value })
}

// Buka pintu agar halaman induk bisa memanggil captchaRef.value.reload() saat login gagal
defineExpose({ reload: loadChallenge })

// Otomatis panggil loadChallenge() detik itu juga saat komponen muncul di layar
onMounted(loadChallenge)
</script>

<template>
  <div class="captcha-box">
    <div v-if="provider === 'google_recaptcha'" class="v3-badge">
      <ShieldCheck :size="16" :class="{ ok: verified }" />
      <span>{{ verified ? 'Dilindungi Google reCAPTCHA v3' : 'Memverifikasi keamanan...' }}</span>
      <button type="button" class="v3-refresh" title="Perbarui token" @click="loadChallenge">
        <RefreshCw :size="13" />
      </button>
    </div>

    <div v-else-if="provider === 'token_math'" class="math-captcha">
      <img :src="svg" alt="CAPTCHA" class="captcha-img" />
      <input
        v-model="answer"
        type="text"
        inputmode="numeric"
        placeholder="Hasil"
        class="captcha-input"
        @input="onMathInput"
      />
      <button type="button" class="captcha-refresh" title="Muat ulang CAPTCHA" @click="loadChallenge">
        <RefreshCw :size="16" />
      </button>
    </div>
  </div>
</template>

<style scoped>
.captcha-box { margin: 14px 0; }
.v3-badge { display: flex; align-items: center; gap: 8px; padding: 9px 12px; border-radius: 10px; background: #f8fafc; border: 1px solid #e2e8f0; font-size: 12px; color: #475569; }
.v3-badge .ok { color: #16a34a; }
.v3-refresh { margin-left: auto; border: none; background: transparent; cursor: pointer; color: #64748b; display: grid; place-items: center; }
.math-captcha { display: flex; align-items: center; gap: 8px; }
.captcha-img { height: 42px; border-radius: 8px; border: 1px solid #dbe4ee; }
.captcha-input { width: 92px; height: 42px; padding: 0 12px; border: 1px solid #cbd5e1; border-radius: 8px; font-weight: 700; }
.captcha-refresh { height: 42px; width: 42px; border: 1px solid #cbd5e1; border-radius: 8px; background: #fff; cursor: pointer; display: grid; place-items: center; }
</style>
