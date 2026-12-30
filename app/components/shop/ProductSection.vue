<script setup lang="ts">
defineProps<{ title: string, items: CardItem[], more?: { to: string, text: string } }>()
</script>
<template>
  <section>
    <div class="top"><h2>{{ title }}</h2><NuxtLink v-if="more" :to="more.to">{{ more.text }}</NuxtLink></div>
    <div class="cards"><ProductCard v-for="i in items" :key="i.key" :item="i" /></div>
  </section>
</template>
<style scoped>
.top { display: flex; flex-wrap: wrap; align-items: end; justify-content: space-between; gap: 4px 12px; margin-bottom: 24px; }
.cards { grid-template-columns: repeat(4, minmax(0, 1fr)); }
@media (max-width: 760px) { .cards { grid-template-columns: repeat(2, minmax(0, 1fr)); } }
a:not(.card-link) { padding-block: 8px; font-weight: 600; }
</style>
