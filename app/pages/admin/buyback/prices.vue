<script setup lang="ts">
const db = useDb(), { busy, run } = useBusy()
const rows = ref<any[]>([]), f = ref<any>(null)
async function load() {
  const all = await qAll(() => db.from('buyback_prices').select('variant_id,grade,min_price,max_price,variant:product_variants(color,ram_gb,storage_gb,product:products(name))').order('id'))
  const by = new Map<string, any>()
  for (const p of all) { const x = by.get(p.variant_id) ?? { id: p.variant_id, name: `${p.variant.product.name} ${variantLabel(p.variant)}`, g: {} }; x.g[p.grade] = p; by.set(p.variant_id, x) }
  rows.value = [...by.values()].sort((a, b) => a.name.localeCompare(b.name, 'vi'))
}
onMounted(() => run(load))
const edit = (x?: any) => { f.value = { id: x?.id ?? null, g: Object.fromEntries(GRADES.map(g => [g, { min: x?.g[g]?.min_price ?? null, max: x?.g[g]?.max_price ?? null }])) } }
const pick = (v: any) => { const x = rows.value.find(r => r.id === v.id); if (x) edit(x) }
const save = () => run(async () => {
  if (!f.value.id) throw new Error('Chọn mẫu máy')
  const set: any[] = [], gone: string[] = []
  for (const g of GRADES) { const { min, max } = f.value.g[g]; if (min == null && max == null) { gone.push(g); continue } if ((max ?? min) < (min ?? max)) throw new Error(`${gradeText(g)}: giá cao nhất đang thấp hơn giá thấp nhất`); set.push({ variant_id: f.value.id, grade: g, min_price: min ?? max, max_price: max ?? min }) }
  if (set.length) await q(db.from('buyback_prices').upsert(set, { onConflict: 'variant_id,grade' }))
  if (gone.length) await q(db.from('buyback_prices').delete().eq('variant_id', f.value.id).in('grade', gone))
  f.value = null; await load()
}, 'Đã lưu bảng giá')
</script>
<template>
  <div class="head"><h1>Bảng giá thu</h1><button class="btn primary" @click="edit()">Thêm máy</button></div><p class="muted">Khách xem được bảng giá này trên web.</p>
  <div class="table-wrap"><table><thead><tr><th>Máy</th><th v-for="g in GRADES" :key="g" class="num">{{ gradeText(g) }}</th><th /></tr></thead><tbody><tr v-for="x in rows" :key="x.id"><td class="strong">{{ x.name }}</td><td v-for="g in GRADES" :key="g" class="num small"><template v-if="x.g[g]">{{ money(x.g[g].min_price) }}<br>{{ money(x.g[g].max_price) }}</template><template v-else>–</template></td><td class="num"><button class="btn sm" @click="edit(x)">Sửa</button></td></tr></tbody></table><p v-if="!rows.length" class="empty">Chưa có giá thu nào</p></div>
  <UiModal v-if="f" title="Giá thu mua" @close="f = null"><form class="stack" @submit.prevent="save"><label class="field"><span>Mẫu máy</span><VariantPicker v-model="f.id" tracking="serial" @pick="pick" /></label>
    <div v-for="g in GRADES" :key="g" class="grid3"><span class="strong">{{ gradeText(g) }}</span><label class="field"><span>Từ</span><UiMoney v-model="f.g[g].min" /></label><label class="field"><span>Đến</span><UiMoney v-model="f.g[g].max" /></label></div><p class="muted small">Bỏ trống cả hai ô nếu không thu loại đó.</p><button class="btn primary" :disabled="busy">Lưu</button></form></UiModal>
</template>
<style scoped>.grid3 { display: grid; grid-template-columns: 60px 1fr 1fr; gap: 8px; align-items: end; } .grid3 > span { line-height: 40px; }</style>
