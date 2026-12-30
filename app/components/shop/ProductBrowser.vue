<script setup lang="ts">
import { LayoutGrid } from 'lucide-vue-next'
// Danh sách hàng có bộ lọc. Bộ lọc nằm trên đường dẫn nên gửi link hay bấm quay lại đều giữ nguyên.
const props = defineProps<{ kind: 'used' | 'new' | 'accessory' }>()
const SIZE = 24
const TITLES = { used: 'Máy cũ', new: 'Máy mới', accessory: 'Phụ kiện' }
const PATHS = { used: '/may-cu', new: '/may-moi', accessory: '/phu-kien' }
const PRICES: Record<string, [string, number, number]> = props.kind === 'accessory'
  ? { '': ['Mọi giá', 0, 0], '0-200': ['Dưới 200K', 0, 2e5], '200-500': ['200K đến 500K', 2e5, 5e5], 'tren-500': ['Trên 500K', 5e5, 0] }
  : { '': ['Mọi giá', 0, 0], '0-5': ['Dưới 5 triệu', 0, 5e6], '5-10': ['5 đến 10 triệu', 5e6, 1e7], '10-15': ['10 đến 15 triệu', 1e7, 1.5e7], 'tren-15': ['Trên 15 triệu', 1.5e7, 0] }

const db = useDb(), route = useRoute(), { ready, site, categoryName, leaves, accessoryIds } = useSite(), { ready: photosReady, photo } = useCategoryPhotos()
await Promise.all([ready, photosReady])
const str = (k: string) => typeof route.query[k] === 'string' ? route.query[k] as string : ''
const set = (o: Record<string, string | undefined>) => navigateTo({ path: PATHS[props.kind], query: { ...route.query, trang: undefined, ...o } })
const filter = (k: string) => computed({ get: () => str(k), set: (v: string) => { set({ [k]: v || undefined }) } })
const cat = filter('dm'), price = filter('gia'), sort = filter('sx')
const sale = computed({ get: () => str('sale') === '1', set: (v: boolean) => { set({ sale: v ? '1' : undefined }) } })
const page = computed(() => Math.max(1, Math.min(500, parseInt(str('trang')) || 1)))
const current = computed(() => site.value.categories.find(c => c.slug === cat.value))
const chips = computed(() => {
  const l = leaves(props.kind === 'accessory')
  const parent = current.value && !l.some(c => c.id === current.value!.id) ? [current.value] : []
  return [{ value: '', text: 'Tất cả' }, ...[...parent, ...l].map(c => ({ value: c.slug, text: c.name, image: photo(c.slug), kind: deviceKind(c.name, c.name) }))] as { value: string, text: string, image?: string, kind?: DeviceKind }[]
})
const prices = Object.entries(PRICES).map(([value, [text]]) => ({ value, text }))

const { data, error, refresh } = await useAsyncData(`list-${props.kind}`, async (): Promise<{ items: CardItem[], total: number }> => {
  const ids = categoryIds(site.value.categories, cat.value)
  if (cat.value && !ids.length) return { items: [], total: 0 }
  const [, min, max] = PRICES[price.value] ?? PRICES['']!
  const from = (page.value - 1) * SIZE
  if (props.kind === 'used') {
    let x = db.from('v_used_devices').select(USED_COLS, { count: 'exact' }).eq('status', 'available')
    if (ids.length) x = x.in('category_id', ids)
    if (min) x = x.gte('sale_price', min)
    if (max) x = x.lt('sale_price', max)
    if (sale.value) x = x.not('promotion_name', 'is', null)
    x = sort.value === 'gia-tang' ? x.order('sale_price') : sort.value === 'gia-giam' ? x.order('sale_price', { ascending: false }) : x.order('created_at', { ascending: false })
    const r = await x.order('device_id').range(from, from + SIZE - 1)
    if (r.error?.code === 'PGRST103') return { items: [], total: 0 } // trang vượt quá số máy còn lại
    const { rows, total } = await qPage(Promise.resolve(r))
    return { items: (await withPhotos(db, rows)).map(d => usedCard(d, categoryName(d.category_id))), total }
  }
  // hàng mới: mỗi sản phẩm một thẻ, gộp từ các phiên bản còn hàng
  const rows = await qAll(() => {
    let x = db.from('v_variants').select(NEW_COLS).eq('in_stock', true)
    x = props.kind === 'accessory' ? x.in('category_id', accessoryIds.value) : x.not('category_id', 'in', `(${accessoryIds.value.join(',')})`)
    if (ids.length) x = x.in('category_id', ids)
    if (sale.value) x = x.not('promotion_name', 'is', null)
    return x.order('variant_id')
  })
  let items = newCards(rows, categoryName).filter(i => i.price >= min && (!max || i.price < max))
  items = items.sort((a, b) => sort.value === 'gia-tang' ? a.price - b.price : sort.value === 'gia-giam' ? b.price - a.price : a.name.localeCompare(b.name, 'vi'))
  return { items: items.slice(from, from + SIZE), total: items.length }
}, { watch: [() => route.fullPath], default: () => ({ items: [], total: 0 }) })

const pages = computed(() => Math.ceil(data.value.total / SIZE))
const title = computed(() => current.value ? `${current.value.name} ${{ used: 'cũ', new: 'mới', accessory: '' }[props.kind]}`.trim() : TITLES[props.kind])
useSeoMeta({
  title: () => `${title.value} - Thái Vũ Mobile`,
  description: () => props.kind === 'used' ? `${title.value} có phiếu kiểm tra, ghi rõ loại và pin từng chiếc tại Thái Vũ Mobile.` : `${title.value} đang bán tại Thái Vũ Mobile.`
})
const link = (n: number) => ({ path: PATHS[props.kind], query: { ...route.query, trang: n > 1 ? String(n) : undefined } })
</script>
<template>
  <div class="sheet"><div class="wrap page">
    <BreadCrumb :items="current ? [['Trang chủ', '/'], [TITLES[kind], PATHS[kind]], [current.name]] : [['Trang chủ', '/'], [TITLES[kind]]]" />
    <section class="box">
      <div class="title"><h1>{{ title }}</h1>
        <nav v-if="kind !== 'accessory'" class="tabs" aria-label="Tình trạng máy">
          <NuxtLink v-for="k in (['used', 'new'] as const)" :key="k" :to="{ path: PATHS[k], query: { dm: cat || undefined } }" :class="{ on: kind === k }" :aria-current="kind === k ? 'page' : undefined">{{ TITLES[k] }}</NuxtLink>
        </nav></div>
      <div class="kinds" role="group" aria-label="Loại hàng"><button v-for="c in chips" :key="c.value" type="button" :aria-pressed="cat === c.value" @click="cat = c.value"><img v-if="c.image" :src="c.image" alt=""><DeviceArt v-else-if="c.kind" :kind="c.kind" tone="#a9b8ff" /><LayoutGrid v-else :size="26" aria-hidden="true" /><span>{{ c.text }}</span></button></div>
    </section>
    <section class="box bar" aria-label="Bộ lọc">
      <FilterChips v-model="price" label="Khoảng giá" :items="prices" />
      <div class="right">
        <label class="sale"><input v-model="sale" type="checkbox">Đang sale</label>
        <label class="sort"><span>Sắp xếp</span><select v-model="sort"><option value="">{{ kind === 'used' ? 'Mới về' : 'Theo tên' }}</option><option value="gia-tang">Giá thấp đến cao</option><option value="gia-giam">Giá cao đến thấp</option></select></label>
      </div>
    </section>
    <p class="count" aria-live="polite">{{ data.total }} {{ kind === 'used' ? 'máy' : 'sản phẩm' }}</p>
    <div v-if="error" class="none"><p>Chưa tải được danh sách</p><BaseButton @click="refresh()">Tải lại</BaseButton></div>
    <div v-else-if="!data.items.length" class="none">
      <p>{{ cat || price || sale ? 'Chưa có hàng khớp bộ lọc' : 'Shop đang cập nhật hàng' }}</p>
      <BaseButton v-if="cat || price || sale" :to="PATHS[kind]">Xóa bộ lọc</BaseButton>
    </div>
    <template v-else>
      <h2 class="sr">Danh sách</h2>
      <div class="cards"><ProductCard v-for="i in data.items" :key="i.key" :item="i" /></div>
      <nav v-if="pages > 1" class="pages" aria-label="Trang">
        <BaseButton v-if="page > 1" kind="outline" :to="$router.resolve(link(page - 1)).href">Trang trước</BaseButton>
        <span>Trang {{ page }} / {{ pages }}</span>
        <BaseButton v-if="page < pages" kind="outline" :to="$router.resolve(link(page + 1)).href">Trang sau</BaseButton>
      </nav>
    </template>
  </div></div>
</template>
<style scoped>
.title { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px 24px; }
h1 { font-size: clamp(24px, 3vw, 32px); }
.tabs { display: flex; gap: 4px; padding: 4px; border-radius: 12px; background: var(--gray); }
.tabs a { display: grid; place-items: center; min-height: 44px; padding: 0 20px; border-radius: 9px; color: var(--ink); font-size: 15px; font-weight: 600; text-decoration: none; }
.tabs a.on { background: var(--brand); color: var(--on-brand); }
.kinds { display: flex; gap: 10px; margin: 14px -2px -2px; padding: 2px; overflow-x: auto; scrollbar-width: none; }
.kinds button { flex: 1 0 104px; display: flex; flex-direction: column; align-items: center; justify-content: space-between; gap: 6px; height: 104px; padding: 10px 6px; border: 0; border-radius: 12px; background: var(--panel); font-size: 14px; font-weight: 600; white-space: nowrap; }
.kinds button:hover { background: var(--brand-soft); } .kinds [aria-pressed=true] { background: var(--brand-soft); box-shadow: inset 0 0 0 2px var(--brand); color: var(--brand); }
.kinds :is(img, svg) { height: 58px; width: 58px; object-fit: contain; } .kinds .lucide { width: 28px; }
.bar { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 10px 20px; margin-top: 12px; padding-block: 12px; } .bar > * { min-width: 0; max-width: 100%; }
.right { display: flex; align-items: center; gap: 8px 20px; }
.right label { display: flex; align-items: center; gap: 10px; white-space: nowrap; }
.sale { min-height: 44px; cursor: pointer; }
.sale input { width: 20px; height: 20px; margin: 0; accent-color: var(--brand); }
select { height: 44px; padding: 0 12px; border: 1.5px solid var(--field); border-radius: 12px; background: #fff; font-weight: 500; }
.count { margin: 16px 2px 12px; font-weight: 600; }
.none { padding: 48px 24px; border-radius: 16px; background: #fff; text-align: center; }
.none p { margin-bottom: 16px; font: 600 20px/1.3 var(--display); }
.pages { display: flex; flex-wrap: wrap; align-items: center; justify-content: center; gap: 20px; margin-top: 32px; }
@media (max-width: 620px) { .kinds button { flex-basis: 84px; height: 88px; font-size: 13px; } .kinds :is(img, svg) { width: 46px; height: 46px; } .sort span { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); } .right { width: 100%; justify-content: space-between; } .tabs { flex: 1 1 100%; } .tabs a { flex: 1; } }
</style>
