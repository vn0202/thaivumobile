<script setup lang="ts">
import { Check } from 'lucide-vue-next'
const db = useDb(), { ready, site, categoryName, accessoryIds } = useSite()
await ready
useSeoMeta({ title: 'Thái Vũ Mobile - Mua bán điện thoại, iPad, laptop cũ và mới', description: 'Mua bán, đổi điện thoại, iPad, laptop cũ và mới. Máy cũ ghi rõ loại, pin và phiếu kiểm tra từng chiếc.' })
const { data } = await useAsyncData('home', async () => {
  const [used, fresh] = await Promise.all([
    q<any[]>(db.from('v_used_devices').select(USED_COLS).eq('status', 'available').order('created_at', { ascending: false }).limit(8)),
    q<any[]>(db.from('v_variants').select(NEW_COLS).eq('in_stock', true).order('sale_price', { ascending: false }).limit(200))
  ])
  const acc = (r: any) => accessoryIds.value.includes(r.category_id)
  const machines = newCards(fresh.filter(r => !acc(r)), categoryName), extras = newCards(fresh.filter(acc), categoryName)
  const nExtra = Math.min(extras.length, Math.max(2, 8 - machines.length))
  return { used: (await withPhotos(db, used)).map(d => usedCard(d, categoryName(d.category_id))), fresh: [...machines.slice(0, 8 - nExtra), ...extras.slice(0, nExtra)] }
}, { default: () => ({ used: [] as CardItem[], fresh: [] as CardItem[] }) })
const { data: models } = await useBuybackPrices()

const TILES: Record<string, { kind: DeviceKind, tone: string, bg: string }> = {
  'dien-thoai': { kind: 'pro', tone: '#9db2ff', bg: '#e3e9ff' }, 'may-tinh-bang': { kind: 'tablet', tone: '#ffcf7d', bg: '#fff0cf' },
  'laptop': { kind: 'laptop', tone: '#8fd0da', bg: '#ddf3f5' }, 'phu-kien': { kind: 'buds', tone: '#f7a8bb', bg: '#fde3e9' }
}
const tiles = computed(() => site.value.categories.filter(c => !c.parent_id).slice(0, 4).map(c => ({
  ...c, ...TILES[c.slug] ?? { kind: 'phone' as DeviceKind, tone: '#c9b8f0', bg: '#efeafb' }, to: accessoryIds.value.includes(c.id) ? '/phu-kien' : `/may-cu?dm=${c.slug}`,
  sub: site.value.categories.filter(x => x.parent_id === c.id).slice(0, 2).map(x => x.name).join(', ')
})))
const CHECKS = Object.values(INSPECTION)
const pick = reactive({ id: models.value[0]?.id ?? '', grade: 'A' })
const range = computed(() => models.value.find(m => m.id === pick.id)?.prices[pick.grade])
</script>
<template>
  <div>
    <section class="hero"><div class="wrap">
      <div class="say"><h1>Lên đời máy, giá nhẹ tênh</h1><p>Máy mới và máy cũ cho bạn chọn. Từng chiếc máy cũ đều ghi rõ loại, pin và chỗ đã sửa.</p>
        <div class="go"><BaseButton to="/may-cu" kind="accent">Xem máy đang bán</BaseButton><BaseButton to="/ban-may" kind="outline">Bán máy cho shop</BaseButton></div></div>
      <div class="art" aria-hidden="true"><i /><DeviceArt kind="galaxy" tone="#ffb59e" /><DeviceArt kind="phone" tone="#8fe0d2" /><DeviceArt kind="pro" tone="#c9b8f0" /></div>
    </div></section>

    <section class="wrap tiles"><h2 class="sr">Danh mục</h2>
      <NuxtLink v-for="t in tiles" :key="t.id" :to="t.to" :style="{ background: t.bg }"><b>{{ t.name }}</b><span>{{ t.sub }}</span><DeviceArt :kind="t.kind" :tone="t.tone" /></NuxtLink></section>

    <ProductSection v-if="data.used.length" class="wrap gap" title="Máy cũ mới về" :items="data.used" :more="{ to: '/may-cu', text: 'Xem tất cả máy cũ' }" />

    <section class="trade"><div class="wrap">
      <div><h2>Máy cũ của bạn đang đáng giá bao nhiêu?</h2><p>{{ models.length ? 'Chọn máy và tình trạng để xem khoảng giá.' : 'Gửi tên máy và vài tấm ảnh, shop gọi lại báo giá.' }} Shop chốt giá khi xem máy trực tiếp, trả tiền ngay hoặc trừ vào máy bạn muốn lên đời.</p><BaseButton v-if="!models.length" to="/ban-may" large>Gửi yêu cầu bán máy</BaseButton></div>
      <div v-if="models.length" class="calc">
        <label for="model">Máy bạn đang dùng</label><select id="model" v-model="pick.id"><option v-for="m in models" :key="m.id" :value="m.id">{{ m.name }}</option></select>
        <b id="lv">Tình trạng</b>
        <div class="grades" role="group" aria-labelledby="lv"><button v-for="g in GRADES" :key="g" type="button" :aria-pressed="pick.grade === g" @click="pick.grade = g">{{ gradeText(g) }}</button></div>
        <p aria-live="polite"><span class="muted">Shop thu khoảng</span><strong>{{ range ? `${money(range[0])} – ${money(range[1])}` : 'Báo giá khi xem máy' }}</strong></p>
        <BaseButton :to="`/ban-may?may=${pick.id}&loai=${pick.grade}`" block>Gửi yêu cầu bán máy</BaseButton>
      </div></div></section>

    <ProductSection v-if="data.fresh.length" class="wrap gap" title="Máy mới, phụ kiện" :items="data.fresh" :more="{ to: '/may-moi', text: 'Xem tất cả máy mới' }" />

    <section class="wrap checks"><div><div class="list"><h2>Mỗi máy cũ có phiếu kiểm tra riêng</h2><p>Bạn đọc được phiếu ngay trên trang của chiếc máy đó, kèm ảnh thật và ghi chú trầy xước.</p>
      <ul><li v-for="c in CHECKS" :key="c"><i><Check :size="15" aria-hidden="true" /></i>{{ c }}</li></ul></div><DeviceArt kind="phone" tone="#9db2ff" /></div></section>
  </div>
</template>
<style scoped>
.hero { background: var(--brand); color: var(--on-brand); overflow: hidden; }
.hero .wrap { display: flex; flex-wrap: wrap; gap: 0 32px; }
.say { position: relative; z-index: 1; flex: 1 1 420px; min-width: 0; padding-block: clamp(28px, 6vw, 84px) clamp(28px, 6vw, 96px); }
h1 { font-size: clamp(36px, 5.4vw, 64px); }
.say p { max-width: 36ch; margin: 20px 0 28px; font-size: 18px; }
.go { display: flex; flex-wrap: wrap; gap: 12px; }
.art { position: relative; flex: 1 1 340px; min-width: 0; min-height: 330px; }
.art > * { position: absolute; }
.art i { left: 50%; top: 26px; width: min(560px, 118%); aspect-ratio: 1; translate: -50% 0; border-radius: 50%; background: var(--accent); }
.art svg:nth-of-type(1) { left: 0; top: 104px; width: 46%; rotate: -11deg; }
.art svg:nth-of-type(2) { right: 0; top: 96px; width: 46%; rotate: 11deg; }
.art svg:nth-of-type(3) { left: 21%; top: 44px; width: 62%; }
.tiles { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 16px; padding-top: 40px; }
.tiles a { position: relative; display: block; height: 200px; padding: 20px; border-radius: var(--radius); color: var(--ink); text-decoration: none; overflow: hidden; }
.tiles b { display: block; font: 700 20px/1.4 var(--display); } .tiles span { font-size: 14px; }
.tiles svg { position: absolute; right: -14px; bottom: -46px; width: 170px; transition: translate .25s; } .tiles a:hover svg { translate: 0 -8px; }
.gap { padding-block: 64px 0; }
.trade { margin-top: 72px; background: var(--accent); color: var(--on-accent); }
.trade .wrap { display: flex; flex-wrap: wrap; align-items: center; gap: 32px 48px; padding-block: 56px; }
.trade .wrap > * { flex: 1 1 340px; min-width: 0; }
.trade h2 { font-size: clamp(30px, 4vw, 48px); font-weight: 800; } .trade .wrap > div:first-child p { max-width: 48ch; margin-block: 16px 24px; font-size: 17px; }
.calc { padding: clamp(20px, 3vw, 32px); border-radius: 24px; background: #fff; color: var(--ink); }
.calc label, .calc > b { display: block; margin-bottom: 8px; font-weight: 600; } .calc > b { margin-top: 18px; }
select { width: 100%; height: 50px; padding: 0 14px; border: 1.5px solid var(--field); border-radius: 12px; background: #fff; font-weight: 500; }
.grades { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 8px; }
.grades button { min-height: 46px; padding: 0 4px; border: 0; border-radius: 12px; background: var(--gray); font-size: 15px; font-weight: 600; } .grades [aria-pressed=true] { background: var(--ink); color: #fff; }
.calc p { margin: 20px 0 16px; font-size: 15px; } .calc strong { display: block; font: 700 clamp(20px, 2.6vw, 28px)/1.3 var(--display); letter-spacing: -.02em; }
.checks { padding-block: 80px 88px; }
.checks > div { display: flex; flex-wrap: wrap; align-items: center; gap: 24px 56px; padding: clamp(24px, 5vw, 56px); border-radius: 28px; background: var(--brand-soft); }
.list { flex: 1 1 380px; min-width: 0; } .list p { max-width: 52ch; margin: 14px 0 24px; } .checks svg:not(li svg) { flex: 0 1 300px; margin-inline: auto; }
ul { display: grid; grid-template-columns: repeat(auto-fit, minmax(170px, 1fr)); gap: 12px 20px; } li { display: flex; align-items: center; gap: 10px; font-weight: 500; }
li i { flex: none; display: grid; place-items: center; width: 26px; height: 26px; border-radius: 50%; background: var(--brand); color: var(--on-brand); }
@media (max-width: 860px) { .tiles { grid-template-columns: 1fr 1fr; } }
@media (max-width: 620px) { .tiles { gap: 12px; } .tiles a { height: 170px; padding: 16px; } .tiles b { font-size: 17px; } .tiles svg { width: 130px; bottom: -40px; } .gap { padding-top: 48px; } .trade { margin-top: 48px; } .checks { padding-block: 48px 56px; } ul { grid-template-columns: 1fr 1fr; } }
</style>
