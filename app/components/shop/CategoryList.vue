<script setup lang="ts">
import { ArrowLeftRight, ChevronRight, Headphones, Laptop, PackageOpen, Smartphone, Tablet, Tag } from 'lucide-vue-next'
// Danh sách danh mục: cột trái trang chủ và bảng "Danh mục" ở đầu trang
const { leaves } = useSite()
const icon = (name: string) => ({ tablet: Tablet, laptop: Laptop } as Record<string, any>)[deviceKind(name, name)] ?? Smartphone
const rows = computed(() => [
  ...leaves(false).map(c => ({ to: `/may-cu?dm=${c.slug}`, text: c.name, icon: icon(c.name) })),
  { to: '/phu-kien', text: 'Phụ kiện', icon: Headphones }, { to: '/may-moi', text: 'Máy mới', icon: PackageOpen },
  { to: '/may-cu?sale=1', text: 'Đang sale', icon: Tag }, { to: '/ban-may', text: 'Bán, đổi máy', icon: ArrowLeftRight }
])
</script>
<template>
  <ul class="cats"><li v-for="r in rows" :key="r.to"><NuxtLink :to="r.to"><component :is="r.icon" :size="20" aria-hidden="true" />{{ r.text }}<ChevronRight :size="16" class="go" aria-hidden="true" /></NuxtLink></li></ul>
</template>
<style scoped>
.cats { display: flex; flex-direction: column; justify-content: space-between; }
a { display: flex; align-items: center; gap: 10px; min-height: 38px; padding: 0 8px; white-space: nowrap; border-radius: 10px; color: var(--ink); font-size: 15px; font-weight: 600; text-decoration: none; }
a:hover { background: var(--brand-soft); color: var(--brand); }
svg { flex: none; color: var(--brand); } .go { margin-left: auto; color: var(--field); }
@media (max-width: 1000px) { a { min-height: 46px; } }
</style>
