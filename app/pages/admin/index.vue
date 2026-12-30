<script setup lang="ts">
const db = useDb(), { isAdmin } = useSession()
const c = ref<any>(null), low = ref<any[]>([]), old = ref<any[]>([]), below = ref<any[]>([]), month = ref<any>(null)
const { run } = useBusy()
const count = async (t: string, f: (x: any) => any) => { const { count, error } = await f(db.from(t).select('*', { count: 'exact', head: true })); if (error) throw new Error(error.message); return count ?? 0 }
onMounted(() => run(async () => {
  const cut = new Date(Date.now() - 45 * 864e5).toISOString()
  const [pending, confirmed, shipping, bb, visits, inspecting, available] = await Promise.all([
    count('orders', x => x.eq('status', 'pending')), count('orders', x => x.eq('status', 'confirmed')), count('orders', x => x.eq('status', 'shipping')),
    count('buyback_requests', x => x.eq('status', 'new')), count('buyback_requests', x => x.eq('status', 'scheduled')),
    count('devices', x => x.eq('status', 'inspecting')), count('devices', x => x.eq('status', 'available'))])
  c.value = { pending, confirmed, shipping, bb, visits, inspecting, available }
  const acc = await qAll(() => db.from('product_variants').select('id,color,ram_gb,storage_gb,stock,reserved,low_stock_threshold,product:products!inner(name,tracking)').eq('product.tracking', 'quantity').eq('is_active', true).order('id'))
  low.value = acc.filter(v => v.stock - v.reserved <= v.low_stock_threshold)
  old.value = await q(db.from('devices').select('id,code,created_at,variant:product_variants(color,ram_gb,storage_gb,product:products(name))').eq('status', 'available').lt('created_at', cut).order('created_at').limit(10))
  if (isAdmin.value) {
    below.value = await q(db.from('v_device_margin').select('device_id,code,margin').eq('below_cost', true).limit(10))
    const now = new Date(), from = new Date(now.getFullYear(), now.getMonth(), 1).toISOString()
    const p = await qAll(() => db.from('v_order_profit').select('revenue,profit').gte('completed_at', from).order('order_id'))
    month.value = { n: p.length, revenue: p.reduce((a, x) => a + x.revenue, 0), profit: p.reduce((a, x) => a + x.profit, 0) }
  }
}))
</script>
<template>
  <div class="head"><h1>Tổng quan</h1>
    <div class="row"><NuxtLink class="btn" to="/admin/buyback?new=1">Thu mua máy</NuxtLink><NuxtLink class="btn primary" to="/admin/orders/new">Tạo đơn</NuxtLink></div></div>
  <div class="grid">
    <section class="card"><h2>Việc cần làm</h2>
      <ul class="todo">
        <li><NuxtLink to="/admin/orders?status=pending">Đơn chờ xác nhận</NuxtLink><b :class="{ neg: c?.pending }">{{ c?.pending ?? '–' }}</b></li>
        <li><NuxtLink to="/admin/orders?status=confirmed">Đơn chờ giao</NuxtLink><b>{{ c?.confirmed ?? '–' }}</b></li>
        <li><NuxtLink to="/admin/orders?status=shipping">Đơn đang giao</NuxtLink><b>{{ c?.shipping ?? '–' }}</b></li>
        <li><NuxtLink to="/admin/buyback?status=new">Yêu cầu bán máy mới</NuxtLink><b :class="{ neg: c?.bb }">{{ c?.bb ?? '–' }}</b></li>
        <li><NuxtLink to="/admin/buyback?status=scheduled">Khách hẹn mang máy đến</NuxtLink><b>{{ c?.visits ?? '–' }}</b></li>
        <li><NuxtLink to="/admin/devices?status=inspecting">Máy cần kiểm tra</NuxtLink><b>{{ c?.inspecting ?? '–' }}</b></li>
      </ul></section>
    <section class="card"><h2>Kho</h2>
      <ul class="todo"><li><NuxtLink to="/admin/devices?status=available">Máy đang bán</NuxtLink><b>{{ c?.available ?? '–' }}</b></li>
        <li v-for="v in low" :key="v.id"><NuxtLink to="/admin/accessories">{{ v.product.name }} {{ variantLabel(v) }}</NuxtLink><span class="tag" :class="v.stock - v.reserved ? 'amber' : 'red'">{{ v.stock - v.reserved ? 'Còn ' + (v.stock - v.reserved) : 'Hết hàng' }}</span></li></ul></section>
    <section v-if="isAdmin" class="card"><h2>Tháng này</h2>
      <ul class="todo"><li>Đơn hoàn thành<b>{{ month?.n ?? '–' }}</b></li><li>Doanh thu<b>{{ money(month?.revenue) }}</b></li><li>Lãi gộp<b>{{ money(month?.profit) }}</b></li>
        <li><NuxtLink to="/admin/reports">Xem báo cáo</NuxtLink></li></ul></section>
  </div>
  <section v-if="below.length" class="card stack tight"><h2>Máy đang bán dưới giá vốn</h2>
    <div class="row"><NuxtLink v-for="d in below" :key="d.device_id" class="tag red" :to="`/admin/devices/${d.device_id}`">{{ d.code }}: {{ money(d.margin) }}</NuxtLink></div></section>
  <section v-if="old.length" class="card stack tight"><h2>Máy tồn kho trên 45 ngày</h2>
    <ul class="todo"><li v-for="d in old" :key="d.id"><NuxtLink :to="`/admin/devices/${d.id}`">{{ d.code }} · {{ d.variant.product.name }} {{ variantLabel(d.variant) }}</NuxtLink><span class="muted">{{ daysSince(d.created_at) }} ngày</span></li></ul></section>
</template>
<style scoped>
.todo { list-style: none; margin: 8px 0 0; padding: 0; }
.todo li { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 8px 0; border-top: 1px solid var(--line); }
.todo li:first-child { border: 0; }
.todo b { font-variant-numeric: tabular-nums; }
</style>
