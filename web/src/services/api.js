import axios from 'axios'

// =========================================================================
// [SESSION-1 & SESSION-2] SECURITY SESSION (sessionStorage & BEARER TOKEN)
// Logika: Menyimpan token di sessionStorage (hapus saat tab tutup) & cek sesi.
// =========================================================================
const api = axios.create({
  baseURL: import.meta.env.VITE_API_BASE_URL || 'http://localhost:8000/api',
  timeout: 20000,
  headers: { Accept: 'application/json' },
})

// =========================================================================
// [SESSION-1 & SESSION-2] SECURITY SESSION (sessionStorage & IDLE TIMEOUT)
// Logika: Menyisipkan Bearer Token & memutus sesi otomatis saat idle/tab ditutup.
// =========================================================================
api.interceptors.request.use((config) => {
  const token = sessionStorage.getItem('scaffoldsync.access_token')
  if (token) config.headers.Authorization = `Bearer ${token}`
  return config
})

api.interceptors.response.use(
  (response) => response,
  (error) => {
    if (error.response?.status === 401) {
      sessionStorage.removeItem('scaffoldsync.auth')
      sessionStorage.removeItem('scaffoldsync.access_token')
      sessionStorage.removeItem('scaffoldsync.last_active')
      if (!['/login', '/internal/login', '/register', '/forgot-password', '/'].includes(window.location.pathname)) {
        window.location.href = '/login'
      }
    }
    return Promise.reject(error)
  }
)

// [API-GATEWAY] Pembungkus utama seluruh request HTTP ke Backend Laravel.
// Mengembalikan format seragam { ok: true, data } atau { ok: false, message } agar UI mudah menampilkan error.
export async function apiRequest(config) {
  try {
    const response = await api.request(config)
    return { ok: true, data: response.data }
  } catch (error) {
    const status = error.response?.status
    const detail = error.response?.data?.detail
    const validationErrors = error.response?.data?.errors
    const firstValidation = validationErrors ? Object.values(validationErrors).flat()[0] : null
    return {
      ok: false,
      status,
      message: detail || firstValidation || error.response?.data?.message || error.message || 'Gagal terhubung ke server.',
    }
  }
}

export async function downloadPdfFile(url, filename) {
  try {
    const response = await api.get(url, { responseType: 'blob' })
    const blobUrl = window.URL.createObjectURL(new Blob([response.data], { type: 'application/pdf' }))
    const link = document.createElement('a')
    link.href = blobUrl
    link.setAttribute('download', filename)
    document.body.appendChild(link)
    link.click()
    link.remove()
    window.URL.revokeObjectURL(blobUrl)
    return { ok: true }
  } catch {
    return { ok: false, message: 'Gagal mengunduh dokumen PDF.' }
  }
}

export default api
