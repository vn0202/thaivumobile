<script setup lang="ts">
const db = useDb(), route = useRoute(), { ready, categoryName, accessoryIds } = useSite()
await ready
const term = computed(() => cleanTerm(String(route.query.q ?? '')).slice(0, 60).replace(/\s+/g, ' '))
const { data, error, refresh } = await useAsyncData('search', async () => {
  const empty = { used: [] as CardItem[], fresh: [] as CardItem[], accessories: [] as CardItem[] }
  if (!term.value) return empty
  // mỗi từ phải có trong tên, để "iphone 128 tím" vẫn ra đúng máy
  const words = term.value.split(' ').slice(0, 6)
  const match = (x: any) => words.reduce((y, w) => /^\d+(gb)?$/i.test(w) ? y.or(`product_name.ilike.%${w}%,storage_gb.eq.${parseInt(w) % 1e6}`) : y.or(`product_name.ilike.%${w}%,color.ilike.%${w}%`), x)
  const [u, n] = await Promise.all([
    q<any[]>(match(db.from('v_used_devices').select(USED_COLS).eq('status', 'available')).order('created_at', { ascending: false }).limit(24)),
    q<any[]>(match(db.from('v_variants').select(NEW_COLS).eq('in_stock', true)).order('product_name').limit(200))
  ])
  const acc = (r: any) => accessoryIds.value.includes(r.category_id)
  return {
    used: (await withPhotos(db, u)).map(d => usedCard(d, categoryName(d.category_id))),
    fresh: newCards(n.filter(r => !acc(r)), categoryName).slice(0, 24), accessories: newCards(n.filter(acc), categoryName).slice(0, 24)
  }
}, { watch: [term], default: () => ({ used: [], fresh: [], accessories: [] }) })
const none = computed(() => !data.value.used.length && !data.value.fresh.length && !data.value.accessories.length)
useHead({ title: () => `Tìm ${term.value} - Thái Vũ Mobile`, meta: [{ name: 'robots', content: 'noindex' }] })
</script>
<template>
  <div class="sheet"><div class="wrap page stack">
    <h1>{{ term ? `Kết quả cho “${term}”` : 'Tìm sản phẩm' }}</h1>
    <div v-if="error"><p>Chưa tìm được lúc này.</p><br><BaseButton @click="refresh()">Thử lại</BaseButton></div>
    <div v-else-if="none" class="none"><p>{{ term ? 'Chưa có máy nào khớp. Thử gõ ngắn hơn, ví dụ “iPhone 13”.' : 'Gõ tên máy vào ô tìm kiếm phía trên.' }}</p><BaseButton to="/may-cu">Xem máy cũ</BaseButton></div>
    <ProductSection v-if="data.used.length" title="Máy cũ" :items="data.used" />
    <ProductSection v-if="data.fresh.length" title="Máy mới" :items="data.fresh" />
    <ProductSection v-if="data.accessories.length" title="Phụ kiện" :items="data.accessories" />
  </div></div>
</template>
<style scoped>.stack { gap: 16px; } h1 { font-size: clamp(22px, 3vw, 30px); } .none p { margin-bottom: 20px; }</style>
