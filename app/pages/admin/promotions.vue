<script setup lang="ts">
import { X } from 'lucide-vue-next'
const db = useDb(), { busy, run } = useBusy()
const tab = ref<'sale' | 'voucher'>('sale'), sales = ref<any[]>([]), vouchers = ref<any[]>([]), used = ref<Record<string, number>>({}), cats = ref<any[]>([]), products = ref<any[]>([]), f = ref<any>(null), targets = ref<any[]>([])
const TARGET = 'id,category_id,product_id,variant_id,device_id,category:categories(name),product:products(name),variant:product_variants(color,ram_gb,storage_gb,product:products(name)),device:devices(code)'
async function load() {
  [sales.value, vouchers.value, cats.value] = await Promise.all([q(db.from('promotions').select(`*,promotion_items(${TARGET})`).order('created_at', { ascending: false })), q(db.from('vouchers').select('*').order('created_at', { ascending: false })), q(db.from('categories').select('id,name').order('sort_order'))])
  products.value = await qAll(() => db.from('products').select('id,name').order('id'))
  const o = await qAll(() => db.from('orders').select('voucher_id').not('voucher_id', 'is', null).neq('status', 'cancelled').order('id'))
  used.value = o.reduce((a, x) => { a[x.voucher_id] = (a[x.voucher_id] ?? 0) + 1; return a }, {})
}
onMounted(() => run(load))
const state = (x: any) => !x.is_active ? { text: 'Đã tắt', tone: '' } : new Date(x.ends_at) <= new Date() ? { text: 'Đã hết hạn', tone: '' } : new Date(x.starts_at) > new Date() ? { text: 'Sắp chạy', tone: 'amber' } : { text: 'Đang chạy', tone: 'green' }
const value = (x: any) => x.discount_type === 'percent' ? `${x.value}%${x.max_discount ? `, tối đa ${money(x.max_discount)}` : ''}` : money(x.value)
const targetName = (t: any) => t.label ?? (t.category ? `Danh mục ${t.category.name}` : t.product?.name ?? (t.device ? `Máy ${t.device.code}` : `${t.variant?.product.name} ${variantLabel(t.variant)}`))
function edit(kind: 'sale' | 'voucher', x?: any) {
  const common = { discount_type: 'percent', value: null, max_discount: null, starts_at: new Date().toISOString(), ends_at: '', is_active: true }
  const row = x ? { ...x } : kind === 'sale' ? { name: '', applies_to: 'all', ...common } : { code: '', min_order: null, usage_limit: null, per_phone_limit: 1, ...common, discount_type: 'amount' }
  targets.value = [...row.promotion_items ?? []]; delete row.promotion_items; delete row.created_at
  f.value = { kind, old: x, row: { ...row, starts_at: toLocalInput(row.starts_at), ends_at: toLocalInput(row.ends_at) } }
}
async function searchTarget(t: string) {
  const w = slugify(t).split('-').filter(Boolean), hit = (s: string) => w.every(x => slugify(s).includes(x))
  const devices = /^m?\d+$/i.test(t) ? await q<any[]>(db.from('devices').select('id,code').ilike('code', `%${t}%`).in('status', ['inspecting', 'available']).limit(10)) : []
  return [...cats.value.filter(c => hit(c.name)).map(c => ({ id: 'c' + c.id, label: `Danh mục ${c.name}`, category_id: c.id })), ...products.value.filter(p => hit(p.name)).slice(0, 20).map(p => ({ id: 'p' + p.id, label: p.name, hint: 'Mọi phiên bản', product_id: p.id })), ...devices.map(d => ({ id: 'd' + d.id, label: `Máy ${d.code}`, device_id: d.id }))]
}
const key = (t: any) => t.category_id ?? t.product_id ?? t.variant_id ?? t.device_id
const addTarget = (t: any) => { if (!targets.value.some(x => key(x) === key(t))) targets.value.push({ ...t, id: undefined }) }
const save = () => run(async () => {
  const { id, ...row } = f.value.row, table = f.value.kind === 'sale' ? 'promotions' : 'vouchers'
  Object.assign(row, { starts_at: fromLocalInput(row.starts_at), ends_at: fromLocalInput(row.ends_at) })
  if (row.ends_at <= row.starts_at) throw new Error('Ngày kết thúc phải sau ngày bắt đầu')
  if (row.discount_type === 'amount') row.max_discount = null
  if (f.value.kind === 'voucher') { row.code = row.code.toUpperCase(); row.min_order ??= 0; row.usage_limit ||= null; row.per_phone_limit ||= null }
  else if (!targets.value.length) throw new Error('Chọn ít nhất một danh mục hoặc sản phẩm được giảm')
  const pid = id ?? (await q(db.from(table).insert(row).select('id').single())).id
  if (id) await q(db.from(table).update(row).eq('id', id))
  if (f.value.kind === 'sale') {
    f.value.row.id = pid // lỗi ở bước dưới rồi bấm lưu lại thì sửa tiếp, không tạo thêm chương trình
    const gone = (f.value.old?.promotion_items ?? []).filter((o: any) => !targets.value.some(t => t.id === o.id)).map((o: any) => o.id)
    if (gone.length) await q(db.from('promotion_items').delete().in('id', gone))
    const add = targets.value.filter(t => !t.id).map(({ category_id = null, product_id = null, variant_id = null, device_id = null }) => ({ promotion_id: pid, category_id, product_id, variant_id, device_id }))
    if (add.length) await q(db.from('promotion_items').insert(add))
  }
  f.value = null; await load()
}, 'Đã lưu')
const remove = () => { if (confirm('Xóa ưu đãi này?')) run(async () => { await q(db.from(f.value.kind === 'sale' ? 'promotions' : 'vouchers').delete().eq('id', f.value.row.id)); f.value = null; await load() }, 'Đã xóa') }
</script>
<template>
  <div class="head"><h1>Ưu đãi</h1><button class="btn primary" @click="edit(tab)">{{ tab === 'sale' ? 'Tạo chương trình sale' : 'Tạo mã giảm giá' }}</button></div>
  <div class="tabs"><button :class="{ on: tab === 'sale' }" @click="tab = 'sale'">Chương trình sale</button><button :class="{ on: tab === 'voucher' }" @click="tab = 'voucher'">Mã giảm giá</button></div>
  <div v-if="tab === 'sale'" class="table-wrap"><table><thead><tr><th>Chương trình</th><th>Mức giảm</th><th>Áp dụng</th><th>Thời gian</th><th>Trạng thái</th></tr></thead><tbody><tr v-for="x in sales" :key="x.id" class="link" @click="edit('sale', x)"><td><button class="aslink strong" @click.stop="edit('sale', x)">{{ x.name }}</button></td><td>{{ value(x) }}</td><td>{{ x.promotion_items.map(targetName).join(', ') || 'Chưa chọn' }}<div v-if="x.applies_to !== 'all'" class="small muted">Chỉ {{ x.applies_to === 'new' ? 'máy mới' : 'máy cũ' }}</div></td><td class="small">{{ dateTime(x.starts_at) }}<br>{{ dateTime(x.ends_at) }}</td><td><span class="tag" :class="state(x).tone">{{ state(x).text }}</span></td></tr></tbody></table><p v-if="!sales.length" class="empty">Chưa có chương trình nào</p></div>
  <div v-else class="table-wrap"><table><thead><tr><th>Mã</th><th>Mức giảm</th><th class="num">Đơn tối thiểu</th><th class="num">Đã dùng</th><th>Hết hạn</th><th>Trạng thái</th></tr></thead><tbody><tr v-for="x in vouchers" :key="x.id" class="link" @click="edit('voucher', x)"><td><button class="aslink strong" @click.stop="edit('voucher', x)">{{ x.code }}</button></td><td>{{ value(x) }}</td><td class="num">{{ money(x.min_order) }}</td><td class="num">{{ used[x.id] ?? 0 }}{{ x.usage_limit ? '/' + x.usage_limit : '' }}</td><td class="small">{{ dateTime(x.ends_at) }}</td><td><span class="tag" :class="state(x).tone">{{ state(x).text }}</span></td></tr></tbody></table><p v-if="!vouchers.length" class="empty">Chưa có mã nào</p></div>
  <UiModal v-if="f" :title="f.kind === 'sale' ? 'Chương trình sale' : 'Mã giảm giá'" @close="f = null"><form class="stack" @submit.prevent="save"><div class="grid">
    <label v-if="f.kind === 'sale'" class="field full"><span>Tên chương trình *</span><input v-model.trim="f.row.name" required placeholder="Sale Tết"></label><label v-else class="field full"><span>Mã *</span><input v-model.trim="f.row.code" required pattern="[A-Za-z0-9_\-]{3,30}" title="3 đến 30 chữ không dấu, số, gạch" style="text-transform: uppercase" placeholder="TET200"></label>
    <label class="field"><span>Giảm theo</span><select v-model="f.row.discount_type" @change="f.row.value = null"><option value="percent">Phần trăm</option><option value="amount">Số tiền</option></select></label>
    <label class="field"><span>Mức giảm *</span><input v-if="f.row.discount_type === 'percent'" v-model.number="f.row.value" type="number" min="1" max="100" required placeholder="%"><UiMoney v-else v-model="f.row.value" required /></label>
    <label v-if="f.row.discount_type === 'percent'" class="field"><span>Giảm tối đa</span><UiMoney v-model="f.row.max_discount" placeholder="Không giới hạn" /></label>
    <label v-if="f.kind === 'sale'" class="field"><span>Loại hàng</span><select v-model="f.row.applies_to"><option value="all">Mới và cũ</option><option value="new">Chỉ hàng mới</option><option value="used">Chỉ máy cũ</option></select></label>
    <template v-else><label class="field"><span>Đơn tối thiểu</span><UiMoney v-model="f.row.min_order" /></label><label class="field"><span>Tổng lượt dùng</span><input v-model.number="f.row.usage_limit" type="number" min="1" placeholder="Không giới hạn"></label><label class="field"><span>Lượt mỗi số điện thoại</span><input v-model.number="f.row.per_phone_limit" type="number" min="1" placeholder="Không giới hạn"></label></template>
    <label class="field"><span>Bắt đầu *</span><input v-model="f.row.starts_at" type="datetime-local" required></label><label class="field"><span>Kết thúc *</span><input v-model="f.row.ends_at" type="datetime-local" required></label></div>
    <div v-if="f.kind === 'sale'" class="field"><span>Áp dụng cho *</span><UiPicker :search="searchTarget" placeholder="Tìm danh mục, sản phẩm hoặc mã máy" @pick="addTarget" /><div class="row"><span v-for="(t, i) in targets" :key="i" class="tag blue">{{ targetName(t) }} <button type="button" class="x" :aria-label="`Bỏ ${targetName(t)}`" @click="targets.splice(i, 1)"><X :size="14" /></button></span></div></div>
    <label class="check"><input v-model="f.row.is_active" type="checkbox">Đang bật</label><div class="row between"><button class="btn primary" :disabled="busy">Lưu</button><button v-if="f.old" type="button" class="btn danger" :disabled="busy" @click="remove">Xóa</button></div></form></UiModal>
</template>
<style scoped>.aslink { padding: 0; border: 0; background: none; color: var(--accent); font: inherit; font-weight: 600; cursor: pointer; text-align: left; } .x { padding: 0; border: 0; background: none; color: inherit; cursor: pointer; vertical-align: middle; }</style>
