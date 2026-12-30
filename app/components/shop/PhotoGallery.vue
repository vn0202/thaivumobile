<script setup lang="ts">
const props = defineProps<{ images: string[], name: string, kind: DeviceKind, tone: string, bg: string }>()
const i = ref(0)
watch(() => props.images, () => { i.value = 0 })
</script>
<template>
  <div>
    <div class="main" :style="{ background: images.length ? 'var(--panel)' : bg }">
      <img v-if="images.length" :src="images[i]" :alt="`${name}, ảnh ${i + 1} trên ${images.length}`" fetchpriority="high">
      <DeviceArt v-else :kind="kind" :tone="tone" class="art" />
    </div>
    <div v-if="images.length > 1" class="thumbs" role="group" aria-label="Ảnh của máy">
      <button v-for="(u, n) in images" :key="u" type="button" :aria-label="`Xem ảnh ${n + 1}`" :aria-pressed="n === i" @click="i = n"><img :src="u" alt="" loading="lazy"></button>
    </div>
  </div>
</template>
<style scoped>
.main { position: relative; display: grid; place-items: center; aspect-ratio: 1.45; border-radius: 14px; overflow: hidden; }
.main img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: contain; }
.art { width: 44%; }
.thumbs { display: grid; grid-template-columns: repeat(auto-fill, 76px); gap: 10px; margin-top: 12px; }
button { padding: 0; aspect-ratio: 1; border: 2px solid transparent; border-radius: 12px; background: var(--panel); overflow: hidden; }
button[aria-pressed=true] { border-color: var(--brand); }
button img { width: 100%; height: 100%; object-fit: cover; }
@media (max-width: 760px) { .main { aspect-ratio: 1.1; } .art { width: 62%; } }
</style>
