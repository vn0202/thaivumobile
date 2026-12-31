<script setup lang="ts">
import { ExternalLink, Plus, X } from 'lucide-vue-next'
const db = useDb(), route = useRoute(), id = String(route.params.id), isNew = id === 'new'
const { busy, run } = useBusy()
const p = ref<any>(isNew ? { name: '', slug: '', brand_id: null, category_id: null, tracking: route.query.tracking === 'quantity' ? 'quantity' : 'serial', description: '', is_active: true, seo_title: '', seo_description: '' } : null)
const specs = ref<{ k: string, v: string }[]>([]), images = ref<string[]>([]), oldImages = ref<any[]>([]), variants = ref<any[]>([]), cats = ref<any[]>([]), brands = ref<any[]>([]), v = ref<any>(null)
const slugTouched = ref(!isNew), colorOf = ref<Record<string, string>>({}), live = ref('')
const colors = computed(() => [...new Set(variants.value.map(x => x.color).filter(Boolean))] as string[])
const COLS = 'id,name,slug,brand_id,category_id,tracking,description,is_active,seo_title,seo_description,specifications'
async function load() {
  if (isNew) return
  const x = await q(db.from('products').select(`${COLS},product_images(*),product_variants(*)`).eq('id', id).maybeSingle())
  if (!x) throw new Error('Không tìm thấy sản phẩm')
  const { specifications, product_images, product_variants, id: _, ...rest } = x
  p.value = rest
  specs.value = Object.entries(specifications ?? {}).map(([k, v]) => ({ k, v: String(v) }))
  oldImages.value = product_images.sort((a: any, b: any) => a.sort_order - b.sort_order)
  images.value = oldImages.value.map(i => i.image_url)
  colorOf.value = Object.fromEntries(oldImages.value.map(i => [i.image_url, i.color ?? '']))
  live.value = rest.is_active && product_variants.some((x: any) => x.is_active) ? `/san-pham/${rest.slug}` : ''
  variants.value = product_variants.sort((a: any, b: any) => a.price - b.price)
}
onMounted(() => run(async () => { [cats.value, brands.value] = await Promise.all([q(db.from('categories').select('id,name,parent_id').order('sort_order')), q(db.from('brands').select('id,name').order('sort_order'))]); await load() }))
watch(() => p.value?.name, n => { if (!slugTouched.value) p.value.slug = slugify(n ?? '') })
const tree = computed(() => cats.value.filter(c => !c.parent_id).flatMap(c => [c, ...cats.value.filter(x => x.parent_id === c.id).map(x => ({ ...x, name: '– ' + x.name }))]))
const save = () => run(async () => {
  const row = { ...p.value, slug: slugify(p.value.slug || p.value.name), description: p.value.description || null, seo_title: p.value.seo_title || null, seo_description: p.value.seo_description || null,
    thumbnail_url: images.value[0] ?? null, specifications: Object.fromEntries(specs.value.filter(s => s.k && s.v).map(s => [s.k, s.v])) }
  const pid = isNew ? (await q(db.from('products').insert(row).select('id').single())).id : id
  if (!isNew) await q(db.from('products').update(row).eq('id', id))
  const gone = oldImages.value.filter(i => !images.value.includes(i.image_url)).map(i => i.id)
  if (gone.length) await q(db.from('product_images').delete().in('id', gone))
  for (const [i, url] of images.value.entries()) {
    const o = oldImages.value.find(x => x.image_url === url), color = colorOf.value[url] || null
    if (!o) await q(db.from('product_images').insert({ product_id: pid, image_url: url, color, sort_order: i }))
    else if (o.sort_order !== i || o.color !== color) await q(db.from('product_images').update({ sort_order: i, color }).eq('id', o.id))
  }
  if (isNew) await navigateTo(`/admin/products/${pid}`, { replace: true }); else await load()
}, isNew ? 'Đã tạo. Hãy thêm phiên bản bên dưới.' : 'Đã lưu')
const remove = () => { if (confirm('Xóa sản phẩm này?')) run(async () => { await q(db.from('products').delete().eq('id', id)); await navigateTo('/admin/products') }, 'Đã xóa') }

const attrs = ref<{ k: string, v: string }[]>([])
function edit(x?: any) {
  v.value = x ? { ...x } : { sku: '', color: '', ram_gb: null, storage_gb: null, price: null, low_stock_threshold: 3, is_active: true }
  attrs.value = Object.entries(x?.attributes ?? {}).map(([k, v]) => ({ k, v: String(v) }))
}
const saveVariant = () => run(async () => {
  const { id: vid, color, ram_gb, storage_gb, price, low_stock_threshold, is_active } = v.value
  const sku = (v.value.sku || slugify([p.value.name, storage_gb, ram_gb && 'r' + ram_gb, color].filter(Boolean).join(' '))).toUpperCase()
  const row = { sku, color: color || null, ram_gb: ram_gb || null, storage_gb: storage_gb || null, price, low_stock_threshold: low_stock_threshold ?? 0, is_active, attributes: Object.fromEntries(attrs.value.filter(s => s.k && s.v).map(s => [s.k, s.v])) }
  await q(vid ? db.from('product_variants').update(row).eq('id', vid) : db.from('product_variants').insert({ ...row, product_id: id }))
  v.value = null; await load()
}, 'Đã lưu phiên bản')
const dropVariant = () => { if (confirm('Xóa phiên bản này?')) run(async () => { await q(db.from('product_variants').delete().eq('id', v.value.id)); v.value = null; await load() }, 'Đã xóa') }
</script>
<template>
  <p v-if="!p" class="empty">{{ busy ? 'Đang tải...' : 'Không tìm thấy sản phẩm' }}</p>
  <template v-else>
    <div class="head"><h1>{{ isNew ? 'Thêm sản phẩm' : p.name }}</h1><NuxtLink v-if="live" :to="live" target="_blank" class="btn">Xem trên web<ExternalLink /></NuxtLink></div>
    <section v-if="!isNew" class="card stack tight"><div class="row between"><h2>Phiên bản</h2><button class="btn sm" @click="edit()"><Plus />Thêm phiên bản</button></div>
      <p v-if="!variants.length" class="note">Chưa có phiên bản. Cần ít nhất một phiên bản để nhập kho và bán.</p>
      <div v-for="x in variants" :key="x.id" class="row between line"><div><span class="strong">{{ variantLabel(x) || 'Mặc định' }}</span> <span v-if="!x.is_active" class="tag">Đang ẩn</span><div class="small muted">{{ x.sku }}</div></div><div class="row"><span class="num">{{ money(x.price) }}</span><button class="btn sm" @click="edit(x)">Sửa</button></div></div></section>
    <form class="stack" @submit.prevent="save">
      <section class="card stack"><h2>Thông tin</h2><div class="grid">
        <label class="field full"><span>Tên sản phẩm *</span><input v-model.trim="p.name" required placeholder="iPhone 13"></label>
        <label class="field"><span>Danh mục *</span><select v-model="p.category_id" required><option v-for="c in tree" :key="c.id" :value="c.id">{{ c.name }}</option></select></label>
        <label class="field"><span>Hãng</span><select v-model="p.brand_id"><option :value="null">Không có</option><option v-for="b in brands" :key="b.id" :value="b.id">{{ b.name }}</option></select></label>
        <label class="field"><span>Quản lý kho theo</span><select v-model="p.tracking" :disabled="variants.length > 0"><option value="serial">Từng máy (IMEI, serial)</option><option value="quantity">Số lượng (phụ kiện)</option></select></label>
        <label class="field"><span>Đường dẫn</span><input v-model.trim="p.slug" placeholder="iphone-13" @input="slugTouched = true"></label></div>
        <div class="field"><span>Ảnh (ảnh đầu là ảnh đại diện)</span><UiImages v-model="images" v-model:color-of="colorOf" folder="products" :colors="colors.length > 1 ? colors : []" /><span v-if="colors.length > 1">Chọn màu cho ảnh: khách bấm màu nào thì chỉ thấy ảnh của màu đó.</span></div>
        <label class="field"><span>Mô tả</span><textarea v-model="p.description" rows="5" /></label>
        <label class="check"><input v-model="p.is_active" type="checkbox"><span>Hiện trên web</span></label></section>
      <section class="card stack tight"><div class="row between"><h2>Thông số kỹ thuật</h2><button type="button" class="btn sm" @click="specs.push({ k: '', v: '' })"><Plus />Thêm dòng</button></div>
        <div v-for="(s, i) in specs" :key="i" class="pair"><input v-model.trim="s.k" placeholder="Màn hình" aria-label="Tên thông số"><input v-model.trim="s.v" placeholder="6.1 inch OLED" aria-label="Giá trị"><button type="button" class="btn icon" aria-label="Bỏ dòng" @click="specs.splice(i, 1)"><X /></button></div></section>
      <section class="card stack"><h2>Hiển thị trên Google</h2><label class="field"><span>Tiêu đề</span><input v-model.trim="p.seo_title" :placeholder="p.name"></label><label class="field"><span>Mô tả ngắn</span><input v-model.trim="p.seo_description"></label></section>
      <div class="row between"><button class="btn primary" :disabled="busy">{{ isNew ? 'Tạo sản phẩm' : 'Lưu thay đổi' }}</button><button v-if="!isNew && !variants.length" type="button" class="btn danger" :disabled="busy" @click="remove">Xóa sản phẩm</button></div>
    </form>
    <UiModal v-if="v" :title="v.id ? 'Sửa phiên bản' : 'Thêm phiên bản'" @close="v = null"><form class="stack" @submit.prevent="saveVariant"><div class="grid">
      <label class="field"><span>Màu</span><input v-model.trim="v.color" placeholder="Đen"></label><label class="field"><span>Dung lượng (GB)</span><input v-model.number="v.storage_gb" type="number" min="1" placeholder="128"></label>
      <label class="field"><span>RAM (GB)</span><input v-model.number="v.ram_gb" type="number" min="1"></label><label class="field"><span>Giá hàng mới *</span><UiMoney v-model="v.price" required /></label>
      <label class="field"><span>Mã SKU</span><input v-model.trim="v.sku" placeholder="Tự tạo nếu trống"></label><label v-if="p.tracking === 'quantity'" class="field"><span>Báo sắp hết khi còn</span><input v-model.number="v.low_stock_threshold" type="number" min="0"></label></div>
      <fieldset class="stack tight"><legend>Khác (chip, Wi-Fi/4G...)</legend><div v-for="(s, i) in attrs" :key="i" class="pair"><input v-model.trim="s.k" placeholder="Chip" aria-label="Tên"><input v-model.trim="s.v" placeholder="M2" aria-label="Giá trị"><button type="button" class="btn icon" aria-label="Bỏ dòng" @click="attrs.splice(i, 1)"><X /></button></div><div><button type="button" class="btn sm" @click="attrs.push({ k: '', v: '' })"><Plus />Thêm</button></div></fieldset>
      <label class="check"><input v-model="v.is_active" type="checkbox"><span>Đang bán</span></label>
      <div class="row between"><button class="btn primary" :disabled="busy">Lưu</button><button v-if="v.id" type="button" class="btn danger" :disabled="busy" @click="dropVariant">Xóa</button></div></form></UiModal>
  </template>
</template>
<style scoped>.pair { display: grid; grid-template-columns: 2fr 3fr auto; gap: 8px; align-items: center; } .line { padding: 8px 0; border-top: 1px solid var(--line); }</style>
