<script setup lang="ts">
import { MapPin, Phone } from 'lucide-vue-next'
// Địa chỉ và số gọi của shop, tự ẩn khi chưa điền trong Cài đặt
const { site, hotline } = useSite()
const places = computed(() => site.value.stores.length ? site.value.stores.map(s => [s.address, s.opening_hours && `mở cửa ${s.opening_hours}`].filter(Boolean).join(', ')).filter(Boolean) : [site.value.contact.address].filter(Boolean))
</script>
<template>
  <section v-if="places.length || hotline" class="box">
    <h2>Xem máy tại shop</h2>
    <p v-for="a in places" :key="a"><MapPin :size="19" aria-hidden="true" />{{ a }}</p>
    <p v-if="hotline"><Phone :size="19" aria-hidden="true" /><a :href="`tel:${hotline.replace(/[^\d+]/g, '')}`">{{ hotline }}</a></p>
  </section>
</template>
<style scoped>p { display: flex; gap: 10px; margin-top: 10px; } svg { flex: none; margin-top: 2px; color: var(--brand); } a { font-weight: 600; }</style>
