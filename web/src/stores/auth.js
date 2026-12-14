import { defineStore } from 'pinia'
import { computed, ref } from 'vue'
import { authApi } from '../services/resources'

const IDLE_LIMIT_MS = 30 * 60 * 1000

export const useAuthStore = defineStore('auth', () => {
  const stored = (() => {
    try { return JSON.parse(sessionStorage.getItem('scaffoldsync.auth') || 'null') }
    catch { return null }
  })()

  const user = ref(stored)
  const isAuthenticated = computed(() => Boolean(user.value?.role && sessionStorage.getItem('scaffoldsync.access_token')))
  const role = computed(() => user.value?.role || null)

  // Simpan profil user (termasuk role dari database) & token Sanctum ke sessionStorage
  function setSession(userData, token) {
    user.value = {
      id_user: userData.id_user,
      name: userData.nama || userData.name,
      email: userData.email,
      role: userData.role,
      phone: userData.no_telepon || '',
      pelanggan: userData.pelanggan || null,
    }
    if (token) sessionStorage.setItem('scaffoldsync.access_token', token)
    sessionStorage.setItem('scaffoldsync.auth', JSON.stringify(user.value))
    sessionStorage.setItem('scaffoldsync.last_active', String(Date.now()))
  }

  function clearSession() {
    user.value = null
    sessionStorage.removeItem('scaffoldsync.auth')
    sessionStorage.removeItem('scaffoldsync.access_token')
    sessionStorage.removeItem('scaffoldsync.last_active')
  }

  function checkSessionExpiry() {
    if (!isAuthenticated.value) return false
    const lastActive = Number(sessionStorage.getItem('scaffoldsync.last_active') || 0)
    if (lastActive && Date.now() - lastActive > IDLE_LIMIT_MS) {
      clearSession()
      return true
    }
    sessionStorage.setItem('scaffoldsync.last_active', String(Date.now()))
    return false
  }

  // Hubungkan form LoginView / InternalLoginView ke endpoint POST /api/login
  async function login(payload) {
    const res = await authApi.login({
      ...payload,
      email: payload.email.trim().toLowerCase(),
    })
    if (!res.ok) return { ok: false, message: res.message }
    setSession(res.data.user, res.data.access_token)
    return { ok: true, role: res.data.user.role }
  }

  // Hubungkan form RegisterView (biodata + 6-digit OTP) ke endpoint POST /api/register
  async function registerCustomer(payload) {
    const res = await authApi.register({
      nama: payload.name,
      email: payload.email.trim().toLowerCase(),
      password: payload.password,
      otp_code: payload.otp_code,
      no_telepon: payload.phone,
      perusahaan: payload.company,
      alamat: payload.address || '-',
    })
    if (!res.ok) return { ok: false, message: res.message }
    setSession(res.data.user, res.data.access_token)
    return { ok: true }
  }

  async function logout() {
    await authApi.logout()
    clearSession()
  }

  return {
    user,
    role,
    isAuthenticated,
    login,
    registerCustomer,
    logout,
    clearSession,
    checkSessionExpiry,
  }
})
