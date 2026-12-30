<script setup lang="ts">
import { Package, Search, ShoppingBag } from 'lucide-vue-next'
const { leaves } = useSite(), { count } = useCart(), route = useRoute()
const term = ref(String(route.query.q ?? ''))
watch(() => route.fullPath, () => { term.value = String(route.query.q ?? '') })
const search = () => { if (term.value.trim()) navigateTo({ path: '/tim-kiem', query: { q: term.value.trim() } }) }
</script>
<template>
  <header>
    <div class="wrap">
      <div class="top">
        <NuxtLink to="/" class="home" aria-label="Thái Vũ Mobile, về trang chủ"><SiteLogo /></NuxtLink>
        <form role="search" action="/tim-kiem" @submit.prevent="search">
          <Search :size="20" aria-hidden="true" /><input v-model="term" type="search" name="q" aria-label="Tìm sản phẩm" placeholder="Bạn tìm máy gì?" maxlength="60" enterkeyhint="search">
        </form>
        <NuxtLink to="/tra-cuu" class="icon track" aria-label="Tra cứu đơn hàng và bảo hành"><Package :size="22" /></NuxtLink>
        <NuxtLink to="/dat-hang" class="icon" :aria-label="`Giỏ hàng, ${count} món`"><ShoppingBag :size="22" /><i v-if="count">{{ count }}</i></NuxtLink>
      </div>
      <nav aria-label="Danh mục">
        <NuxtLink to="/may-cu">Máy cũ</NuxtLink><NuxtLink to="/may-moi">Máy mới</NuxtLink>
        <NuxtLink v-for="c in leaves(false)" :key="c.id" :to="`/may-cu?dm=${c.slug}`">{{ c.name }}</NuxtLink>
        <NuxtLink to="/phu-kien">Phụ kiện</NuxtLink><NuxtLink to="/ban-may" class="sell">Bán máy cho shop</NuxtLink>
      </nav>
    </div>
  </header>
</template>
<style scoped>
header { background: var(--brand); color: var(--on-brand); }
.wrap { padding-top: 14px; }
.top { display: flex; flex-wrap: wrap; align-items: center; gap: 10px 12px; }
a { color: inherit; text-decoration: none; }
form { flex: 1 1 0; min-width: 0; display: flex; align-items: center; gap: 10px; height: 46px; margin-inline: clamp(0px, 3vw, 40px); padding: 0 16px; border-radius: 999px; background: #fff; color: var(--muted); }
form:focus-within { outline: 3px solid var(--accent); }
input { flex: 1; min-width: 0; height: 100%; border: 0; outline: 0; background: none; color: var(--ink); }
input:focus-visible { box-shadow: none; }
input::placeholder { color: var(--muted); opacity: 1; }
.icon { position: relative; display: grid; place-items: center; width: 44px; height: 44px; border-radius: 50%; }
.icon:hover { background: rgb(255 255 255 / .16); }
.track { margin-right: -8px; }
.icon i { position: absolute; top: 3px; right: 2px; min-width: 18px; padding: 0 4px; border-radius: 9px; background: var(--accent); color: var(--on-accent); font: 700 12px/18px 'Be Vietnam Pro', sans-serif; text-align: center; }
nav { display: flex; margin-inline: -12px; padding-block: 8px; overflow-x: auto; scrollbar-width: none; }
nav a { flex: none; padding: 10px 12px; border-radius: 10px; font-size: 15px; font-weight: 500; }
nav a:hover { text-decoration: underline; text-underline-offset: 4px; }
:focus-visible { outline-color: var(--accent); outline-offset: -2px; box-shadow: none; }
.sell { color: var(--accent); font-weight: 600; }
@media (max-width: 620px) { form { order: 3; flex-basis: 100%; margin: 0; } .track { margin-left: auto; } }
</style>
