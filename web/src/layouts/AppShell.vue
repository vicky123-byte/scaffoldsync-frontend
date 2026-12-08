<script setup>
import { computed, onMounted, ref } from 'vue'
import { useRoute, useRouter, RouterView } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import { useWorkspaceStore } from '../stores/workspace'
import { menus, titles } from '../data/workspace'
import BrandLogo from '../components/BrandLogo.vue'
import {
  LayoutDashboard, Boxes, Users, ClipboardList, Building2, CalendarDays,
  FileText, ChartNoAxesCombined, Wallet, RefreshCw, Menu, ChevronDown, LogOut, UserCheck,
} from 'lucide-vue-next'

// =========================================================================
// [RBAC-6] FILTER MENU NAVIGASI DINAMIS BERDASARKAN ROLE (UI LEVEL)
// Logika: Menampilkan menu sidebar hanya sesuai peran user yang sedang login.
// =========================================================================
const icons = {
  LayoutDashboard, Boxes, Users, ClipboardList, Building2,
  CalendarDays, FileText, ChartNoAxesCombined, Wallet,
}

const auth = useAuthStore()
const workspace = useWorkspaceStore()
const route = useRoute()
const router = useRouter()

const sidebarOpen = ref(false)
const profileMenuOpen = ref(false)
const syncing = ref(false)

const role = computed(() => auth.role || 'admin')
const menu = computed(() => menus[role.value] || menus.admin)
const title = computed(() => titles[route.params.module] || route.meta.title || 'Workspace')
const roleText = computed(() => ({ admin: 'Administrator', pemilik: 'Pemilik (Owner)' }[role.value] || 'Internal'))

const pendingPaymentCount = computed(() =>
  (workspace.data.invoices || []).filter((inv) => inv.status === 'menunggu_verifikasi').length
)

onMounted(() => {
  workspace.fetchAll(role.value)
})

async function syncNow() {
  syncing.value = true
  await workspace.fetchAll(role.value)
  syncing.value = false
  workspace.notify('Data berhasil diperbarui dari server.')
}

async function logout() {
  profileMenuOpen.value = false
  await auth.logout()
  router.replace('/internal/login')
}

function go(key) {
  router.push(`/app/${key}`)
  sidebarOpen.value = false
}
</script>

<template>
  <div class="app-frame" @click="profileMenuOpen = false">
    <div v-if="sidebarOpen" class="mobile-scrim" @click="sidebarOpen = false"></div>

    <aside class="sidebar" :class="{ open: sidebarOpen }">
      <div class="sidebar-brand"><BrandLogo /></div>
      <div class="workspace-label">{{ role === 'pemilik' ? 'PORTAL PEMILIK' : 'PORTAL ADMIN' }}</div>

      <nav class="side-nav">
        <button
          v-for="item in menu"
          :key="item.key"
          class="nav-item"
          :class="{ active: route.params.module === item.key || (item.key === 'dashboard' && !route.params.module) }"
          @click="go(item.key)"
        >
          <component :is="icons[item.icon] || LayoutDashboard" :size="18" :stroke-width="1.8" />
          <span>{{ item.label }}</span>
          <span v-if="item.key === 'payments' && pendingPaymentCount > 0" class="nav-count">
            {{ pendingPaymentCount }}
          </span>
        </button>
      </nav>

      <div class="sidebar-bottom">
        <button class="nav-item logout-item" @click="logout">
          <LogOut :size="18" />
          <span>Keluar Sesi</span>
        </button>
      </div>
    </aside>

    <main class="main-area">
      <header class="topbar">
        <div style="display:flex;align-items:center;gap:10px">
          <button class="icon-button mobile-menu" aria-label="Buka navigasi" @click="sidebarOpen = true">
            <Menu :size="20" />
          </button>
          <div class="breadcrumbs">
            <span>ScaffoldSync</span>
            <span class="crumb-sep">/</span>
            <strong>{{ title }}</strong>
          </div>
        </div>

        <div class="topbar-actions">
          <button class="filter-button" :disabled="syncing" @click="syncNow" style="display:inline-flex;align-items:center;gap:6px">
            <RefreshCw :size="14" :class="{ spin: syncing }" />
            <span class="hide-xs">{{ syncing ? 'Memuat...' : 'Sinkron Data' }}</span>
          </button>

          <div class="avatar-menu-wrap" @click.stop="profileMenuOpen = !profileMenuOpen">
            <button type="button" class="profile-mini" style="cursor:pointer;border:1px solid #e2e8f0;background:#fff">
              <div class="avatar">{{ auth.user?.name?.slice(0, 1)?.toUpperCase() || 'S' }}</div>
              <div class="profile-mini-copy">
                <strong>{{ auth.user?.name || 'Pengguna' }}</strong>
                <small>{{ roleText }}</small>
              </div>
              <ChevronDown :size="15" />
            </button>

            <div v-if="profileMenuOpen" class="top-dropdown">
              <div class="td-head">
                <strong>{{ auth.user?.name }}</strong>
                <small>{{ auth.user?.email }}</small>
              </div>
              <div class="td-role">
                <UserCheck :size="14" /> Peran: {{ roleText }}
              </div>
              <button type="button" class="td-logout" @click="logout">
                <LogOut :size="15" /> Keluar dari Akun
              </button>
            </div>
          </div>
        </div>
      </header>

      <div class="page-area"><RouterView /></div>

      <footer class="app-footer">
        <span>© 2026 ScaffoldSync</span>
        <span>Sistem Manajemen Penyewaan Scaffolding</span>
      </footer>
    </main>

    <Transition name="toast">
      <div v-if="workspace.toast" class="toast-message">{{ workspace.toast }}</div>
    </Transition>
  </div>
</template>

<style scoped>
.spin { animation: spin 0.8s linear infinite; }
@keyframes spin { to { transform: rotate(360deg); } }

.avatar-menu-wrap { position: relative; }
.top-dropdown {
  position: absolute; right: 0; top: calc(100% + 8px); width: 230px;
  background: #fff; border: 1px solid #e2e8f0; border-radius: 12px;
  box-shadow: 0 12px 28px rgba(15, 23, 42, 0.14); z-index: 60; overflow: hidden;
}
.td-head { padding: 12px 14px; border-bottom: 1px solid #f1f5f9; }
.td-head strong { display: block; font-size: 13px; color: #0f172a; }
.td-head small { font-size: 12px; color: #64748b; }
.td-role { padding: 9px 14px; font-size: 12px; color: #334155; display: flex; align-items: center; gap: 6px; background: #f8fafc; }
.td-logout {
  width: 100%; padding: 10px 14px; border: none; border-top: 1px solid #f1f5f9;
  background: #fff; color: #dc2626; font-size: 13px; font-weight: 600;
  display: flex; align-items: center; gap: 8px; cursor: pointer; text-align: left;
}
.td-logout:hover { background: #fef2f2; }

@media (max-width: 640px) {
  .hide-xs { display: none; }
}
</style>
