import { defineStore } from 'pinia'
import { reactive, ref } from 'vue'
import { barangApi, dashboardApi, invoiceApi, masterApi, orderApi, scheduleApi } from '../services/resources'

export const useWorkspaceStore = defineStore('workspace', () => {
  const toast = ref('')
  const loading = ref(false)

  const dashboard = reactive({
    stok_inventaris: { total: 0, tersedia: 0, disewa: 0, rusak: 0 },
    pesanan: { aktif: 0, selesai: 0 },
    keuangan: { total_pendapatan: 0, total_piutang_menunggak: 0 },
  })

  const data = reactive({
    inventory: [],
    customers: [],
    projects: [],
    orders: [],
    schedules: [],
    invoices: [],
    users: [],
    paymentSettings: null,
  })

  let toastTimer = null
  function notify(msg) {
    toast.value = msg
    clearTimeout(toastTimer)
    toastTimer = setTimeout(() => { toast.value = '' }, 3200)
  }

  async function fetchAll(role = 'admin') {
    loading.value = true
    const tasks = [
      dashboardApi.get().then((r) => { if (r.ok) Object.assign(dashboard, r.data.data || r.data) }),
      barangApi.list().then((r) => { if (r.ok) data.inventory = r.data.data || [] }),
      orderApi.list().then((r) => { if (r.ok) data.orders = r.data.data || [] }),
      invoiceApi.list().then((r) => { if (r.ok) data.invoices = r.data.data || [] }),
      scheduleApi.list().then((r) => { if (r.ok) data.schedules = r.data.data || [] }),
      invoiceApi.paymentSettings().then((r) => { if (r.ok) data.paymentSettings = r.data.data || null }),
    ]

    if (['admin', 'pemilik'].includes(role)) {
      tasks.push(
        masterApi.users().then((r) => { if (r.ok) data.users = r.data.data || [] }),
        masterApi.pelanggan().then((r) => { if (r.ok) data.customers = r.data.data || [] }),
        masterApi.proyek().then((r) => { if (r.ok) data.projects = r.data.data || [] }),
      )
    }

    await Promise.all(tasks)
    loading.value = false
  }

  return { toast, loading, dashboard, data, notify, fetchAll }
})
