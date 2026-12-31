<script setup lang="ts">
const db = useDb(), { isAdmin } = useSession(), { busy, run } = useBusy()
const rows = ref<any[]>([]), suppliers = ref<any[]>([]), term = ref(''), form = ref<any>(null), ready = ref(false)
async function load() { rows.value = (await qAll(() => db.from('product_variants').select('id,sku,color,ram_gb,storage_gb,price,stock,reserved,low_stock_threshold,product:products!inner(id,name,tracking,thumbnail_url)').eq('product.tracking', 'quantity').order('id'))).sort((a, b) => a.product.name.localeCompare(b.product.name, 'vi')); ready.value = true }
onMounted(() => run(async () => { await load(); if (isAdmin.value) suppliers.value = await q(db.from('suppliers').select('id,name').order('name')) }))
const shown = computed(() => { const w = slugify(term.value).split('-').filter(Boolean); return rows.value.filter(v => w.every(x => slugify(`${v.product.name} ${v.color ?? ''} ${v.sku}`).includes(x))) })
const save = () => run(async () => {
  const f = form.value
  if (f.mode === 'in') await q(db.rpc('receive_stock', { p_variant: f.v.id, p_quantity: f.qty, p_unit_cost: f.cost, p_supplier: f.supplier, p_note: f.note || null }))
  else {
    const delta = f.count - f.v.stock
    if (!delta) throw new Error('Số lượng không thay đổi')
    await q(db.rpc('adjust_stock', { p_variant: f.v.id, p_delta: delta, p_note: f.note }))
  }
  form.value = null; await load()
}, 'Đã cập nhật kho')
</script>
<template>
  <div class="head"><h1>Phụ kiện</h1><NuxtLink class="btn" to="/admin/products/new?tracking=quantity">Thêm phụ kiện mới</NuxtLink></div>
  <input v-model="term" type="search" placeholder="Tìm phụ kiện" aria-label="Tìm phụ kiện">
  <div class="table-wrap"><table><thead><tr><th>Phụ kiện</th><th class="num">Giá bán</th><th class="num">Trong kho</th><th class="num">Giữ cho đơn</th><th class="num">Bán được</th><th /></tr></thead>
    <tbody><tr v-for="v in shown" :key="v.id"><td><NuxtLink :to="`/admin/products/${v.product.id}`" class="strong">{{ v.product.name }} {{ variantLabel(v) }}</NuxtLink><div class="small muted">{{ v.sku }}</div></td><td class="num">{{ money(v.price) }}</td><td class="num">{{ v.stock }}</td><td class="num">{{ v.reserved }}</td>
      <td class="num"><span class="tag" :class="v.stock - v.reserved <= 0 ? 'red' : v.stock - v.reserved <= v.low_stock_threshold ? 'amber' : 'green'">{{ v.stock - v.reserved }}</span></td>
      <td><div class="row" style="justify-content: flex-end; flex-wrap: nowrap"><NuxtLink :to="`/admin/products/${v.product.id}`" class="btn sm" :aria-label="`Sửa ${v.product.name}`">Sửa</NuxtLink><button v-if="isAdmin" class="btn sm" @click="form = { mode: 'in', v, qty: null, cost: null, supplier: null, note: '' }">Nhập hàng</button><button class="btn sm" @click="form = { mode: 'count', v, count: v.stock, note: '' }">Kiểm kho</button></div></td></tr></tbody></table>
    <p v-if="!shown.length" class="empty">{{ ready ? 'Chưa có phụ kiện nào' : 'Đang tải...' }}</p></div>
  <UiModal v-if="form" :title="`${form.mode === 'in' ? 'Nhập hàng' : 'Kiểm kho'}: ${form.v.product.name} ${variantLabel(form.v)}`" @close="form = null"><form class="stack" @submit.prevent="save">
    <div v-if="form.mode === 'in'" class="grid"><label class="field"><span>Số lượng nhập *</span><input v-model.number="form.qty" type="number" min="1" required></label><label class="field"><span>Giá nhập mỗi cái *</span><UiMoney v-model="form.cost" required /></label>
      <label class="field full"><span>Nhà cung cấp</span><select v-model="form.supplier"><option :value="null">Không ghi</option><option v-for="s in suppliers" :key="s.id" :value="s.id">{{ s.name }}</option></select></label></div>
    <label v-else class="field"><span>Số đếm được thực tế (đang ghi {{ form.v.stock }}) *</span><input v-model.number="form.count" type="number" :min="form.v.reserved" required></label>
    <label class="field"><span>{{ form.mode === 'in' ? 'Ghi chú' : 'Lý do lệch *' }}</span><input v-model.trim="form.note" :required="form.mode !== 'in'"></label><button class="btn primary" :disabled="busy">Lưu</button></form></UiModal>
</template>
