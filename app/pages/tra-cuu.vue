<script setup lang="ts">
const route = useRoute()
useSeoMeta({ title: 'Tra cứu đơn hàng, bảo hành - Thái Vũ Mobile', description: 'Xem tình trạng đơn hàng và hạn bảo hành máy đã mua tại Thái Vũ Mobile.' })
const tab = computed({ get: () => route.query.muc === 'bao-hanh' ? 'bao-hanh' : '', set: v => { navigateTo({ query: { muc: v || undefined } }, { replace: true }) } })
const f = reactive({ code: '', imei: '', phone: '' }), busy = ref(false), failed = ref(''), order = ref<any>(null), warranties = ref<any[]>([])
watch(tab, () => { failed.value = ''; order.value = null; warranties.value = [] })
async function find() {
  failed.value = ''; order.value = null; warranties.value = []
  if (!(tab.value ? f.imei : f.code)) { failed.value = tab.value ? 'Nhập IMEI hoặc serial của máy' : 'Nhập mã đơn hàng'; return }
  if (phoneError(f.phone)) { failed.value = phoneError(f.phone); return }
  busy.value = true
  try { if (tab.value) warranties.value = await api('/api/warranty', { imei: f.imei, phone: f.phone }); else order.value = await api('/api/track', { code: f.code, phone: f.phone }) }
  catch (e: any) { failed.value = e.message } finally { busy.value = false }
}
</script>
<template>
  <div class="wrap page lookup">
    <h1>Tra cứu</h1>
    <FilterChips v-model="tab" label="Tra cứu gì" :items="[{ value: '', text: 'Đơn hàng' }, { value: 'bao-hanh', text: 'Bảo hành' }]" />
    <form class="fields" novalidate @submit.prevent="find">
      <TextField v-if="tab" key="imei" v-model.trim="f.imei" label="IMEI hoặc serial" hint="Bấm *#06# trên máy để xem IMEI" autocomplete="off" maxlength="40" />
      <TextField v-else key="code" v-model.trim="f.code" label="Mã đơn hàng" placeholder="TV-000245" autocomplete="off" autocapitalize="characters" maxlength="30" />
      <TextField v-model.trim="f.phone" label="Số điện thoại lúc mua" type="tel" inputmode="tel" autocomplete="tel" maxlength="16" />
      <BaseButton type="submit" :disabled="busy">{{ busy ? 'Đang tìm...' : 'Xem' }}</BaseButton>
    </form>
    <div aria-live="polite">
      <p v-if="failed" class="error">{{ failed }}</p>
      <section v-if="order" class="result">
        <h3>Đơn {{ order.code }}</h3>
        <p class="state">{{ ORDER_STATUS[order.status]?.text }}</p>
        <p class="muted">Đặt lúc {{ dateTime(order.created_at) }}<template v-if="order.tracking_code">. Vận đơn {{ [order.carrier, order.tracking_code].filter(Boolean).join(' ') }}</template></p>
        <dl><div v-for="(i, n) in order.items" :key="n"><dt>{{ i.name }} <span class="muted">{{ i.variant }}{{ i.quantity > 1 ? ` x${i.quantity}` : '' }}</span></dt><dd>{{ money(i.unit_price * i.quantity) }}</dd></div>
          <div class="total"><dt>Tổng</dt><dd>{{ money(order.total) }}</dd></div><div v-if="order.paid"><dt>Đã trả</dt><dd>{{ money(order.paid) }}</dd></div></dl>
      </section>
      <section v-for="(w, n) in warranties" :key="n" class="result">
        <h3>{{ w.product_name }}</h3><p class="muted">{{ w.variant_name }}</p>
        <p class="state">{{ w.is_valid ? 'Còn bảo hành' : 'Hết bảo hành' }}</p>
        <p>{{ w.type === 'shop' ? 'Bảo hành tại shop' : 'Bảo hành của hãng' }}, từ {{ dateOnly(w.start_date) }} đến {{ dateOnly(w.end_date) }}.</p>
      </section>
    </div>
  </div>
</template>
<style scoped>
.lookup { max-width: 800px; display: flex; flex-direction: column; gap: 24px; }
form { align-items: flex-start; } form .base-btn { min-height: 50px; margin-top: 29px; }
.result { padding: clamp(20px, 4vw, 32px); border-radius: 24px; background: var(--brand-soft); } .result + .result { margin-top: 16px; }
.state { margin: 8px 0; font: 700 26px/1.3 var(--display); color: var(--brand); }
dl { margin-top: 16px; } dl div { display: flex; justify-content: space-between; gap: 16px; padding: 10px 0; border-top: 1px solid color-mix(in srgb, var(--brand) 18%, white); } dd { font-weight: 600; white-space: nowrap; } .total { font-size: 18px; font-weight: 700; }
@media (max-width: 620px) { form .base-btn { width: 100%; margin-top: 0; } }
</style>
