<script setup lang="ts">
import type { Slide } from '~/components/shop/BannerSlider.vue'
const db = useDb(), { ready, site, categoryName, accessoryIds, leaves } = useSite()
await ready
useSeoMeta({ title: 'Thái Vũ Mobile - Mua bán điện thoại, iPad, laptop cũ và mới', description: 'Mua bán, đổi điện thoại, iPad, laptop cũ và mới. Máy cũ ghi rõ loại, pin và phiếu kiểm tra từng chiếc.' })
const EMPTY = { sale: [] as CardItem[], used: [] as CardItem[], fresh: [] as CardItem[], groups: [] as { id: string, items: CardItem[] }[], checked: null as any, photos: {} as Record<string, string> }
const { data } = await useAsyncData('home', async () => {
  const [used, fresh, photos] = await Promise.all([
    q<any[]>(db.from('v_used_devices').select(USED_COLS + ',inspection,defect_note,included_accessories').eq('status', 'available').order('created_at', { ascending: false }).limit(60)),
    q<any[]>(db.from('v_variants').select(NEW_COLS).eq('in_stock', true).order('sale_price', { ascending: false }).limit(200)),
    q<any[]>(db.from('products').select('category_id,thumbnail_url').not('thumbnail_url', 'is', null).order('created_at', { ascending: false }).order('name').limit(200))
  ])
  const devices = await withPhotos(db, used), acc = (r: any) => accessoryIds.value.includes(r.category_id)
  const card = (d: any) => usedCard(d, categoryName(d.category_id)), cards = (rows: any[]) => newCards(rows, categoryName)
  const all = [...devices.map(card), ...cards(fresh)]
  return {
    sale: all.filter(i => i.listPrice > i.price).slice(0, 10), used: devices.slice(0, 10).map(card), fresh: cards(fresh.filter(r => !acc(r))).slice(0, 10),
    groups: site.value.categories.filter(c => !c.parent_id).map((c) => {
      const inside = (r: any) => categoryIds(site.value.categories, c.slug).includes(r.category_id)
      return { id: c.id, items: [...devices.filter(inside).slice(0, 7).map(card), ...cards(fresh.filter(inside)).slice(0, 5)] }
    }).filter(g => g.items.length),
    checked: devices.find(d => d.image && Object.keys(d.inspection ?? {}).length > 3) ?? null,
    photos: Object.fromEntries([...photos].reverse().map(p => [p.category_id, p.thumbnail_url])) as Record<string, string>
  }
}, { default: () => EMPTY })
const { data: models } = await useBuybackPrices()

const photo = (slug: string) => categoryIds(site.value.categories, slug).map(id => data.value.photos[id]).find(Boolean)
const link = (c: Category) => accessoryIds.value.includes(c.id) ? '/phu-kien' : `/may-cu?dm=${c.slug}`

// Banner lấy từ hàng thật: ưu tiên máy đang sale, mỗi dòng máy một lần
const slides = computed<Slide[]>(() => {
  const seen = new Set<string>(), picks = [...data.value.sale, ...data.value.used, ...data.value.fresh].filter((i) => { const k = i.image; if (!k || seen.has(k)) return false; seen.add(k); return true }).slice(0, 3)
  const looks = ['brand', 'dark', 'brand'] as const
  const list: Slide[] = picks.map((i, n) => {
    const off = i.listPrice - i.price, name = i.name
    return { key: i.key, tab: name, sub: off > 0 ? `Đang giảm ${shortMoney(off)}` : i.used ? `Máy cũ ${i.grade}` : 'Máy mới', title: name, text: [i.used ? `Máy cũ ${i.grade}` : i.note, i.battery && `pin ${i.battery}%`, off > 0 && `giảm ${shortMoney(off)}`].filter(Boolean).join(', '), price: money(i.price), cta: 'Xem máy', to: i.href, images: [i.image!], look: looks[n]! }
  })
  list.push({ key: 'doi', tab: 'Đổi máy cũ', sub: 'Lên đời, bù tiền', title: 'Lên đời máy, giá nhẹ tênh', text: 'Trừ giá máy cũ vào máy bạn muốn mua, chỉ trả phần chênh.', cta: 'Đổi máy ngay', to: '/ban-may?doi=1', images: [...seen].slice(0, 2), look: 'accent' })
  return list
})
const minis = computed(() => [
  { to: '/may-moi', title: 'Máy mới', text: 'Nguyên hộp', image: data.value.fresh[0]?.image }, { to: '/phu-kien', title: 'Phụ kiện', text: 'Sạc, ốp, tai nghe', image: photo(ACCESSORY_SLUG) },
  { to: '/may-cu', title: 'Máy cũ', text: 'Có phiếu kiểm tra', image: data.value.used.find(i => i.image && i.image !== slides.value[0]?.images[0])?.image }
])
const quick = computed(() => [...leaves(false).map(c => ({ to: link(c), name: c.name, image: photo(c.slug), kind: deviceKind(c.name, c.name) })), { to: '/phu-kien', name: 'Phụ kiện', image: photo(ACCESSORY_SLUG), kind: 'buds' as DeviceKind }])

const tabs = computed(() => [{ name: 'Đang sale', all: 'hàng sale', items: data.value.sale, to: '/may-cu?sale=1' }, { name: 'Máy cũ mới về', all: 'máy cũ', items: data.value.used, to: '/may-cu' }, { name: 'Máy mới', all: 'máy mới', items: data.value.fresh, to: '/may-moi' }]
  .filter(t => t.items.length).sort((a, b) => Number(b.items.length >= 5) - Number(a.items.length >= 5))) // nhóm đủ một hàng lên trước
const tab = ref(0)
const groups = computed(() => data.value.groups.map((g) => {
  const c = site.value.categories.find(x => x.id === g.id)!
  return { ...c, items: g.items, to: link(c), subs: site.value.categories.filter(x => x.parent_id === c.id) }
}))
// Ngành có từ 4 món thì đủ một hàng thẻ, ít hơn thì gom thành các cột nhỏ
const big = computed(() => groups.value.filter(g => g.items.length >= 4)), small = computed(() => groups.value.filter(g => g.items.length < 4))
const pick = reactive({ id: models.value[0]?.id ?? '', grade: 'A' })
const range = computed(() => models.value.find(m => m.id === pick.id)?.prices[pick.grade])
</script>
<template>
  <div class="home-page">
    <h1 class="sr">Thái Vũ Mobile, mua bán điện thoại, iPad, laptop cũ và mới</h1>
    <div class="wrap stackup">
      <section class="top">
        <nav class="box side" aria-label="Danh mục"><CategoryList /></nav>
        <div class="mid">
          <BannerSlider :slides="slides" />
          <div class="minis"><NuxtLink v-for="m in minis" :key="m.to" :to="m.to"><span><b>{{ m.title }}</b>{{ m.text }}</span><img v-if="m.image" :src="m.image" alt=""></NuxtLink></div>
        </div>
        <div class="box calc">
          <h2>Thu máy cũ giá bao nhiêu?</h2>
          <template v-if="models.length">
            <label for="model">Máy bạn đang dùng</label><select id="model" v-model="pick.id"><option v-for="m in models" :key="m.id" :value="m.id">{{ m.name }}</option></select>
            <b id="lv">Tình trạng</b>
            <div class="grades" role="group" aria-labelledby="lv"><button v-for="g in GRADES" :key="g" type="button" :aria-pressed="pick.grade === g" @click="pick.grade = g">{{ gradeText(g) }}</button></div>
            <p aria-live="polite">Shop thu khoảng<strong>{{ range ? `${money(range[0])} – ${money(range[1])}` : 'Báo giá khi xem máy' }}</strong></p>
          </template>
          <p v-else>Gửi tên máy và vài tấm ảnh, shop gọi lại báo giá.</p>
          <BaseButton :to="models.length ? `/ban-may?may=${pick.id}&loai=${pick.grade}` : '/ban-may'" block>Gửi yêu cầu bán máy</BaseButton>
          <small>Shop chốt giá khi xem máy trực tiếp.</small>
        </div>
      </section>

      <nav class="box quick" aria-label="Chọn nhanh"><NuxtLink v-for="c in quick" :key="c.name" :to="c.to"><img v-if="c.image" :src="c.image" alt=""><DeviceArt v-else :kind="c.kind" tone="#a9b8ff" />{{ c.name }}</NuxtLink></nav>

      <section v-if="tabs.length" class="deal">
        <h2 class="sr">Hàng nổi bật</h2>
        <div class="heads" role="group" aria-label="Chọn nhóm hàng"><button v-for="(t, i) in tabs" :key="t.name" type="button" :aria-pressed="i === tab" @click="tab = i">{{ t.name }}</button></div>
        <div class="in"><ScrollRow :key="tab" :items="tabs[tab]!.items" /><NuxtLink :to="tabs[tab]!.to" class="more">Xem tất cả {{ tabs[tab]!.all }}</NuxtLink></div>
      </section>

      <section v-for="g in big" :key="g.id" class="box">
        <div class="head"><h2>{{ g.name }}</h2><div class="chips"><NuxtLink v-for="s in g.subs" :key="s.id" :to="link(s)">{{ s.name }}</NuxtLink></div><NuxtLink :to="g.to" class="more">Xem tất cả</NuxtLink></div>
        <ScrollRow :items="g.items" />
      </section>

      <div v-if="small.length" class="trio">
        <section v-for="g in small" :key="g.id" class="box">
          <div class="head"><h2>{{ g.name }}</h2><NuxtLink :to="g.to" class="more">Xem tất cả</NuxtLink></div>
          <NuxtLink v-for="i in g.items" :key="i.key" :to="i.href" class="line"><img v-if="i.image" :src="i.image" alt="" loading="lazy"><DeviceArt v-else :kind="i.kind" :tone="i.tone" /><span><b>{{ i.name }}</b><small>{{ i.used ? `Máy cũ ${i.grade}${i.battery ? `, pin ${i.battery}%` : ''}` : i.note }}</small><PriceTag :price="i.price" :list-price="i.listPrice" /></span></NuxtLink>
        </section>
      </div>

      <section v-if="data.checked" class="box checks">
        <div><h2>Mỗi máy cũ có phiếu kiểm tra riêng</h2><p>Đây là phiếu của chiếc {{ fullName(data.checked) }} đang bán. Mở máy nào bạn cũng đọc được phiếu của đúng máy đó.</p>
          <NuxtLink :to="`/may/${data.checked.code}`"><img :src="data.checked.image" :alt="fullName(data.checked)" loading="lazy"></NuxtLink></div>
        <DeviceSpecs :device="data.checked" />
      </section>
    </div>
  </div>
</template>
<style scoped>
.home-page { padding-block: 16px 40px; background: var(--panel); }
.stackup { display: flex; flex-direction: column; gap: 20px; } .stackup > * { min-width: 0; }
.box { min-width: 0; padding: 18px; border-radius: 16px; background: #fff; }
h2 { font-size: 22px; }
.top { display: grid; grid-template-columns: 220px minmax(0, 1fr) 264px; gap: 14px; }
.side { display: grid; padding: 10px; }
.mid { display: flex; flex-direction: column; gap: 14px; min-width: 0; } .mid > :first-child { flex: 1; }
.minis { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 14px; }
.minis a { display: flex; align-items: center; justify-content: space-between; height: 96px; padding-left: 16px; border-radius: 14px; background: #fff; color: var(--muted); font-size: 13px; text-decoration: none; overflow: hidden; }
.minis b { display: block; font-size: 17px; color: var(--ink); } .minis img { flex: none; width: 84px; margin-right: 4px; border-radius: 12px; } .minis a:hover b { color: var(--brand); }
.calc { display: flex; flex-direction: column; } .calc h2 { margin-bottom: 14px; font-size: 19px; }
.calc label, .calc > b { margin-bottom: 6px; font-size: 14px; font-weight: 600; } .calc > b { margin-top: 14px; }
select { width: 100%; height: 46px; padding: 0 10px; border: 1.5px solid var(--field); border-radius: 12px; background: #fff; font-weight: 500; }
.grades { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
.grades button { min-height: 44px; border: 0; border-radius: 10px; background: var(--gray); font-size: 14px; font-weight: 600; } .grades [aria-pressed=true] { background: var(--ink); color: #fff; }
.calc p { margin: auto 0 14px; padding-top: 14px; font-size: 14px; color: var(--muted); } .calc strong { display: block; font-size: 17px; line-height: 1.4; letter-spacing: -.02em; color: var(--brand); } .calc small { margin-top: 8px; font-size: 13px; color: var(--muted); }
.quick { display: none; }
.deal { border: 2px solid var(--brand); border-radius: 18px; background: var(--brand-soft); overflow: hidden; }
.heads { display: flex; background: #fff; } .heads button { flex: 1 1 0; min-height: 56px; padding: 0 8px; border: 0; background: var(--gray); font: 700 19px/1.25 var(--display); color: var(--muted); }
.heads [aria-pressed=true] { border-radius: 14px 14px 0 0; background: var(--brand); color: var(--on-brand); } .heads button:focus-visible { outline-offset: -4px; box-shadow: none; }
.in { padding: 18px; }
.more { font-size: 15px; font-weight: 600; text-decoration: none; } .more:hover { text-decoration: underline; } .in .more { display: block; width: fit-content; margin: 14px auto 0; padding: 6px 12px; }
.head { display: flex; flex-wrap: wrap; align-items: center; gap: 8px 16px; margin-bottom: 14px; } .head .more { margin-left: auto; padding-block: 8px; }
.chips { display: flex; gap: 8px; min-width: 0; overflow-x: auto; scrollbar-width: none; } .chips a { flex: none; padding: 8px 14px; border: 1px solid var(--line); border-radius: 999px; color: var(--ink); font-size: 14px; font-weight: 500; text-decoration: none; } .chips a:hover { border-color: var(--brand); color: var(--brand); }
.trio { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 300px), 1fr)); gap: 20px; }
.line { display: flex; align-items: center; gap: 12px; padding: 10px 0; border-top: 1px solid var(--line); color: var(--ink); text-decoration: none; } .line > :is(img, svg) { flex: none; width: 84px; border-radius: 12px; background: var(--panel); }
.line b { display: block; font-weight: 600; line-height: 1.35; } .line small { color: var(--muted); font-size: 14px; } .line > span { min-width: 0; } .line:hover b { color: var(--brand); } .line :deep(.price > span:first-child) { font-size: 17px; color: var(--brand); }
.checks { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); align-items: center; gap: 24px 48px; padding: 28px; }
.checks p { margin: 10px 0 18px; } .checks img { width: 100%; aspect-ratio: 1.5; object-fit: contain; border-radius: 16px; background: var(--panel); }
@media (max-width: 1100px) { .side, .minis { display: none; } .top { grid-template-columns: minmax(0, 1fr) 264px; } .quick { display: grid; grid-template-columns: repeat(8, minmax(0, 1fr)); gap: 8px; } .quick a { display: flex; flex-direction: column; align-items: center; gap: 6px; color: var(--ink); font-size: 13px; font-weight: 500; text-align: center; text-decoration: none; } .quick :is(img, svg) { width: 58px; height: 58px; } }
@media (max-width: 760px) {
  .home-page { padding-block: 12px 24px; } .home-page .wrap { padding-inline: 12px; } .stackup { gap: 14px; } h2 { font-size: 19px; } .box { padding: 14px; }
  .top { display: contents; } .mid { order: -3; gap: 0; } .quick { order: -2; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 14px 6px; } .deal { order: -1; }
  .minis { display: none; } .grades { grid-template-columns: repeat(4, minmax(0, 1fr)); }
  .heads button { min-height: 50px; padding: 0 4px; font-size: 14px; } .in { padding: 12px; } .checks { grid-template-columns: minmax(0, 1fr); } .head .chips { order: 3; flex-basis: 100%; }
}
</style>
