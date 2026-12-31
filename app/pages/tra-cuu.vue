<script setup lang="ts">
const route = useRoute()
useSeoMeta({ title: 'Tra cứu đơn hàng, bảo hành - Thái Vũ Mobile', description: 'Xem tình trạng đơn hàng và hạn bảo hành máy đã mua tại Thái Vũ Mobile.' })
const tab = computed({ get: () => route.query.muc === 'bao-hanh' ? 'bao-hanh' : '', set: v => { navigateTo({ query: { muc: v || undefined } }, { replace: true }) } })
const { hotline, tel } = useSite()
const f = reactive({ code: String(route.query.don ?? '').slice(0, 30), imei: '', phone: '' }), busy = ref(false), failed = ref(''), order = ref<any>(null), warranties = ref<any[]>([])
watch(tab, () => { failed.value = ''; order.value = null; warranties.value = [] })
/** Các bước của đơn; đơn hủy hoặc trả hàng thì không vẽ. "Đang giao" chỉ có ở đơn giao tận nơi. */
const steps = computed(() => {
  const o = order.value, all = ['pending', 'confirmed', 'shipping', 'completed']
  if (!o || !all.includes(o.status)) return []
  const text: Record<string, string> = { pending: 'Đã đặt', confirmed: 'Shop xác nhận', shipping: 'Đang giao', completed: 'Đã nhận hàng' }
  return all.filter(k => k !== 'shipping' || o.status === 'shipping' || o.carrier || o.tracking_code).map(k => ({ text: text[k], ok: all.indexOf(k) <= all.indexOf(o.status) }))
})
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
  <div class="sheet form-page"><div class="wrap page">
    <BreadCrumb :items="[['Trang chủ', '/'], ['Tra cứu']]" />
    <h1>Tra cứu</h1>
    <div class="duo"><div class="main">
    <section class="box">
    <FilterChips v-model="tab" label="Tra cứu gì" :items="[{ value: '', text: 'Đơn hàng' }, { value: 'bao-hanh', text: 'Bảo hành' }]" />
    <form class="fields" novalidate @submit.prevent="find">
      <TextField v-if="tab" key="imei" v-model.trim="f.imei" label="IMEI hoặc serial" hint="Bấm *#06# trên máy để xem IMEI" autocomplete="off" maxlength="40" />
      <TextField v-else key="code" v-model.trim="f.code" label="Mã đơn hàng" placeholder="TV-000245" autocomplete="off" autocapitalize="characters" maxlength="30" />
      <TextField v-model.trim="f.phone" label="Số điện thoại lúc mua" type="tel" inputmode="tel" autocomplete="tel" maxlength="16" />
      <BaseButton type="submit" :disabled="busy">{{ busy ? 'Đang tìm...' : 'Xem' }}</BaseButton>
    </form>
    <p v-if="failed" class="error" role="alert">{{ failed }}</p>
    </section>
    <div aria-live="polite" class="results">
      <section v-if="order" class="box result">
        <h2>Đơn {{ order.code }}</h2>
        <p class="state">{{ ORDER_STATUS[order.status]?.text }}</p>
        <ol v-if="steps.length"><li v-for="x in steps" :key="x.text" :class="{ ok: x.ok }">{{ x.text }}</li></ol>
        <p class="muted">Đặt lúc {{ dateTime(order.created_at) }}<template v-if="order.tracking_code">. Vận đơn {{ [order.carrier, order.tracking_code].filter(Boolean).join(' ') }}</template></p>
        <dl><div v-for="(i, n) in order.items" :key="n"><dt>{{ i.name }} <span class="muted">{{ i.variant }}{{ i.quantity > 1 ? ` x${i.quantity}` : '' }}</span></dt><dd>{{ money(i.unit_price * i.quantity) }}</dd></div>
          <div class="total"><dt>Tổng</dt><dd>{{ money(order.total) }}</dd></div><div v-if="order.paid"><dt>Đã trả</dt><dd>{{ money(order.paid) }}</dd></div></dl>
      </section>
      <section v-for="(w, n) in warranties" :key="n" class="box result">
        <h2>{{ w.product_name }}</h2><p class="muted">{{ w.variant_name }}</p>
        <p class="state">{{ w.is_valid ? 'Còn bảo hành' : 'Hết bảo hành' }}</p>
        <p>{{ w.type === 'shop' ? 'Bảo hành tại shop' : 'Bảo hành của hãng' }}, từ {{ dateOnly(w.start_date) }} đến {{ dateOnly(w.end_date) }}.</p>
      </section>
    </div>
    </div>
    <div class="side">
      <section class="box"><h2>{{ tab ? 'IMEI ở đâu?' : 'Mã đơn ở đâu?' }}</h2>
        <p v-if="tab">Bấm *#06# như gọi điện, máy sẽ hiện IMEI 15 số. Với iPad, laptop thì dùng số serial trong phần Giới thiệu của máy.</p>
        <p v-else>Mã đơn hiện ra ngay khi đặt xong, có dạng TV-000245. Nhập đúng số điện thoại đã dùng lúc mua.</p>
        <p v-if="hotline" class="call">Không tìm thấy? Gọi <a :href="tel">{{ hotline }}</a></p></section>
      <StoreBox />
    </div></div>
  </div></div>
</template>
<style scoped>
form { align-items: flex-start; margin-top: 18px; } form .base-btn { min-height: 50px; margin-top: 29px; } .error { margin-top: 14px; }
.results { display: grid; gap: 14px; } .results:empty { display: none; }
.side { display: grid; gap: 14px; } .side p + p { margin-top: 10px; } .call a { font-weight: 600; }
.result h2 { margin-bottom: 0; }
.state { margin: 4px 0 10px; font: 700 24px/1.3 var(--display); color: var(--brand); }
ol { display: flex; margin: 16px 0; padding: 0; list-style: none; } li { flex: 1; position: relative; padding-top: 24px; font-size: 14px; color: var(--muted); text-align: center; }
li::before { content: ''; position: absolute; z-index: 1; top: 0; left: calc(50% - 8px); width: 16px; height: 16px; border-radius: 50%; background: #c9ccd6; }
li + li::after { content: ''; position: absolute; top: 7px; right: 50%; width: 100%; height: 2px; background: #c9ccd6; }
li.ok { color: var(--ink); font-weight: 600; } li.ok::before, li.ok::after { background: #1a8a4a; }
dl { margin-top: 14px; } dl div { display: flex; justify-content: space-between; gap: 16px; padding: 10px 0; border-top: 1px solid var(--line); } dd { font-weight: 600; white-space: nowrap; } .total { font-size: 18px; font-weight: 700; } .total dd { color: var(--brand); }
@media (max-width: 620px) { form .base-btn { width: 100%; margin-top: 0; } li { font-size: 13px; } }
</style>
