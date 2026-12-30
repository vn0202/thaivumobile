<script setup lang="ts">
const db = useDb(), slug = String(useRoute().params.slug), cart = useCart(), { ready, site, categoryName, accessoryIds } = useSite()
await ready
const { data, error } = await useAsyncData(`product-${slug}`, async () => {
  const p = await q<any>(db.from('products').select('id,name,slug,category_id,tracking,description,specifications,thumbnail_url,seo_title,seo_description').eq('slug', slug).eq('is_active', true).maybeSingle())
  if (!p) return null
  const [variants, photos, used] = await Promise.all([
    q<any[]>(db.from('v_variants').select(NEW_COLS + ',promotion_name,promotion_ends_at').eq('product_id', p.id).order('storage_gb').order('color')),
    q<any[]>(db.from('product_images').select('image_url,color').eq('product_id', p.id).order('sort_order')),
    q<any[]>(db.from('v_used_devices').select(USED_COLS).eq('product_id', p.id).eq('status', 'available').order('sale_price').limit(8))
  ])
  return { p, variants, photos, used: (await withPhotos(db, used)).map(x => usedCard(x, categoryName(x.category_id))) }
})
if (error.value) throw createError({ statusCode: 503, message: 'Chưa tải được sản phẩm này', fatal: true })
if (!data.value) throw createError({ statusCode: 404, message: 'Không tìm thấy sản phẩm này', fatal: true })

const p = computed(() => data.value!.p), variants = computed(() => data.value!.variants)
const accessory = computed(() => accessoryIds.value.includes(p.value.category_id))
const list = computed(() => accessory.value ? '/phu-kien' : '/may-moi')
const category = computed(() => site.value.categories.find(c => c.id === p.value.category_id))
const v = ref<any>(variants.value.find(x => x.in_stock) ?? variants.value[0])
const uniq = (k: (x: any) => string) => [...new Set(variants.value.map(k).filter(Boolean))].map(t => ({ value: t, text: t }))
const sizes = computed(() => uniq(storageText)), colors = computed(() => uniq(x => x.color))
// đổi một lựa chọn thì giữ lựa chọn kia nếu có, không thì lấy phiên bản gần nhất còn hàng
function choose(match: (x: any) => boolean, keep: (x: any) => boolean) {
  const l = variants.value.filter(match)
  v.value = l.find(x => keep(x) && x.in_stock) ?? l.find(x => x.in_stock) ?? l.find(keep) ?? l[0]
}
const size = computed({ get: () => storageText(v.value ?? {}), set: s => choose(x => storageText(x) === s, x => x.color === v.value.color) })
const color = computed({ get: () => v.value?.color ?? '', set: c => choose(x => x.color === c, x => storageText(x) === size.value) })
// phụ kiện có thể khác nhau ở điểm không phải màu hay dung lượng: cho chọn thẳng theo mã
const ambiguous = computed(() => variants.value.length > 1 && new Set(variants.value.map(x => storageText(x) + '|' + (x.color ?? ''))).size < variants.value.length)
const sku = computed({ get: () => v.value?.variant_id, set: id => { v.value = variants.value.find(x => x.variant_id === id) } })
const images = computed(() => {
  const all = data.value!.photos, own = all.filter(x => x.color && x.color === v.value?.color)
  const l = (own.length ? own : all).map(x => x.image_url as string)
  return l.length ? l : [p.value.thumbnail_url].filter(Boolean)
})
const specs = computed(() => Object.entries(p.value.specifications ?? {}))
const buy = (go: boolean) => { if (cart.add('variant', v.value.variant_id)) { if (go) navigateTo('/dat-hang'); else toast('Đã thêm vào giỏ hàng') } }
useSeoMeta({
  title: () => `${p.value.seo_title || p.value.name} - Thái Vũ Mobile`,
  description: () => p.value.seo_description || `${p.value.name} tại Thái Vũ Mobile${v.value?.in_stock ? `, giá từ ${money(Math.min(...variants.value.filter(x => x.in_stock).map(x => x.sale_price)))}` : ''}.`,
  ogImage: () => images.value[0]
})
</script>
<template>
  <div class="wrap page detail-page">
    <BreadCrumb :items="[[accessory ? 'Phụ kiện' : 'Máy mới', list], ...(category ? [[category.name, `${list}?dm=${category.slug}`] as [string, string]] : []), [p.name]]" />
    <div class="detail">
      <PhotoGallery :images="images" :name="p.name" :kind="deviceKind(p.name, category?.name)" v-bind="tint(v?.color, p.slug)" />
      <div>
        <h1>{{ p.name }}</h1>
        <p class="sub">{{ accessory ? 'Phụ kiện mới' : 'Máy mới' }}</p>
        <template v-if="v">
          <PriceTag v-if="v.in_stock" large :price="v.sale_price" :list-price="v.list_price"><span v-if="v.promotion_name" class="sale">Sale đến {{ dateOnly(v.promotion_ends_at).slice(0, 5) }}</span></PriceTag>
          <div class="pick">
            <template v-if="ambiguous"><b>Phiên bản</b><FilterChips v-model="sku" label="Phiên bản" :items="variants.map(x => ({ value: x.variant_id, text: [storageText(x), x.color, x.sku].filter(Boolean).join(', ') }))" /></template>
            <template v-else>
              <template v-if="sizes.length"><b>Dung lượng</b><FilterChips v-model="size" label="Dung lượng" :items="sizes" /></template>
              <template v-if="colors.length"><b>Màu</b><FilterChips v-model="color" label="Màu" :items="colors" /></template>
            </template>
          </div>
          <template v-if="v.in_stock">
            <div class="actions"><BaseButton large @click="buy(true)">Đặt mua</BaseButton><BaseButton large kind="outline" @click="buy(false)">Thêm vào giỏ</BaseButton></div>
            <p v-if="!accessory" class="hint">Có máy cũ? <NuxtLink :to="`/ban-may?doi=${v.variant_id}`">Đổi máy cũ, bù tiền</NuxtLink></p>
          </template>
          <div v-else class="gone"><p><b>{{ variants.length > 1 ? 'Phiên bản này đang hết hàng' : 'Đang hết hàng mới' }}</b></p></div>
        </template>
        <div v-else class="gone"><p><b>Sản phẩm chưa mở bán</b></p></div>
        <section v-if="specs.length" class="specs"><h3>Thông số</h3><dl class="spec-list"><div v-for="[k, t] in specs" :key="k"><dt>{{ k }}</dt><dd>{{ t }}</dd></div></dl></section>
      </div>
    </div>
    <section v-if="p.description" class="about"><h2>Mô tả</h2><p>{{ p.description }}</p></section>
    <ProductSection v-if="data!.used.length" :title="`${p.name} cũ`" :items="data!.used" class="more" />
  </div>
</template>
<style scoped>
.pick { display: flex; flex-direction: column; gap: 8px; margin: 24px 0; }
.pick b { font-size: 15px; font-weight: 600; }
.pick > div + b { margin-top: 10px; }
.spec-list { margin-top: 12px; }
.spec-list div { display: flex; justify-content: space-between; gap: 16px; padding: 11px 0; border-top: 1px solid var(--line); }
.spec-list dd { font-weight: 600; text-align: right; }
.about { margin-top: 56px; max-width: 75ch; }
.about p { margin-top: 14px; white-space: pre-line; overflow-wrap: anywhere; }
</style>
