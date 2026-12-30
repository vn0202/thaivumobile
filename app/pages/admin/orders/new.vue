<script setup lang="ts">
import { Trash2 } from 'lucide-vue-next'
const db = useDb(), route = useRoute()
const { busy, run } = useBusy()
const o = reactive<any>({ customer_phone: '', customer_name: '', channel: 'store', fulfillment: 'pickup', shipping_address: '', shipping_fee: null, payment_method: 'cash', voucher_code: '', manual_discount: null, note: '' })
const items = ref<any[]>([]), voucher = ref<number | null>(null), paidNow = ref(false)
const token = crypto.randomUUID()

const line = (i: any) => i.is_gift ? 0 : i.price * i.quantity
const subtotal = computed(() => items.value.reduce((a, i) => a + line(i), 0))
const total = computed(() => subtotal.value - (voucher.value ?? 0) - (o.manual_discount ?? 0) + (o.fulfillment === 'delivery' ? o.shipping_fee ?? 0 : 0))
watch([subtotal, () => o.voucher_code, () => o.customer_phone], () => { voucher.value = null })
watch(() => o.fulfillment, v => { if (v === 'delivery') paidNow.value = false })

async function search(t: string) {
  const words = slugify(t).split('-').filter(Boolean)
  const hit = (s: string) => { const x = slugify(s); return words.every(w => x.includes(w)) }
  let byImei: string[] = []
  if (/^\d{4,}$/.test(t)) byImei = (await q<any[]>(db.from('device_private').select('device_id').or(`imei.like.*${t}*,imei2.like.*${t}*`).eq('in_stock', true).limit(20))).map(x => x.device_id)
  const [used, variants, fresh] = await Promise.all([
    qAll(() => db.from('v_used_devices').select('*').eq('status', 'available').order('device_id')),
    qAll(() => db.from('v_variants').select('*').eq('in_stock', true).order('variant_id')),
    byImei.length ? q<any[]>(db.from('devices').select('id,code,variant_id,condition').in('id', byImei).eq('status', 'available').eq('condition', 'new')) : []])
  const inCart = new Set(items.value.map(i => i.device_id).filter(Boolean))
  const out: any[] = []
  for (const d of used) {
    const name = `${d.product_name} ${variantLabel(d)}`
    if (!inCart.has(d.device_id) && (byImei.includes(d.device_id) || hit(`${name} ${d.code} cu`)))
      out.push({ id: d.device_id, device_id: d.device_id, name, price: d.sale_price, label: `${name} · máy cũ ${gradeText(d.grade)}`, hint: `${d.code} · ${d.battery_percent ? 'pin ' + d.battery_percent + '% · ' : ''}${money(d.sale_price)}`, sub: `${d.code} · máy cũ ${gradeText(d.grade)}`, max: 1 })
  }
  for (const v of variants) {
    const name = `${v.product_name} ${variantLabel(v)}`.trim(), serial = v.tracking === 'serial'
    const own = fresh.find(x => x.variant_id === v.variant_id)
    if (own && !inCart.has(own.id)) out.unshift({ id: own.id, device_id: own.id, name, price: v.sale_price, label: `${name} · máy mới`, hint: `${own.code} · ${money(v.sale_price)}`, sub: `${own.code} · máy mới`, max: 1 })
    else if (hit(`${name} ${v.sku} moi`)) out.push({ id: v.variant_id, variant_id: v.variant_id, name, price: v.sale_price, label: serial ? `${name} · máy mới` : name, hint: `Còn ${v.available_qty} · ${money(v.sale_price)}`, sub: serial ? 'Máy mới, tự chọn máy trong kho' : 'Phụ kiện', max: Math.min(10, v.available_qty) })
  }
  return out.slice(0, 40)
}
function add(i: any) {
  const same = items.value.find(x => x.id === i.id && !x.is_gift)
  if (same) same.quantity = Math.min(same.max, same.quantity + 1)
  else items.value.push({ ...i, quantity: 1, is_gift: false })
}
async function findCustomer() {
  const p = o.customer_phone.replace(/\D/g, '').replace(/^84(?=\d{9,})/, '0')
  if (p.length < 10) return
  const { data } = await db.from('customers').select('name,address').eq('phone', p).maybeSingle()
  if (data) { o.customer_name ||= data.name; o.shipping_address ||= data.address ?? '' }
}
const checkVoucher = () => run(async () => { voucher.value = await q(db.rpc('staff_check_voucher', { p_code: o.voucher_code, p_phone: o.customer_phone, p_subtotal: subtotal.value })) })
const submit = () => run(async () => {
  if (!items.value.length) throw new Error('Chưa chọn sản phẩm nào')
  const r = await q(db.rpc('staff_create_order', { p: { ...o, client_token: token, items: items.value.map(({ device_id, variant_id, quantity, is_gift }) => ({ device_id, variant_id, quantity, is_gift })) } }))
  // Đơn đã tạo. Nếu bước sau lỗi, mở trang chi tiết để làm tiếp chứ không tạo lại đơn.
  try {
    if (paidNow.value) {
      if (r.total > 0) await q(db.rpc('add_payment', { p_order: r.id, p_kind: 'payment', p_method: o.payment_method === 'cod' ? 'cash' : o.payment_method, p_amount: r.total }))
      await q(db.rpc('complete_order', { p_order: r.id }))
    }
    toast(paidNow.value ? `Đã bán xong đơn ${r.code}` : `Đã tạo đơn ${r.code}`)
  } catch (e: any) { toast(`Đã tạo đơn ${r.code} nhưng chưa hoàn tất: ${e.message}`, false) }
  await navigateTo(`/admin/orders/${r.id}`)
})
onMounted(() => run(async () => {
  const s = await q(db.from('settings').select('value').eq('key', 'order_rules').maybeSingle())
  o.shipping_fee = s?.value?.shipping_fee ?? 0
  if (route.query.device) {
    const d = await q(db.from('v_used_devices').select('*').eq('device_id', route.query.device).eq('status', 'available').maybeSingle())
    if (d) add({ id: d.device_id, device_id: d.device_id, name: `${d.product_name} ${variantLabel(d)}`, price: d.sale_price, sub: `${d.code} · máy cũ ${gradeText(d.grade)}`, max: 1 })
  }
}))
</script>
<template>
  <h1>Tạo đơn</h1>
  <form class="cols" @submit.prevent="submit">
    <div class="stack">
      <section class="card stack"><h2>Sản phẩm</h2>
        <UiPicker :search="search" placeholder="Tìm tên máy, mã máy, IMEI, phụ kiện" @pick="add" />
        <p v-if="!items.length" class="muted">Tìm và chọn sản phẩm ở ô trên.</p>
        <div v-for="(i, n) in items" :key="n" class="item">
          <div class="grow"><div class="strong wrap">{{ i.name }}</div><div class="small muted">{{ i.sub }}</div>
            <label class="check small"><input v-model="i.is_gift" type="checkbox">Quà tặng</label></div>
          <input v-if="i.max > 1" v-model.number="i.quantity" type="number" min="1" :max="i.max" required aria-label="Số lượng" class="qty">
          <div class="num strong">{{ money(line(i)) }}</div>
          <button type="button" class="btn icon" aria-label="Bỏ sản phẩm" @click="items.splice(n, 1)"><Trash2 /></button>
        </div></section>
      <section class="card stack"><h2>Khách hàng</h2><div class="grid">
        <label class="field"><span>Số điện thoại *</span><input v-model.trim="o.customer_phone" type="tel" required @change="findCustomer"></label>
        <label class="field"><span>Tên khách *</span><input v-model.trim="o.customer_name" required></label>
        <label class="field"><span>Kênh bán</span><select v-model="o.channel"><option v-for="c in options(CHANNEL).filter(x => x.value !== 'web')" :key="c.value" :value="c.value">{{ c.text }}</option></select></label>
        <label class="field"><span>Nhận hàng</span><select v-model="o.fulfillment"><option value="pickup">Tại shop</option><option value="delivery">Giao tận nơi</option></select></label>
        <template v-if="o.fulfillment === 'delivery'"><label class="field full"><span>Địa chỉ giao *</span><input v-model.trim="o.shipping_address" required></label>
          <label class="field"><span>Phí ship</span><UiMoney v-model="o.shipping_fee" /></label></template>
        <label class="field full"><span>Ghi chú</span><input v-model.trim="o.note"></label></div></section>
    </div>
    <aside class="card stack"><h2>Thanh toán</h2>
      <label class="field"><span>Hình thức</span><select v-model="o.payment_method"><option value="cash">Tiền mặt</option><option value="bank_transfer">Chuyển khoản</option><option value="card">Thẻ</option><option v-if="o.fulfillment === 'delivery'" value="cod">COD</option></select></label>
      <div class="field"><label for="voucher" class="small muted">Mã giảm giá</label><div class="row"><input id="voucher" v-model.trim="o.voucher_code" class="grow" style="text-transform: uppercase"><button type="button" class="btn" :disabled="busy || !o.voucher_code || !items.length" @click="checkVoucher">Kiểm tra</button></div></div>
      <label class="field"><span>Giảm thêm</span><UiMoney v-model="o.manual_discount" /></label>
      <dl class="dl"><dt>Tạm tính</dt><dd>{{ money(subtotal) }}</dd>
        <template v-if="o.voucher_code"><dt>Mã giảm giá</dt><dd>{{ voucher == null ? 'Tính khi tạo đơn' : '-' + money(voucher) }}</dd></template>
        <template v-if="o.manual_discount"><dt>Giảm thêm</dt><dd>-{{ money(o.manual_discount) }}</dd></template>
        <template v-if="o.fulfillment === 'delivery'"><dt>Phí ship</dt><dd>{{ money(o.shipping_fee ?? 0) }}</dd></template>
        <dt class="total">Tổng</dt><dd class="total">{{ money(total) }}</dd></dl>
      <label v-if="o.fulfillment === 'pickup'" class="check"><input v-model="paidNow" type="checkbox"><span>Khách đã trả đủ và nhận hàng</span></label>
      <button class="btn primary" :disabled="busy || !items.length">{{ busy ? 'Đang xử lý...' : paidNow ? 'Bán hàng' : 'Tạo đơn, giữ hàng' }}</button></aside>
  </form>
</template>
<style scoped>
.item { display: flex; align-items: center; gap: 12px; padding-top: 12px; border-top: 1px solid var(--line); }
.item .check { min-height: 28px; }
input.qty { width: 72px; }
</style>
