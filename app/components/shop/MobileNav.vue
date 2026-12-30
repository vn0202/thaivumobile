<script setup lang="ts">
import { ArrowLeftRight, Home, LayoutGrid, Package } from 'lucide-vue-next'
const menu = useState('menu', () => false)
</script>
<template>
  <nav aria-label="Thanh dưới" class="mobile-nav">
    <NuxtLink to="/"><Home :size="22" aria-hidden="true" />Trang chủ</NuxtLink>
    <button type="button" :aria-expanded="menu" @click="menu = !menu"><LayoutGrid :size="22" aria-hidden="true" />Danh mục</button>
    <NuxtLink to="/ban-may"><ArrowLeftRight :size="22" aria-hidden="true" />Bán máy</NuxtLink>
    <NuxtLink to="/tra-cuu"><Package :size="22" aria-hidden="true" />Tra cứu</NuxtLink>
  </nav>
</template>
<style scoped>
nav { position: fixed; inset: auto 0 0; z-index: 30; display: none; grid-template-columns: repeat(4, 1fr); padding-bottom: env(safe-area-inset-bottom, 0px); border-top: 1px solid var(--line); background: #fff; }
nav > * { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 3px; height: 58px; border: 0; background: none; color: var(--muted); font-size: 13px; font-weight: 500; text-decoration: none; }
.router-link-exact-active, [aria-expanded=true] { color: var(--brand); }
:focus-visible { outline-offset: -3px; }
@media (max-width: 760px) { nav { display: grid; } }
</style>
