<script setup>
import { onMounted, reactive, ref } from 'vue'
import { QrCode, Building2, Banknote, Upload, FileDown, CheckCircle } from 'lucide-vue-next'
import { invoiceApi } from '../../services/resources'
import { downloadPdfFile } from '../../services/api'

const invoices = ref([])
const settings = ref(null)
const selectedInvoice = ref(null)
const fileRef = ref(null)
const busy = ref(false)
const error = ref('')

const form = reactive({
  metode: 'qris',
  catatan: '',
})

async function loadData() {
  const [resInv, resSet] = await Promise.all([invoiceApi.list(), invoiceApi.paymentSettings()])
  if (resInv.ok) invoices.value = resInv.data.data || []
  if (resSet.ok) settings.value = resSet.data.data
}

onMounted(loadData)

function rupiah(val) {
  return 'Rp' + Number(val || 0).toLocaleString('id-ID')
}

function openPayModal(inv) {
  selectedInvoice.value = inv
  form.metode = 'qris'
  form.catatan = ''
  error.value = ''
}

async function submitPayment() {
  error.value = ''
  const file = fileRef.value?.files?.[0]

  if (['qris', 'transfer'].includes(form.metode) && !file) {
    error.value = 'Silakan unggah foto/PDF bukti pembayaran terlebih dahulu.'
    return
  }

  const fd = new FormData()
  fd.append('jumlah', selectedInvoice.value.total_tagihan)
  fd.append('metode', form.metode)
  if (form.catatan) fd.append('catatan', form.catatan)
  if (file) fd.append('bukti_bayar', file)

  busy.value = true
  const res = await invoiceApi.pay(selectedInvoice.value.id_invoice, fd)
  busy.value = false

  if (!res.ok) {
    error.value = res.message
    return
  }

  selectedInvoice.value = null
  await loadData()
}
</script>

<template>
  <div>
    <div class="page-head">
      <h1>Tagihan & Pembayaran</h1>
      <p>Selesaikan pembayaran menggunakan QRIS, Transfer Bank, atau Cash agar pesanan segera diproses Admin.</p>
    </div>

    <div v-if="!invoices.length" class="empty-card">Belum ada tagihan invoice.</div>

    <div v-else class="invoice-list">
      <article v-for="inv in invoices" :key="inv.id_invoice" class="inv-card">
        <div class="inv-top">
          <div>
            <strong>{{ inv.no_dokumen }}</strong>
            <small>Pesanan: {{ inv.pesanan?.no_pesanan }} · {{ inv.pesanan?.proyek?.nama_proyek }}</small>
          </div>
          <span class="status-pill" :class="inv.status">
            {{
              inv.status === 'lunas'
                ? 'Lunas'
                : inv.status === 'menunggu_verifikasi'
                ? 'Menunggu Verifikasi Admin'
                : 'Belum Lunas'
            }}
          </span>
        </div>

        <div class="inv-amounts">
          <div><span>Biaya Sewa</span><strong>{{ rupiah(inv.total_sewa) }}</strong></div>
          <div><span>Klaim Kerusakan</span><strong>{{ rupiah(inv.total_klaim) }}</strong></div>
          <div><span>Total Tagihan</span><strong class="blue">{{ rupiah(inv.total_tagihan) }}</strong></div>
        </div>

        <div class="inv-actions">
          <button class="btn-pdf" @click="downloadPdfFile(`/pdf/invoice/${inv.id_invoice}`, `${inv.no_dokumen}.pdf`)">
            <FileDown :size="15" /> Unduh Invoice PDF
          </button>

          <button
            v-if="inv.status === 'belum_lunas'"
            class="btn-pay"
            @click="openPayModal(inv)"
          >
            Bayar Sekarang
          </button>
        </div>
      </article>
    </div>

    <!-- Modal Pembayaran -->
    <div v-if="selectedInvoice" class="modal-backdrop" @click.self="selectedInvoice = null">
      <div class="modal-box">
        <h3>Pembayaran {{ selectedInvoice.no_dokumen }}</h3>
        <p class="modal-total">Total Tagihan: <strong>{{ rupiah(selectedInvoice.total_tagihan) }}</strong></p>

        <div class="method-tabs">
          <button type="button" :class="{ active: form.metode === 'qris' }" @click="form.metode = 'qris'">
            <QrCode :size="16" /> QRIS
          </button>
          <button type="button" :class="{ active: form.metode === 'transfer' }" @click="form.metode = 'transfer'">
            <Building2 :size="16" /> Transfer Bank
          </button>
          <button type="button" :class="{ active: form.metode === 'cash' }" @click="form.metode = 'cash'">
            <Banknote :size="16" /> Cash
          </button>
        </div>

        <div v-if="form.metode === 'qris'" class="instruction-box">
          <p>Scan kode QRIS resmi perusahaan di bawah ini lalu unggah bukti transaksi:</p>
          <img
            v-if="settings?.qris_image_url"
            :src="settings.qris_image_url"
            alt="QRIS Perusahaan"
            class="qris-preview"
          />
          <div v-else class="qris-placeholder">
            QRIS Placeholder ({{ settings?.account_name || 'PT ScaffoldSync Indonesia' }})
          </div>
        </div>

        <div v-else-if="form.metode === 'transfer'" class="instruction-box">
          <p>Transfer sesuai nominal tagihan ke rekening resmi berikut:</p>
          <div class="bank-card">
            <strong>{{ settings?.bank_name || 'Bank BCA' }}</strong>
            <div class="rek-num">{{ settings?.account_number || '8820192837' }}</div>
            <small>a.n. {{ settings?.account_name || 'PT ScaffoldSync Indonesia' }}</small>
          </div>
        </div>

        <div v-else class="instruction-box">
          <p>Pembayaran tunai (Cash) dilakukan langsung di kantor/gudang atau saat serah terima dengan petugas resmi. Tidak perlu unggah bukti transfer.</p>
        </div>

        <div v-if="['qris', 'transfer'].includes(form.metode)" class="upload-group">
          <label><Upload :size="15" /> Unggah Bukti Pembayaran (JPG, PNG, atau PDF maks. 2MB)</label>
          <input ref="fileRef" type="file" accept="image/jpeg,image/png,application/pdf" />
        </div>

        <div class="note-group">
          <label>Catatan (Opsional)</label>
          <input v-model="form.catatan" type="text" placeholder="Contoh: Transfer a.n. Budi" />
        </div>

        <div v-if="error" class="err-msg">{{ error }}</div>

        <div class="modal-footer">
          <button type="button" class="btn-cancel" @click="selectedInvoice = null">Batal</button>
          <button type="button" class="btn-confirm" :disabled="busy" @click="submitPayment">
            <CheckCircle :size="16" /> {{ busy ? 'Mengirim...' : 'Konfirmasi Pembayaran' }}
          </button>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.page-head { margin-bottom: 20px; }
.page-head h1 { font-size: 1.45rem; margin: 0 0 6px; }
.page-head p { color: #64748b; font-size: 14px; margin: 0; }
.empty-card { background: #fff; padding: 36px; text-align: center; border-radius: 14px; border: 1px solid #e2e8f0; color: #64748b; }

.invoice-list { display: flex; flex-direction: column; gap: 14px; }
.inv-card { background: #fff; border: 1px solid #e2e8f0; border-radius: 14px; padding: 18px; }
.inv-top { display: flex; justify-content: space-between; align-items: flex-start; gap: 12px; margin-bottom: 14px; }
.inv-top strong { display: block; font-size: 16px; }
.inv-top small { color: #64748b; font-size: 13px; }
.status-pill { padding: 4px 12px; border-radius: 999px; font-size: 12px; font-weight: 700; }
.status-pill.belum_lunas { background: #fef3c7; color: #92400e; }
.status-pill.menunggu_verifikasi { background: #dbeafe; color: #1e40af; }
.status-pill.lunas { background: #dcfce7; color: #166534; }

.inv-amounts { display: grid; grid-template-columns: repeat(auto-fit, minmax(150px, 1fr)); gap: 12px; background: #f8fafc; padding: 12px; border-radius: 10px; margin-bottom: 14px; }
.inv-amounts span { display: block; font-size: 12px; color: #64748b; }
.inv-amounts strong { font-size: 15px; }
.inv-amounts strong.blue { color: #1d4ed8; }

.inv-actions { display: flex; flex-wrap: wrap; justify-content: flex-end; gap: 10px; }
.btn-pdf { display: inline-flex; align-items: center; gap: 6px; padding: 8px 14px; border-radius: 9px; border: 1px solid #cbd5e1; background: #fff; font-weight: 600; font-size: 13px; cursor: pointer; }
.btn-pay { padding: 8px 18px; border-radius: 9px; border: none; background: #1d4ed8; color: #fff; font-weight: 600; font-size: 13px; cursor: pointer; }

.modal-backdrop { position: fixed; inset: 0; background: rgba(15,23,42,.55); display: grid; place-items: center; padding: 16px; z-index: 60; }
.modal-box { width: 100%; max-width: 460px; background: #fff; border-radius: 16px; padding: 22px; }
.modal-box h3 { margin: 0 0 4px; }
.modal-total { margin: 0 0 14px; font-size: 14px; color: #475569; }
.method-tabs { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; margin-bottom: 14px; }
.method-tabs button { display: flex; align-items: center; justify-content: center; gap: 6px; padding: 10px; border-radius: 10px; border: 1px solid #cbd5e1; background: #fff; font-weight: 600; font-size: 13px; cursor: pointer; }
.method-tabs button.active { background: #eff6ff; border-color: #1d4ed8; color: #1d4ed8; }

.instruction-box { background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 12px; padding: 14px; margin-bottom: 14px; font-size: 13px; }
.instruction-box p { margin: 0 0 10px; color: #334155; }
.qris-preview { max-width: 190px; display: block; margin: 0 auto; border-radius: 8px; }
.qris-placeholder { height: 140px; border: 2px dashed #cbd5e1; border-radius: 10px; display: grid; place-items: center; color: #64748b; font-weight: 600; text-align: center; padding: 12px; }
.bank-card { background: #fff; padding: 12px; border-radius: 10px; border: 1px solid #cbd5e1; }
.rek-num { font-size: 18px; font-weight: 800; color: #0f172a; margin: 4px 0; letter-spacing: .04em; }

.upload-group, .note-group { display: flex; flex-direction: column; gap: 6px; margin-bottom: 12px; font-size: 13px; }
.upload-group label, .note-group label { font-weight: 600; display: flex; align-items: center; gap: 6px; }
.note-group input { padding: 9px 11px; border: 1px solid #cbd5e1; border-radius: 8px; }
.err-msg { background: #fee2e2; color: #991b1b; padding: 8px 10px; border-radius: 8px; font-size: 12px; margin-bottom: 12px; }
.modal-footer { display: flex; justify-content: flex-end; gap: 10px; }
.btn-cancel { padding: 9px 16px; border-radius: 9px; border: 1px solid #cbd5e1; background: #fff; cursor: pointer; }
.btn-confirm { display: inline-flex; align-items: center; gap: 6px; padding: 9px 16px; border-radius: 9px; border: none; background: #1d4ed8; color: #fff; font-weight: 600; cursor: pointer; }
</style>
