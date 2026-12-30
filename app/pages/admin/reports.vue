<script setup lang="ts">
const db = useDb(), { busy, run } = useBusy()
const month = ref(toLocalInput(new Date().toISOString()).slice(0, 7)), rows = ref<any[]>([])
const load = () => run(async () => {
  const [y, m] = month.value.split('-').map(Number) as [number, number]
  rows.value = await qAll(() => db.from('v_order_profit').select('*').gte('completed_at', new Date(y, m - 1, 1).toISOString()).lt('completed_at', new Date(y, m, 1).toISOString()).order('completed_at', { ascending: false }).order('order_id'))
})
onMounted(load); watch(month, v => { if (v) load() })
const sum = (k: string, r = rows.value) => r.reduce((a, x) => a + x[k], 0)
const channels = computed(() => Object.keys(CHANNEL).map(c => ({ c, r: rows.value.filter(x => x.channel === c) })).filter(x => x.r.length))
</script>
<template>
  <div class="head"><h1>Doanh thu, lãi</h1><label class="row"><span class="muted">Tháng</span><input v-model="month" type="month" style="width: 170px"></label></div>
  <p v-if="rows.some(r => r.has_missing_cost)" class="note">Có đơn chưa nhập đủ giá vốn, nên số lãi đang cao hơn thực tế. Các đơn này được đánh dấu bên dưới.</p>
  <section class="card"><dl class="dl"><dt>Đơn hoàn thành</dt><dd>{{ rows.length }}</dd><dt>Doanh thu</dt><dd>{{ money(sum('revenue')) }}</dd><dt>Giá vốn</dt><dd>{{ money(sum('cost')) }}</dd><dt class="total">Lãi gộp</dt><dd class="total">{{ money(sum('profit')) }}</dd></dl><p class="small muted" style="margin-top: 8px">Chưa trừ tiền ship shop chịu, mặt bằng và lương. Không tính hàng khách đã trả.</p></section>
  <div v-if="channels.length" class="table-wrap"><table><thead><tr><th>Kênh bán</th><th class="num">Số đơn</th><th class="num">Doanh thu</th><th class="num">Lãi gộp</th></tr></thead><tbody><tr v-for="x in channels" :key="x.c"><td>{{ CHANNEL[x.c]?.text }}</td><td class="num">{{ x.r.length }}</td><td class="num">{{ money(sum('revenue', x.r)) }}</td><td class="num">{{ money(sum('profit', x.r)) }}</td></tr></tbody></table></div>
  <div class="table-wrap"><table><thead><tr><th>Đơn</th><th>Hoàn thành</th><th class="num">Doanh thu</th><th class="num">Giá vốn</th><th class="num">Lãi</th></tr></thead><tbody><tr v-for="r in rows" :key="r.order_id"><td><NuxtLink :to="`/admin/orders/${r.order_id}`">{{ r.code }}</NuxtLink> <span v-if="r.has_missing_cost" class="tag amber">Thiếu giá vốn</span></td><td class="small">{{ dateTime(r.completed_at) }}</td><td class="num">{{ money(r.revenue) }}</td><td class="num">{{ money(r.cost) }}</td><td class="num strong" :class="{ neg: r.profit < 0 }">{{ money(r.profit) }}</td></tr></tbody></table><p v-if="!rows.length" class="empty">{{ busy ? 'Đang tải...' : 'Tháng này chưa có đơn hoàn thành' }}</p></div>
</template>
