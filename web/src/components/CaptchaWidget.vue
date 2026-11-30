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

async function loadChallenge() {
  answer.value = ''
  token.value = ''
  verified.value = false
  emit('update:payload', { captcha_token: '', captcha_answer: '' })

  const res = await authApi.captcha()
  if (!res.ok) return

  provider.value = res.data.provider
  if (res.data.provider === 'google_recaptcha') {
    siteKey.value = res.data.site_key
    executeRecaptchaV3()
  } else {
    token.value = res.data.captcha_token
    svg.value = res.data.captcha_svg
  }
}

function executeRecaptchaV3() {
  const run = () => {
    if (!window.grecaptcha?.execute) return
    window.grecaptcha.ready(() => {
      window.grecaptcha.execute(siteKey.value, { action: 'submit' }).then((responseToken) => {
        verified.value = true
        emit('update:payload', { captcha_token: responseToken, captcha_answer: '' })
      })
    })
  }

  if (window.grecaptcha?.execute) {
    run()
    return
  }

  if (!document.getElementById('google-recaptcha-v3-script')) {
    const script = document.createElement('script')
    script.id = 'google-recaptcha-v3-script'
    script.src = `https://www.google.com/recaptcha/api.js?render=${siteKey.value}`
    script.async = true
    script.defer = true
    script.onload = run
    document.head.appendChild(script)
  } else {
    const timer = setInterval(() => {
      if (window.grecaptcha?.execute) {
        clearInterval(timer)
        run()
      }
    }, 200)
  }
}

function onMathInput() {
  emit('update:payload', { captcha_token: token.value, captcha_answer: answer.value })
}

defineExpose({ reload: loadChallenge })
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
