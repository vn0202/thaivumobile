<script setup lang="ts">
defineProps<{ title: string, items: CardItem[], more?: { to: string, text: string }, row?: boolean }>()
</script>
<template>
  <section class="box">
    <div class="top"><h2>{{ title }}</h2><NuxtLink v-if="more" :to="more.to">{{ more.text }}</NuxtLink></div>
    <ScrollRow v-if="row" :items="items" />
    <div v-else class="cards"><ProductCard v-for="i in items" :key="i.key" :item="i" /></div>
  </section>
</template>
<style scoped>
.top { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 4px 12px; margin-bottom: 14px; }
a:not(.card-link) { padding-block: 8px; font-size: 15px; font-weight: 600; text-decoration: none; }
</style>
