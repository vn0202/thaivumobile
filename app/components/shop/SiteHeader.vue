<script setup lang="ts">
import { ClipboardCheck, LayoutGrid, Package, Phone, Repeat2, Search, ShieldCheck, ShoppingBag, X } from 'lucide-vue-next'
const { hotline } = useSite(), { count } = useCart(), route = useRoute(), menu = useState('menu', () => false)
const term = ref(String(route.query.q ?? ''))
watch(() => route.fullPath, () => { term.value = String(route.query.q ?? ''); menu.value = false })
const search = () => { if (term.value.trim()) navigateTo({ path: '/tim-kiem', query: { q: term.value.trim() } }) }
</script>
<template>
  <header @keydown.esc="menu = false">
    <div class="strip"><div class="wrap">
      <span><ClipboardCheck :size="15" aria-hidden="true" />Máy cũ có phiếu kiểm tra từng chiếc</span>
      <NuxtLink to="/ban-may?doi=1"><Repeat2 :size="15" aria-hidden="true" />Đổi máy cũ, bù tiền</NuxtLink>
      <NuxtLink to="/tra-cuu?muc=bao-hanh"><ShieldCheck :size="15" aria-hidden="true" />Tra cứu bảo hành</NuxtLink>
      <a v-if="hotline" :href="`tel:${hotline.replace(/[^\d+]/g, '')}`"><Phone :size="15" aria-hidden="true" />{{ hotline }}</a>
    </div></div>
    <div class="bar"><div class="wrap">
      <NuxtLink to="/" class="home" aria-label="Thái Vũ Mobile, về trang chủ"><SiteLogo /></NuxtLink>
      <button type="button" class="pill cat" :aria-expanded="menu" aria-controls="menu" @click="menu = !menu"><LayoutGrid :size="20" aria-hidden="true" />Danh mục</button>
      <form role="search" action="/tim-kiem" @submit.prevent="search">
        <Search :size="20" aria-hidden="true" /><input v-model="term" type="search" name="q" aria-label="Tìm sản phẩm" placeholder="Tìm máy" maxlength="60" enterkeyhint="search">
      </form>
      <NuxtLink to="/tra-cuu" class="pill track" aria-label="Tra cứu đơn hàng và bảo hành"><Package :size="21" aria-hidden="true" /><span>Tra cứu đơn</span></NuxtLink>
      <NuxtLink to="/dat-hang" class="pill cart" :aria-label="`Giỏ hàng, ${count} món`"><ShoppingBag :size="21" aria-hidden="true" /><span>Giỏ hàng</span><i v-if="count">{{ count }}</i></NuxtLink>
      <div v-show="menu" id="menu" class="menu"><div><b>Danh mục</b><button type="button" aria-label="Đóng danh mục" @click="menu = false"><X :size="22" /></button></div><CategoryList @click="menu = false" /></div>
    </div></div>
    <div v-show="menu" class="shade" @click="menu = false" />
  </header>
</template>
<style scoped>
header { position: sticky; top: -34px; z-index: 40; background: var(--brand); color: var(--on-brand); }
a { color: inherit; text-decoration: none; }
.strip { background: var(--brand-dark); font-size: 13px; }
.strip .wrap { display: flex; justify-content: center; gap: 36px; height: 34px; align-items: center; }
.strip :is(a, span) { display: inline-flex; align-items: center; gap: 6px; white-space: nowrap; } .strip a:hover { text-decoration: underline; }
.bar .wrap { position: relative; display: flex; align-items: center; gap: 12px; height: 68px; }
.pill { position: relative; flex: none; display: inline-flex; align-items: center; gap: 8px; height: 44px; padding: 0 14px; border: 0; border-radius: 12px; background: rgb(255 255 255 / .16); color: inherit; font-size: 15px; font-weight: 500; }
.pill:hover { background: rgb(255 255 255 / .28); }
.home { margin-right: 6px; }
form { flex: 1 1 0; min-width: 0; display: flex; align-items: center; gap: 10px; height: 44px; padding: 0 14px; border-radius: 12px; background: #fff; color: var(--muted); }
form:focus-within { outline: 3px solid var(--accent); }
form svg { flex: none; } input { flex: 1; min-width: 0; width: 100%; height: 100%; border: 0; outline: 0; background: none; color: var(--ink); }
input:focus-visible { box-shadow: none; } input::placeholder { color: var(--muted); opacity: 1; }
.pill i { min-width: 20px; padding: 0 5px; border-radius: 10px; background: var(--accent); color: var(--on-accent); font: 700 13px/20px var(--display); text-align: center; }
:focus-visible { outline-color: var(--accent); box-shadow: none; }
.menu { position: absolute; z-index: 2; top: 62px; left: 20px; width: 300px; max-height: calc(100dvh - 90px); padding: 12px; overflow-y: auto; border-radius: 16px; background: #fff; color: var(--ink); box-shadow: 0 16px 40px rgb(18 19 26 / .28); }
.menu > div { display: flex; align-items: center; justify-content: space-between; padding: 0 0 6px 10px; } .menu button { display: grid; place-items: center; width: 44px; height: 44px; border: 0; background: none; }
.menu :focus-visible { outline-color: var(--ink); }
.shade { position: fixed; z-index: -1; inset: 0; background: rgb(18 19 26 / .5); }
@media (max-width: 1000px) { .pill span { display: none; } .strip .wrap { gap: 20px; } }
@media (max-width: 760px) {
  header { top: 0; } .strip, .cat, .track { display: none; } .bar .wrap { gap: 10px; height: 60px; padding-inline: 14px; }
  .home { margin: 0; } .home :deep(.logo) { font-size: 17px; } form { height: 42px; } .cart { width: 44px; padding: 0; justify-content: center; background: none; } .cart i { position: absolute; top: 1px; right: -2px; }
  .menu { position: fixed; inset: 70px 14px auto; width: auto; max-height: calc(100dvh - 150px); }
}
</style>
