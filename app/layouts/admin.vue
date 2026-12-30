<script setup lang="ts">
import '~/assets/admin.css'
import { BadgePercent, Boxes, ChartColumn, ClipboardList, History, House, LogOut, Menu, PackageSearch, Settings, ShieldCheck, Smartphone, Tags, HandCoins, X } from 'lucide-vue-next'
const { profile, isAdmin, signOut } = useSession()
const db = useDb(), route = useRoute()
const open = ref(false), counts = ref({ orders: 0, buyback: 0 })
const nav = computed(() => [
  { to: '/admin', text: 'Tổng quan', icon: House, exact: true },
  { to: '/admin/orders', text: 'Đơn hàng', icon: ClipboardList, n: counts.value.orders },
  { to: '/admin/devices', text: 'Kho máy', icon: Smartphone },
  { to: '/admin/accessories', text: 'Phụ kiện', icon: Boxes },
  { to: '/admin/buyback', text: 'Thu mua', icon: HandCoins, n: counts.value.buyback },
  { to: '/admin/warranty', text: 'Bảo hành', icon: ShieldCheck },
  { to: '/admin/products', text: 'Sản phẩm', icon: PackageSearch },
  { to: '/admin/catalog', text: 'Danh mục, hãng', icon: Tags },
  ...(isAdmin.value ? [
    { to: '/admin/promotions', text: 'Ưu đãi', icon: BadgePercent },
    { to: '/admin/reports', text: 'Doanh thu, lãi', icon: ChartColumn },
    { to: '/admin/logs', text: 'Nhật ký', icon: History },
    { to: '/admin/settings', text: 'Cài đặt', icon: Settings }] : [])
])
const on = (n: any) => n.exact ? route.path === n.to : route.path.startsWith(n.to)
async function refresh() {
  const [o, b] = await Promise.all([
    db.from('orders').select('id', { count: 'exact', head: true }).eq('status', 'pending'),
    db.from('buyback_requests').select('id', { count: 'exact', head: true }).eq('status', 'new')])
  counts.value = { orders: o.count ?? 0, buyback: b.count ?? 0 }
}
let timer: any
onMounted(() => { refresh(); timer = setInterval(() => { if (!document.hidden) refresh() }, 60_000) })
onUnmounted(() => clearInterval(timer))
watch(() => route.path, () => { open.value = false; refresh() })
</script>
<template>
  <div class="shell">
    <header class="bar"><button class="btn icon" :aria-expanded="open" aria-label="Mở menu" @click="open = !open"><X v-if="open" /><Menu v-else /></button><b>Thái Vũ Mobile</b></header>
    <aside :class="{ open }">
      <b class="brand">Thái Vũ Mobile</b>
      <nav aria-label="Quản trị">
        <NuxtLink v-for="n in nav" :key="n.to" :to="n.to" :class="{ on: on(n) }" :aria-current="on(n) ? 'page' : undefined"><component :is="n.icon" /><span>{{ n.text }}</span><i v-if="n.n">{{ n.n }}</i></NuxtLink>
      </nav>
      <div class="me"><div class="small wrap"><b>{{ profile?.full_name || profile?.email }}</b><br>{{ ROLE[profile?.role ?? '']?.text }}</div>
        <button class="btn icon" title="Đăng xuất" aria-label="Đăng xuất" @click="signOut"><LogOut /></button></div>
    </aside>
    <main class="stack"><slot /></main>
  </div>
</template>
<style scoped>
.shell { display: grid; grid-template-columns: 224px minmax(0, 1fr); min-height: 100dvh; }
aside { position: sticky; top: 0; height: 100dvh; display: flex; flex-direction: column; padding: 16px 12px; background: #fff; border-right: 1px solid var(--line); overflow-y: auto; }
.brand { padding: 0 10px 16px; font-size: 17px; }
nav { display: flex; flex-direction: column; gap: 2px; flex: 1; }
nav a { display: flex; align-items: center; gap: 10px; min-height: 40px; padding: 0 10px; border-radius: 8px; color: #35455a; font-weight: 500; }
nav a:hover { background: var(--bg); text-decoration: none; }
nav a.on { background: var(--brand-soft); color: var(--brand-dark); }
nav svg { width: 18px; height: 18px; flex: none; }
nav span { flex: 1; }
nav i { min-width: 22px; padding: 1px 6px; border-radius: 11px; background: var(--red); color: #fff; font-size: 12px; font-weight: 600; line-height: 20px; font-style: normal; text-align: center; }
.me { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-top: 16px; padding: 12px 4px 0 10px; border-top: 1px solid var(--line); }
main { padding: 24px; max-width: 1240px; width: 100%; }
.bar { display: none; }
@media (max-width: 860px) {
  .shell { display: block; }
  .bar { position: sticky; top: 0; z-index: 40; display: flex; align-items: center; gap: 8px; height: 52px; padding: 0 12px; background: #fff; border-bottom: 1px solid var(--line); }
  aside { position: fixed; z-index: 39; inset: 52px 0 0; height: auto; display: none; border: 0; }
  aside.open { display: flex; }
  .brand { display: none; }
  main { padding: 16px 12px 40px; }
}
</style>
