import { defineStore } from 'pinia'
import { computed, ref } from 'vue'
import { authApi } from '../services/resources'

const IDLE_LIMIT_MS = 30 * 60 * 1000 // 30 menit idle timeout

export const useAuthStore = defineStore('auth', () => {
  const stored = (() => {
    try { return JSON.parse(localStorage.getItem('scaffoldsync.auth') || 'null') }
    catch { return null }
  })()

  const user = ref(stored)
  const isAuthenticated = computed(() => Boolean(user.value?.role && localStorage.getItem('scaffoldsync.access_token')))
  const role = computed(() => user.value?.role || null)

  function setSession(userData, token) {
    user.value = {
      id_user: userData.id_user,
      name: userData.nama || userData.name,
      email: userData.email,
      role: userData.role,
      phone: userData.no_telepon || '',
      pelanggan: userData.pelanggan || null,
    }
    if (token) localStorage.setItem('scaffoldsync.access_token', token)
    localStorage.setItem('scaffoldsync.auth', JSON.stringify(user.value))
    localStorage.setItem('scaffoldsync.last_active', String(Date.now()))
  }

  function clearSession() {
    user.value = null
    localStorage.removeItem('scaffoldsync.auth')
    localStorage.removeItem('scaffoldsync.access_token')
    localStorage.removeItem('scaffoldsync.last_active')
  }

  function checkSessionExpiry() {
    if (!isAuthenticated.value) return false
    const lastActive = Number(localStorage.getItem('scaffoldsync.last_active') || 0)
    if (lastActive && Date.now() - lastActive > IDLE_LIMIT_MS) {
      clearSession()
      return true
    }
    localStorage.setItem('scaffoldsync.last_active', String(Date.now()))
    return false
  }

  async function login(payload) {
    const res = await authApi.login({
      ...payload,
      email: payload.email.trim().toLowerCase(),
    })
    if (!res.ok) return { ok: false, message: res.message }
    setSession(res.data.user, res.data.access_token)
    return { ok: true, role: res.data.user.role }
  }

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
