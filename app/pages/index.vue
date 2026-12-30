<script setup lang="ts">
const db = useDb(), { ready, site, categoryName, accessoryIds } = useSite()
await ready
useSeoMeta({ title: 'Thái Vũ Mobile - Mua bán điện thoại, iPad, laptop cũ và mới', description: 'Mua bán, đổi điện thoại, iPad, laptop cũ và mới. Máy cũ ghi rõ loại, pin và phiếu kiểm tra từng chiếc.' })
const { data } = await useAsyncData('home', async () => {
  const [used, fresh, photos] = await Promise.all([
    q<any[]>(db.from('v_used_devices').select(USED_COLS + ',inspection,defect_note,included_accessories').eq('status', 'available').order('created_at', { ascending: false }).limit(8)),
    q<any[]>(db.from('v_variants').select(NEW_COLS).eq('in_stock', true).order('sale_price', { ascending: false }).limit(200)),
    q<{ category_id: string, thumbnail_url: string }[]>(db.from('products').select('category_id,thumbnail_url').not('thumbnail_url', 'is', null).order('created_at', { ascending: false }).order('name').limit(200))
  ])
  const devices = await withPhotos(db, used), acc = (r: any) => accessoryIds.value.includes(r.category_id)
  const machines = newCards(fresh.filter(r => !acc(r)), categoryName), extras = newCards(fresh.filter(acc), categoryName)
  // Hàng chẵn 4 thẻ, luôn chừa chỗ cho phụ kiện
  const total = machines.length + extras.length, room = total >= 8 ? 8 : total >= 4 ? 4 : total, nExtra = Math.min(extras.length, Math.max(1, room - machines.length))
  return {
    used: devices.map(d => usedCard(d, categoryName(d.category_id))), fresh: [...machines.slice(0, room - nExtra), ...extras.slice(0, nExtra)],
    checked: devices.find(d => d.image && Object.keys(d.inspection ?? {}).length > 3) ?? null, photos
  }
}, { default: () => ({ used: [] as CardItem[], fresh: [] as CardItem[], checked: null as any, photos: [] as { category_id: string, thumbnail_url: string }[] }) })
const { data: models } = await useBuybackPrices()

// Ảnh đầu trang lấy từ hàng đang bán: một laptop, một iPad, một điện thoại
const KINDS: Record<string, DeviceKind[]> = { laptop: ['laptop'], tablet: ['tablet'], phone: ['pro', 'phone', 'galaxy'] }
const hero = computed(() => Object.entries(KINDS).map(([slot, kinds]) => ({ slot, item: [...data.value.used, ...data.value.fresh].find(i => i.image && kinds.includes(i.kind)) })).filter(h => h.item))
const tiles = computed(() => site.value.categories.filter(c => !c.parent_id).slice(0, 4).map((c) => {
  const ids = categoryIds(site.value.categories, c.slug), shown = hero.value.map(h => h.item!.image), all = data.value.photos.filter(p => ids.includes(p.category_id)).map(p => p.thumbnail_url)
  return {
    ...c, kind: deviceKind(c.name), image: all.find(u => !shown.includes(u)) ?? all[0], to: accessoryIds.value.includes(c.id) ? '/phu-kien' : `/may-cu?dm=${c.slug}`,
    sub: site.value.categories.filter(x => x.parent_id === c.id).slice(0, 2).map(x => x.name).join(', ')
  }
}))
const pick = reactive({ id: models.value[0]?.id ?? '', grade: 'A' })
const range = computed(() => models.value.find(m => m.id === pick.id)?.prices[pick.grade])
</script>
<template>
  <div>
    <section class="hero"><div class="wrap">
      <div class="say"><h1>Lên đời máy, giá nhẹ tênh</h1><p>Điện thoại, iPad, laptop cũ và mới. Từng chiếc máy cũ đều ghi rõ loại, pin và chỗ đã sửa.</p>
        <div class="go"><BaseButton to="/may-cu" kind="accent">Xem máy đang bán</BaseButton><BaseButton to="/ban-may" kind="outline">Bán máy cho shop</BaseButton></div></div>
      <div class="art">
        <NuxtLink v-for="h in hero" :key="h.slot" :to="h.item!.href" :class="h.slot"><img :src="h.item!.image!" :alt="h.item!.name" fetchpriority="high"></NuxtLink>
        <DeviceArt v-if="!hero.length" kind="pro" tone="#c9d3ff" class="alone" />
      </div>
    </div></section>

    <section class="wrap tiles"><h2 class="sr">Danh mục</h2>
      <NuxtLink v-for="t in tiles" :key="t.id" :to="t.to"><span><b>{{ t.name }}</b><small>{{ t.sub }}</small></span>
        <img v-if="t.image" :src="t.image" alt="" decoding="async"><DeviceArt v-else :kind="t.kind" tone="#a9b8ff" /></NuxtLink></section>

    <ProductSection v-if="data.used.length" class="wrap gap" title="Máy cũ mới về" :items="data.used" :more="{ to: '/may-cu', text: 'Xem tất cả máy cũ' }" />

    <section class="wrap gap"><div class="trade">
      <div><h2>Máy cũ của bạn đang đáng giá bao nhiêu?</h2><p>{{ models.length ? 'Chọn máy và tình trạng để xem khoảng giá.' : 'Gửi tên máy và vài tấm ảnh, shop gọi lại báo giá.' }} Shop chốt giá khi xem máy trực tiếp, trả tiền ngay hoặc trừ vào máy bạn muốn lên đời.</p><BaseButton v-if="!models.length" to="/ban-may" kind="accent" large>Gửi yêu cầu bán máy</BaseButton></div>
      <div v-if="models.length" class="calc">
        <label for="model">Máy bạn đang dùng</label><select id="model" v-model="pick.id"><option v-for="m in models" :key="m.id" :value="m.id">{{ m.name }}</option></select>
        <b id="lv">Tình trạng</b>
        <div class="grades" role="group" aria-labelledby="lv"><button v-for="g in GRADES" :key="g" type="button" :aria-pressed="pick.grade === g" @click="pick.grade = g">{{ gradeText(g) }}</button></div>
        <p aria-live="polite"><span class="muted">Shop thu khoảng</span><strong>{{ range ? `${money(range[0])} – ${money(range[1])}` : 'Báo giá khi xem máy' }}</strong></p>
        <BaseButton :to="`/ban-may?may=${pick.id}&loai=${pick.grade}`" block>Gửi yêu cầu bán máy</BaseButton>
      </div></div></section>

    <ProductSection v-if="data.fresh.length" class="wrap gap" title="Máy mới, phụ kiện" :items="data.fresh" :more="{ to: '/may-moi', text: 'Xem tất cả máy mới' }" />

    <section v-if="data.checked" class="wrap gap checks">
      <div><h2>Mỗi máy cũ có phiếu kiểm tra riêng</h2><p>Đây là phiếu của chiếc {{ fullName(data.checked) }} đang bán. Mở máy nào bạn cũng đọc được phiếu của đúng máy đó.</p>
        <NuxtLink :to="`/may/${data.checked.code}`"><img :src="data.checked.image" :alt="fullName(data.checked)" loading="lazy"></NuxtLink></div>
      <DeviceSpecs :device="data.checked" />
    </section>
  </div>
</template>
<style scoped>
.hero { background: linear-gradient(180deg, var(--brand), var(--brand-dark)); color: var(--on-brand); overflow: hidden; }
.hero .wrap { display: grid; grid-template-columns: minmax(0, 5fr) minmax(0, 7fr); align-items: center; gap: 24px 40px; padding-block: 28px 52px; }
h1 { font-size: clamp(34px, 4.6vw, 56px); font-weight: 800; line-height: 1.18; letter-spacing: -.025em; }
.say p { max-width: 38ch; margin: 18px 0 28px; font-size: 18px; line-height: 1.6; }
.go { display: flex; flex-wrap: wrap; gap: 12px; }
.art { position: relative; aspect-ratio: 1.42; }
.art > * { position: absolute; transition: translate .25s; } .art a:hover { translate: 0 -6px; }
.art img { width: 100%; border-radius: 28px; filter: drop-shadow(0 18px 22px rgb(5 10 60 / .38)); }
.laptop { left: 7%; top: -13%; width: 92%; } .tablet { right: -4%; bottom: -3%; width: 52%; } .phone { left: -5%; bottom: -8%; width: 59%; }
.alone { left: 22%; width: 60%; }
.tiles { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 16px; padding-top: 32px; }
.tiles a { display: flex; align-items: center; justify-content: space-between; gap: 4px; height: 124px; padding: 0 6px 0 20px; border-radius: var(--radius); background: var(--panel); color: var(--ink); text-decoration: none; overflow: hidden; transition: background .2s; }
.tiles a:hover { background: var(--brand-soft); }
.tiles b { display: block; font-size: 18px; line-height: 1.35; } .tiles small { display: block; margin-top: 2px; font-size: 14px; color: var(--muted); }
.tiles :is(img, svg) { flex: none; width: 104px; border-radius: 14px; }
.gap { padding-block: 72px 0; }
.gap:last-child { padding-bottom: 88px; }
.trade { display: flex; flex-wrap: wrap; align-items: center; gap: 28px 56px; padding: clamp(24px, 4.5vw, 56px); border-radius: 28px; background: var(--brand-soft); }
.trade > * { flex: 1 1 320px; min-width: 0; }
.trade h2 { font-size: clamp(26px, 3.2vw, 38px); } .trade > div:first-child p { max-width: 46ch; margin-block: 14px 20px; line-height: 1.6; }
.calc { padding: clamp(20px, 3vw, 32px); border-radius: 22px; background: #fff; }
.calc label, .calc > b { display: block; margin-bottom: 8px; font-weight: 600; } .calc > b { margin-top: 18px; }
select { width: 100%; height: 50px; padding: 0 14px; border: 1.5px solid var(--field); border-radius: 12px; background: #fff; font-weight: 500; }
.grades { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 8px; }
.grades button { min-height: 46px; padding: 0 4px; border: 0; border-radius: 12px; background: var(--gray); font-size: 15px; font-weight: 600; } .grades [aria-pressed=true] { background: var(--ink); color: #fff; }
.calc p { margin: 20px 0 16px; font-size: 15px; } .calc strong { display: block; font-size: clamp(19px, 2.3vw, 25px); line-height: 1.4; color: var(--brand); }
.checks { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); align-items: center; gap: 32px 64px; }
.checks p { margin: 12px 0 24px; } .checks img { width: 100%; aspect-ratio: 1.45; object-fit: contain; border-radius: var(--radius); background: var(--panel); }
@media (max-width: 1000px) { .tiles { grid-template-columns: 1fr 1fr; } }
@media (max-width: 760px) { .laptop { left: 4%; } .tablet { right: -2%; } .phone { left: -3%; } .hero .wrap, .checks { grid-template-columns: minmax(0, 1fr); } .hero .wrap { padding-block: 20px 28px; } .say p { margin: 12px 0 20px; font-size: 16px; } }
@media (max-width: 620px) {
  .tiles { gap: 12px; padding-top: 20px; } .tiles a { height: 96px; padding: 0 2px 0 14px; } .tiles b { font-size: 15px; } .tiles small { display: none; } .tiles :is(img, svg) { width: 72px; }
  .gap { padding-top: 48px; } .gap:last-child { padding-bottom: 56px; }
}
</style>
