<script setup lang="ts">
import { ExternalLink, Trash2 } from 'lucide-vue-next'
const db = useDb(), id = String(useRoute().params.id), { isAdmin } = useSession()
const { busy, run } = useBusy()
const d = ref<any>(null), m = ref<any>(null), images = ref<string[]>([]), costs = ref<any[]>([]), margin = ref<any>(null), orders = ref<any[]>([])
const cost = reactive<any>({ kind: 'repair', amount: null, note: '' })
const locked = computed(() => ['reserved', 'sold'].includes(d.value?.status))
const totalCost = computed(() => costs.value.reduce((a, c) => a + c.amount, 0))
const moves: Record<string, [string, string][]> = {
  inspecting: [['available', 'Đưa lên bán'], ['broken', 'Đánh dấu hỏng'], ['supplier_returned', 'Trả nhà cung cấp']],
  available: [['inspecting', 'Tạm ngừng bán']], broken: [['inspecting', 'Kiểm tra lại'], ['supplier_returned', 'Trả nhà cung cấp']], supplier_returned: [['inspecting', 'Nhận lại vào kho']]
}
async function load() {
  const x = await q(db.from('devices').select('*, variant:product_variants(price,color,ram_gb,storage_gb,product:products(name)), device_private(*), device_images(image_url,sort_order)').eq('id', id).maybeSingle())
  if (!x) throw new Error('Không tìm thấy máy')
  d.value = x
  const p = x.device_private ?? {}
  m.value = { ...emptyDevice(), ...Object.fromEntries(Object.keys(emptyDevice()).filter(k => k in x).map(k => [k, x[k]])), imei: p.imei ?? '', imei2: p.imei2 ?? '', serial: p.serial ?? '', private_note: p.note ?? '', inspection: { ...x.inspection } }
  images.value = [...x.device_images].sort((a: any, b: any) => a.sort_order - b.sort_order).map((i: any) => i.image_url)
  orders.value = await q(db.from('order_items').select('id,returned_at,order:orders(id,code,status,customer_name,completed_at)').eq('device_id', id))
  if (isAdmin.value) {
    costs.value = await q(db.from('device_costs').select('*').eq('device_id', id).order('created_at'))
    margin.value = await q(db.from('v_device_margin').select('*').eq('device_id', id).maybeSingle())
  }
}
onMounted(() => run(load))
async function persist() {
  const { imei, imei2, serial, private_note, cost_price, supplier_id, ...rest } = devicePayload(m.value)
  if (rest.warranty_months == null) rest.warranty_months = d.value.warranty_months
  if (rest.warranty_type == null) rest.warranty_type = d.value.warranty_type
  if (locked.value) { delete rest.variant_id; delete rest.condition }
  await q(db.from('devices').update(rest).eq('id', id))
  await q(db.from('device_private').update({ imei, imei2, serial, note: private_note }).eq('device_id', id))
  const old = [...d.value.device_images].sort((a: any, b: any) => a.sort_order - b.sort_order).map((i: any) => i.image_url)
  if (JSON.stringify(old) !== JSON.stringify(images.value)) {
    await q(db.from('device_images').delete().eq('device_id', id))
    if (images.value.length) await q(db.from('device_images').insert(images.value.map((image_url, sort_order) => ({ device_id: id, image_url, sort_order }))))
  }
}
const save = () => run(async () => { await persist(); await load() }, 'Đã lưu')
const move = (status: string) => run(async () => { await persist(); await q(db.from('devices').update({ status }).eq('id', id)); await load() }, 'Đã cập nhật trạng thái')
const addCost = () => run(async () => { await q(db.from('device_costs').insert({ device_id: id, ...cost, note: cost.note || null })); Object.assign(cost, { kind: 'repair', amount: null, note: '' }); await load() }, 'Đã thêm chi phí')
const dropCost = (c: any) => { if (confirm(`Xóa khoản ${money(c.amount)}?`)) run(async () => { await q(db.from('device_costs').delete().eq('id', c.id)); await load() }, 'Đã xóa') }
const remove = () => { if (confirm('Xóa máy này khỏi kho? Chỉ nên xóa khi nhập nhầm.')) run(async () => { await q(db.from('devices').delete().eq('id', id)); await navigateTo('/admin/devices') }, 'Đã xóa máy') }
</script>
<template>
  <p v-if="!d" class="empty">{{ busy ? 'Đang tải...' : 'Không tìm thấy máy' }}</p>
  <template v-else>
    <div class="head"><div><div class="row"><h1>{{ d.variant.product.name }} {{ variantLabel(d.variant) }}</h1><UiTag :of="DEVICE_STATUS" :value="d.status" /></div><p class="muted small">{{ d.code }} · {{ d.condition === 'new' ? 'Máy mới' : 'Máy cũ' }} · nhập {{ dateOnly(d.created_at) }}</p></div>
      <div class="row"><NuxtLink v-if="d.status === 'available' && d.condition === 'used'" class="btn" :to="`/may/${d.code}`" target="_blank">Xem trên web<ExternalLink /></NuxtLink><NuxtLink v-if="d.status === 'available' && d.condition === 'used'" class="btn primary" :to="`/admin/orders/new?device=${id}`">Bán máy này</NuxtLink>
        <button v-for="[s, t] in moves[d.status] ?? []" :key="s" class="btn" :class="{ primary: s === 'available' }" :disabled="busy" @click="move(s)">{{ t }}</button></div></div>
    <p v-if="locked" class="note">{{ d.status === 'sold' ? 'Máy đã bán.' : 'Máy đang được giữ cho đơn hàng.' }} Trạng thái chỉ đổi được từ đơn hàng.</p>
    <div class="cols">
      <form class="card stack" @submit.prevent="save"><DeviceForm v-model="m" mode="edit" /><div class="field"><span>Ảnh thật của máy</span><UiImages v-model="images" folder="devices" /></div>
        <div class="row between"><button class="btn primary" :disabled="busy">Lưu thay đổi</button><button v-if="isAdmin && !orders.length" type="button" class="btn danger" :disabled="busy" @click="remove">Xóa máy</button></div></form>
      <div class="stack">
        <section v-if="isAdmin" class="card stack tight"><h2>Giá vốn</h2>
          <div v-for="c in costs" :key="c.id" class="row between"><span>{{ COST_KIND[c.kind]?.text }}<span v-if="c.note" class="muted"> · {{ c.note }}</span></span><span class="row">{{ money(c.amount) }}<button class="btn icon" aria-label="Xóa chi phí" @click="dropCost(c)"><Trash2 /></button></span></div>
          <p v-if="!costs.some(c => c.kind === 'purchase')" class="note">Chưa nhập giá mua, lãi sẽ tính sai.</p>
          <dl class="dl"><dt class="strong">Tổng vốn</dt><dd class="strong">{{ money(totalCost) }}</dd><template v-if="margin"><dt>Giá bán sau sale</dt><dd>{{ money(margin.sale_price) }}</dd><dt>Lãi dự kiến</dt><dd class="strong" :class="{ neg: margin.margin < 0 }">{{ money(margin.margin) }}</dd></template></dl>
          <form class="grid" @submit.prevent="addCost"><label class="field"><span>Thêm chi phí</span><select v-model="cost.kind"><option v-for="o in options(COST_KIND)" :key="o.value" :value="o.value" :disabled="o.value === 'purchase' && costs.some(c => c.kind === 'purchase')">{{ o.text }}</option></select></label>
            <label class="field"><span>Số tiền</span><UiMoney v-model="cost.amount" required /></label><label class="field full"><span>Ghi chú</span><input v-model.trim="cost.note" placeholder="Thay pin..."></label><button class="btn" :disabled="busy">Thêm</button></form></section>
        <section v-if="orders.length" class="card stack tight"><h2>Đơn hàng</h2><div v-for="o in orders" :key="o.id" class="row between"><span><NuxtLink :to="`/admin/orders/${o.order.id}`">{{ o.order.code }}</NuxtLink> · {{ o.order.customer_name }}</span><span v-if="o.returned_at" class="tag red">Đã trả</span><UiTag v-else :of="ORDER_STATUS" :value="o.order.status" /></div></section>
      </div></div>
  </template>
</template>
