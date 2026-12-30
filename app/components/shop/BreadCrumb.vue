<script setup lang="ts">
defineProps<{ items: [string, string?][] }>()
</script>
<template>
  <nav aria-label="Đường dẫn"><template v-for="([t, to], i) in items" :key="i"><template v-if="i"> / </template><NuxtLink v-if="to" :to="to">{{ t }}</NuxtLink><span v-else aria-current="page">{{ t }}</span></template></nav>
</template>
<style scoped>nav { margin-bottom: 14px; font-size: 14px; color: var(--muted); } a { color: inherit; }</style>
