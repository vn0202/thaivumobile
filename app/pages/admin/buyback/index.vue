<script setup lang="ts">
const db = useDb(), route = useRoute(), { busy, run } = useBusy()
const list = useList({ status: String(route.query.status ?? ''), term: '' }, (f, from, to) => {
  let r = db.from('buyback_requests').select('id,code,created_at,customer_name,customer_phone,device_description,declared_grade,expected_price,quoted_price,final_price,status,appointment_at,variant:product_variants!variant_id(color,ram_gb,storage_gb,product:products(name))', { count: 'exact' }).order('created_at', { ascending: false }).range(from, to)
  if (f.status) r = r.eq('status', f.status)
  const t = cleanTerm(f.term)
  if (t) r = r.or(`code.ilike.*${t}*,customer_phone.ilike.*${t}*,customer_name.ilike.*${t}*`)
  return r
})
const f = ref<any>(route.query.new ? blank() : null)
function blank() { return { customer_name: String(route.query.name ?? ''), customer_phone: String(route.query.phone ?? ''), variant_id: null, device_description: '', declared_grade: null, declared_battery: null, expected_price: null, wanted_variant_id: null, note: '' } }
const create = () => run(async () => {
  if (!f.value.variant_id && !f.value.device_description) throw new Error('Chọn mẫu máy hoặc mô tả máy')
  const r = await q(db.rpc('staff_create_buyback', { p: Object.fromEntries(Object.entries(f.value).map(([k, v]) => [k, v === '' ? null : v])) }))
  await navigateTo(`/admin/buyback/${r.id}`)
}, 'Đã tạo phiếu')
const name = (r: any) => r.variant ? `${r.variant.product.name} ${variantLabel(r.variant)}` : r.device_description
</script>
<template>
  <div class="head"><h1>Thu mua</h1><div class="row"><NuxtLink class="btn" to="/admin/buyback/prices">Bảng giá thu</NuxtLink><button class="btn primary" @click="f = blank()">Tạo phiếu thu mua</button></div></div>
  <div class="tabs"><button :class="{ on: !list.f.status }" @click="list.f.status = ''">Tất cả</button><button v-for="o in options(BUYBACK_STATUS)" :key="o.value" :class="{ on: list.f.status === o.value }" @click="list.f.status = o.value">{{ o.text }}</button></div>
  <input v-model="list.f.term" type="search" placeholder="Tìm mã phiếu, tên, số điện thoại" aria-label="Tìm phiếu">
  <div class="table-wrap cards"><table><thead><tr><th>Phiếu</th><th>Khách</th><th>Máy</th><th>Trạng thái</th><th class="num">Giá</th></tr></thead>
    <tbody><tr v-for="r in list.rows" :key="r.id" class="link" @click="navigateTo(`/admin/buyback/${r.id}`)"><td><NuxtLink :to="`/admin/buyback/${r.id}`" class="strong" @click.stop>{{ r.code }}</NuxtLink><div class="small muted">{{ dateTime(r.created_at) }}</div></td><td>{{ r.customer_name }}<div class="small muted">{{ r.customer_phone }}</div></td>
      <td class="wrap">{{ name(r) }}<div class="small muted">{{ gradeText(r.declared_grade) }}</div></td><td><UiTag :of="BUYBACK_STATUS" :value="r.status" /><div v-if="r.status === 'scheduled' && r.appointment_at" class="small muted">{{ dateTime(r.appointment_at) }}</div></td>
      <td class="num"><span class="strong">{{ money(r.final_price ?? r.quoted_price ?? r.expected_price) }}</span><div class="small muted">{{ r.final_price != null ? 'Giá chốt' : r.quoted_price != null ? 'Đã báo' : r.expected_price != null ? 'Khách muốn' : '' }}</div></td></tr></tbody></table>
    <p v-if="!list.rows.length" class="empty">{{ list.loading ? 'Đang tải...' : 'Chưa có phiếu nào' }}</p></div>
  <UiPager :list="list" />
  <UiModal v-if="f" title="Tạo phiếu thu mua" @close="f = null"><form class="stack" @submit.prevent="create"><div class="grid">
    <label class="field"><span>Số điện thoại *</span><input v-model.trim="f.customer_phone" type="tel" required></label><label class="field"><span>Tên khách *</span><input v-model.trim="f.customer_name" required></label>
    <label class="field full"><span>Máy khách bán</span><VariantPicker v-model="f.variant_id" tracking="serial" /></label><label v-if="!f.variant_id" class="field full"><span>Hoặc mô tả máy (khi chưa có trong danh sách)</span><input v-model.trim="f.device_description"></label>
    <label class="field"><span>Loại</span><select v-model="f.declared_grade"><option :value="null">Chưa xem</option><option v-for="g in GRADES" :key="g" :value="g">{{ gradeText(g) }}</option></select></label><label class="field"><span>Pin (%)</span><input v-model.number="f.declared_battery" type="number" min="1" max="100"></label>
    <label class="field"><span>Khách muốn bán giá</span><UiMoney v-model="f.expected_price" /></label><label class="field full"><span>Ghi chú</span><input v-model.trim="f.note"></label></div><button class="btn primary" :disabled="busy">Tạo phiếu</button></form></UiModal>
</template>
