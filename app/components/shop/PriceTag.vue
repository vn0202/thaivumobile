<script setup lang="ts">
defineProps<{ price: number, listPrice?: number | null, large?: boolean }>()
</script>
<template>
  <div class="price" :class="{ large }">
    <span><span class="sr">Giá </span>{{ money(price) }}</span>
    <s v-if="listPrice && listPrice > price"><span class="sr">giá gốc </span>{{ money(listPrice) }}</s>
    <slot />
  </div>
</template>
<style scoped>
.price { display: flex; flex-wrap: wrap; align-items: baseline; gap: 2px 10px; }
.price > span:first-child { font: 700 20px/1.3 var(--display); }
s { color: var(--muted); font-size: 14px; }
.large { gap: 4px 14px; }
.large > span:first-child { font-weight: 800; font-size: 36px; line-height: 1.2; letter-spacing: -.02em; color: var(--brand); }
.large s { font-size: 18px; }
@media (max-width: 620px) { .price > span:first-child { font-size: 17px; } .large > span:first-child { font-size: 32px; } }
</style>
