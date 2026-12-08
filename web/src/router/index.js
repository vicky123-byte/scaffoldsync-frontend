import { createRouter, createWebHistory } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import LandingView from '../views/LandingView.vue'
import LoginView from '../views/LoginView.vue'
import InternalLoginView from '../views/InternalLoginView.vue'
import RegisterView from '../views/RegisterView.vue'
import ForgotPasswordView from '../views/ForgotPasswordView.vue'
import CustomerLayout from '../layouts/CustomerLayout.vue'
import CustomerCatalogView from '../views/customer/CustomerCatalogView.vue'
import CustomerInvoicesView from '../views/customer/CustomerInvoicesView.vue'
import CustomerOrdersView from '../views/customer/CustomerOrdersView.vue'
import AppShell from '../layouts/AppShell.vue'
import DashboardView from '../views/DashboardView.vue'
import ModuleView from '../views/ModuleView.vue'
import { menus } from '../data/workspace'

const routes = [
  // Halaman Publik (Landing Page + Katalog)
  { path: '/', component: LandingView },

  // Pintu Masuk Pelanggan
  { path: '/login', component: LoginView, meta: { guestOnly: true } },
  { path: '/register', component: RegisterView, meta: { guestOnly: true } },
  { path: '/forgot-password', component: ForgotPasswordView, meta: { guestOnly: true } },

  // Pintu Masuk Internal Terpisah (Owner & Admin)
  { path: '/internal/login', component: InternalLoginView, meta: { guestOnly: true } },

  // Portal Pelanggan Bergaya E-Commerce
  {
    path: '/store',
    component: CustomerLayout,
    meta: { requiresAuth: true, roles: ['pelanggan'] },
    children: [
      { path: '', redirect: '/store/catalog' },
      { path: 'catalog', component: CustomerCatalogView },
      { path: 'orders', component: CustomerOrdersView },
      { path: 'invoices', component: CustomerInvoicesView },
      { path: 'schedules', component: CustomerOrdersView },
      { path: 'profile', component: CustomerOrdersView },
    ],
  },

  // Portal Internal (Admin & Owner)
  {
    path: '/app',
    component: AppShell,
    meta: { requiresAuth: true, roles: ['admin', 'pemilik'] },
    children: [
      { path: '', redirect: '/app/dashboard' },
      { path: 'dashboard', component: DashboardView, meta: { title: 'Dashboard' } },
      { path: ':module', component: ModuleView, meta: { title: 'Workspace' } },
    ],
  },

  { path: '/:pathMatch(.*)*', redirect: '/' },
]

const router = createRouter({ history: createWebHistory(), routes })

// =========================================================================
// [RBAC-5] FRONTEND ROUTE GUARD (PENCEGAHAN FORCE BROWSING URL)
// Logika: Memblokir akses URL lintas peran & mengarahkan ke dashboard masing-masing.
// =========================================================================
router.beforeEach((to) => {
  const auth = useAuthStore()

  // Cek idle session timeout (30 menit)
  if (auth.checkSessionExpiry()) {
    return to.path.startsWith('/app') ? '/internal/login' : '/login'
  }

  // Blokir akses halaman terproteksi jika belum login
  if (to.meta.requiresAuth && !auth.isAuthenticated) {
    return to.path.startsWith('/app') ? '/internal/login' : '/login'
  }

  // Arahkan user yang sudah login keluar dari halaman guestOnly
  if (to.meta.guestOnly && auth.isAuthenticated) {
    return auth.role === 'pelanggan' ? '/store/catalog' : '/app/dashboard'
  }

  // Strict RBAC: Cegah lintas role mengetik URL secara langsung
  if (to.meta.roles && auth.role && !to.meta.roles.includes(auth.role)) {
    return auth.role === 'pelanggan' ? '/store/catalog' : '/app/dashboard'
  }

  // Validasi modul internal sesuai role (admin vs pemilik)
  if (to.path.startsWith('/app/') && to.params.module && auth.role) {
    const allowedModules = ['dashboard', ...(menus[auth.role] || []).map((item) => item.key)]
    if (!allowedModules.includes(to.params.module)) {
      return '/app/dashboard'
    }
  }

  return true
})

export default router
