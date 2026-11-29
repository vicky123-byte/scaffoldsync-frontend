<script setup>
import { computed, ref } from 'vue'
import { useRoute, useRouter, RouterLink, RouterView } from 'vue-router'
import { Store, ClipboardList, Receipt, Truck, UserCircle, LogOut, ChevronDown, Menu, X } from 'lucide-vue-next'
import BrandLogo from '../components/BrandLogo.vue'
import { useAuthStore } from '../stores/auth'

const route = useRoute()
const router = useRouter()
const auth = useAuthStore()

const profileOpen = ref(false)
const mobileMenuOpen = ref(false)

const navItems = [
  { to: '/store/catalog', label: 'Katalog Sewa', icon: Store },
  { to: '/store/orders', label: 'Pesanan & Penawaran', icon: ClipboardList },
  { to: '/store/invoices', label: 'Tagihan & Pembayaran', icon: Receipt },
  { to: '/store/schedules', label: 'Jadwal & Pengiriman', icon: Truck },
]

const initials = computed(() =>
  (auth.user?.name || 'PL')
    .split(' ')
    .slice(0, 2)
    .map((w) => w[0])
    .join('')
    .toUpperCase()
)

async function handleLogout() {
  profileOpen.value = false
  await auth.logout()
  router.push('/login')
}
</script>

<template>
  <div class="store-shell" @click="profileOpen = false">
    <header class="store-navbar">
      <div class="navbar-inner">
        <div class="left-group">
          <button class="mobile-toggle" @click.stop="mobileMenuOpen = !mobileMenuOpen">
            <X v-if="mobileMenuOpen" :size="20" />
            <Menu v-else :size="20" />
          </button>
          <RouterLink to="/store/catalog" class="brand-link">
            <BrandLogo />
          </RouterLink>
        </div>

        <nav class="desktop-links">
          <RouterLink
            v-for="item in navItems"
            :key="item.to"
            :to="item.to"
            class="nav-pill"
            :class="{ active: route.path === item.to }"
          >
            <component :is="item.icon" :size="16" />
            <span>{{ item.label }}</span>
          </RouterLink>
        </nav>

        <div class="avatar-wrapper" @click.stop="profileOpen = !profileOpen">
          <button class="avatar-btn" type="button">
            <span class="avatar-circle">{{ initials }}</span>
            <span class="avatar-name">{{ auth.user?.name }}</span>
            <ChevronDown :size="15" />
          </button>

          <div v-if="profileOpen" class="avatar-dropdown">
            <div class="dropdown-header">
              <strong>{{ auth.user?.name }}</strong>
              <small>{{ auth.user?.email }}</small>
            </div>
            <RouterLink to="/store/profile" class="dropdown-item" @click="profileOpen = false">
              <UserCircle :size="16" /> Profil & Data Proyek
            </RouterLink>
            <button type="button" class="dropdown-item danger" @click="handleLogout">
              <LogOut :size="16" /> Keluar
            </button>
          </div>
        </div>
      </div>

      <div v-if="mobileMenuOpen" class="mobile-drawer">
        <RouterLink
          v-for="item in navItems"
          :key="item.to"
          :to="item.to"
          class="mobile-link"
          :class="{ active: route.path === item.to }"
          @click="mobileMenuOpen = false"
        >
          <component :is="item.icon" :size="17" />
          <span>{{ item.label }}</span>
        </RouterLink>
      </div>
    </header>

    <main class="store-content">
      <RouterView />
    </main>
  </div>
</template>

<style scoped>
.store-shell { min-height: 100vh; background: #f8fafc; color: #0f172a; }
.store-navbar { position: sticky; top: 0; z-index: 40; background: #fff; border-bottom: 1px solid #e2e8f0; }
.navbar-inner { max-width: 1200px; margin: 0 auto; padding: 12px 18px; display: flex; align-items: center; justify-content: space-between; gap: 12px; }
.left-group { display: flex; align-items: center; gap: 10px; }
.brand-link { text-decoration: none; }
.mobile-toggle { display: none; border: 1px solid #e2e8f0; background: #fff; border-radius: 8px; padding: 6px; cursor: pointer; }

.desktop-links { display: flex; align-items: center; gap: 6px; }
.nav-pill { display: inline-flex; align-items: center; gap: 7px; padding: 8px 14px; border-radius: 10px; font-size: 13px; font-weight: 600; color: #475569; text-decoration: none; transition: .15s; }
.nav-pill:hover { background: #f1f5f9; color: #0f172a; }
.nav-pill.active { background: #eff6ff; color: #1d4ed8; }

.avatar-wrapper { position: relative; }
.avatar-btn { display: flex; align-items: center; gap: 8px; padding: 5px 10px 5px 6px; border: 1px solid #e2e8f0; border-radius: 999px; background: #fff; cursor: pointer; }
.avatar-circle { width: 30px; height: 30px; border-radius: 999px; background: #1d4ed8; color: #fff; font-size: 12px; font-weight: 700; display: grid; place-items: center; }
.avatar-name { font-size: 13px; font-weight: 600; max-width: 130px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }

.avatar-dropdown { position: absolute; right: 0; top: calc(100% + 8px); width: 220px; background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; box-shadow: 0 12px 28px rgba(15,23,42,.12); overflow: hidden; z-index: 50; }
.dropdown-header { padding: 12px 14px; border-bottom: 1px solid #f1f5f9; }
.dropdown-header strong { display: block; font-size: 13px; }
.dropdown-header small { color: #64748b; font-size: 12px; }
.dropdown-item { width: 100%; display: flex; align-items: center; gap: 9px; padding: 10px 14px; font-size: 13px; color: #334155; text-decoration: none; border: none; background: transparent; cursor: pointer; text-align: left; }
.dropdown-item:hover { background: #f8fafc; }
.dropdown-item.danger { color: #dc2626; border-top: 1px solid #f1f5f9; }

.mobile-drawer { display: none; padding: 10px 18px 16px; border-top: 1px solid #f1f5f9; flex-direction: column; gap: 6px; }
.mobile-link { display: flex; align-items: center; gap: 10px; padding: 10px 12px; border-radius: 10px; text-decoration: none; color: #334155; font-weight: 600; font-size: 14px; }
.mobile-link.active { background: #eff6ff; color: #1d4ed8; }

.store-content { max-width: 1200px; margin: 0 auto; padding: 24px 18px 48px; }

@media (max-width: 900px) {
  .desktop-links { display: none; }
  .mobile-toggle { display: inline-flex; }
  .mobile-drawer { display: flex; }
  .avatar-name { display: none; }
}
</style>
