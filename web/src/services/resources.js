import { apiRequest } from './api'

// [API-ENDPOINTS: AUTENTIKASI] Daftar endpoint yang dipanggil oleh Login, Register, Lupa Sandi, & Logout.
export const authApi = {
  captcha: () => apiRequest({ method: 'GET', url: '/captcha' }),
  sendOtp: (payload) => apiRequest({ method: 'POST', url: '/otp/send', data: payload }),
  login: (payload) => apiRequest({ method: 'POST', url: '/login', data: payload }),
  register: (payload) => apiRequest({ method: 'POST', url: '/register', data: payload }),
  resetPassword: (payload) => apiRequest({ method: 'POST', url: '/reset-password', data: payload }),
  logout: () => apiRequest({ method: 'POST', url: '/logout' }),
  me: () => apiRequest({ method: 'GET', url: '/me' }),
}

export const publicApi = {
  catalog: (params = {}) => apiRequest({ method: 'GET', url: '/public/catalog', params }),
}

// [API-ENDPOINTS: MASTER & AKUN STAF] Termasuk endpoint khusus Pemilik untuk kelola akun (/users).
export const masterApi = {
  users: (params = {}) => apiRequest({ method: 'GET', url: '/users', params }),
  createUser: (payload) => apiRequest({ method: 'POST', url: '/users', data: payload }),
  toggleUserStatus: (id) => apiRequest({ method: 'PUT', url: `/users/${id}/toggle-status` }),
  pelanggan: () => apiRequest({ method: 'GET', url: '/pelanggan' }),
  createPelanggan: (payload) => apiRequest({ method: 'POST', url: '/pelanggan', data: payload }),
  proyek: (params = {}) => apiRequest({ method: 'GET', url: '/proyek', params }),
  createProyek: (payload) => apiRequest({ method: 'POST', url: '/proyek', data: payload }),
}

export const barangApi = {
  list: (params = {}) => apiRequest({ method: 'GET', url: '/barang', params }),
  create: (formData) => apiRequest({ method: 'POST', url: '/barang', data: formData }),
  update: (id, formData) => apiRequest({ method: 'POST', url: `/barang/${id}/update`, data: formData }),
  remove: (id) => apiRequest({ method: 'DELETE', url: `/barang/${id}` }),
  checkAvailability: (payload) => apiRequest({ method: 'POST', url: '/barang/check-availability', data: payload }),
}

export const orderApi = {
  list: (params = {}) => apiRequest({ method: 'GET', url: '/orders', params }),
  detail: (id) => apiRequest({ method: 'GET', url: `/orders/${id}` }),
  create: (payload) => apiRequest({ method: 'POST', url: '/orders', data: payload }),
  approve: (id) => apiRequest({ method: 'PUT', url: `/orders/${id}/approve` }),
  receive: (id) => apiRequest({ method: 'PUT', url: `/orders/${id}/receive` }),
  cancel: (id, payload) => apiRequest({ method: 'PUT', url: `/orders/${id}/cancel`, data: payload }),
  refund: (id, payload) => apiRequest({ method: 'PUT', url: `/orders/${id}/refund`, data: payload }),
}

export const scheduleApi = {
  list: (params = {}) => apiRequest({ method: 'GET', url: '/schedules', params }),
  create: (payload) => apiRequest({ method: 'POST', url: '/schedules', data: payload }),
  updateStatus: (id, payload) => {
    if (payload instanceof FormData) {
      if (!payload.has('_method')) payload.append('_method', 'PUT')
      return apiRequest({ method: 'POST', url: `/schedules/${id}/status`, data: payload })
    }
    return apiRequest({ method: 'PUT', url: `/schedules/${id}/status`, data: payload })
  },
  reschedule: (id, payload) => apiRequest({ method: 'PUT', url: `/schedules/${id}/reschedule`, data: payload }),
}

export const invoiceApi = {
  list: (params = {}) => apiRequest({ method: 'GET', url: '/invoices', params }),
  generate: (payload) => apiRequest({ method: 'POST', url: '/invoices/generate', data: payload }),
  pay: (id, formData) => apiRequest({ method: 'POST', url: `/invoices/${id}/pay`, data: formData }),
  verifyPayment: (paymentId, payload) => apiRequest({ method: 'PUT', url: `/payments/${paymentId}/verify`, data: payload }),
  paymentSettings: () => apiRequest({ method: 'GET', url: '/payment-settings' }),
  updatePaymentSettings: (formData) => apiRequest({ method: 'POST', url: '/payment-settings', data: formData }),
}

export const dashboardApi = {
  get: () => apiRequest({ method: 'GET', url: '/dashboard' }),
}

export const inspectionApi = {
  list: (params = {}) => apiRequest({ method: 'GET', url: '/inspections', params }),
  get: (id) => apiRequest({ method: 'GET', url: `/inspections/${id}` }),
  create: (payload) => apiRequest({ method: 'POST', url: '/inspections', data: payload }),
}
