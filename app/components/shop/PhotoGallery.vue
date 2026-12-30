<script setup lang="ts">
const props = defineProps<{ images: string[], name: string, kind: DeviceKind, tone: string, bg: string }>()
const i = ref(0)
watch(() => props.images, () => { i.value = 0 })

// Kính lúp: chỉ khi dùng chuột, màn hình cảm ứng không có thao tác rê
const ZOOM = 2.5, R = 100
const img = ref<HTMLImageElement>(), lens = ref<Record<string, string> | null>(null)
watch(i, () => { lens.value = null })
function look(e: PointerEvent) {
  const el = img.value
  if (e.pointerType !== 'mouse' || !el?.naturalWidth) return
  const box = el.getBoundingClientRect(), x = e.clientX - box.left, y = e.clientY - box.top
  // ảnh được thu vừa khung nên phải tính phần ảnh thật sự hiện ra
  const fit = Math.min(box.width / el.naturalWidth, box.height / el.naturalHeight), w = el.naturalWidth * fit, h = el.naturalHeight * fit
  const left = (box.width - w) / 2, top = (box.height - h) / 2
  if (x < left || x > left + w || y < top || y > top + h) { lens.value = null; return }
  lens.value = {
    transform: `translate(${x - R}px, ${y - R}px)`, backgroundImage: `url(${JSON.stringify(el.currentSrc || el.src)})`,
    backgroundSize: `${w * ZOOM}px ${h * ZOOM}px`, backgroundPosition: `${R - (x - left) * ZOOM}px ${R - (y - top) * ZOOM}px`
  }
}
</script>
<template>
  <div>
    <div class="main" :class="{ looking: lens }" @pointermove="look" @pointerleave="lens = null" :style="{ background: images.length ? 'var(--panel)' : bg }">
      <img v-if="images.length" ref="img" :src="images[i]" :alt="`${name}, ảnh ${i + 1} trên ${images.length}`" fetchpriority="high">
      <DeviceArt v-else :kind="kind" :tone="tone" class="art" />
      <div v-if="lens" class="lens" :style="lens" aria-hidden="true" />
    </div>
    <div v-if="images.length > 1" class="thumbs" role="group" aria-label="Ảnh của máy">
      <button v-for="(u, n) in images" :key="u" type="button" :aria-label="`Xem ảnh ${n + 1}`" :aria-pressed="n === i" @click="i = n"><img :src="u" alt="" loading="lazy"></button>
    </div>
  </div>
</template>
<style scoped>
.main { position: relative; display: grid; place-items: center; aspect-ratio: 1.45; border-radius: 14px; overflow: hidden; }
.main img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: contain; }
/* viền nằm ngoài (box-shadow) để phần ảnh trong kính khớp đúng vị trí chuột */
.lens { position: absolute; left: 0; top: 0; width: 200px; height: 200px; border-radius: 50%; background-color: var(--panel); background-repeat: no-repeat; box-shadow: 0 0 0 3px #fff, 0 8px 28px 3px rgb(18 19 26 / .35); pointer-events: none; }
.looking { cursor: none; }
.art { width: 44%; }
.thumbs { display: grid; grid-template-columns: repeat(auto-fill, 76px); gap: 10px; margin-top: 12px; }
button { padding: 0; aspect-ratio: 1; border: 2px solid transparent; border-radius: 12px; background: var(--panel); overflow: hidden; }
button[aria-pressed=true] { border-color: var(--brand); }
button img { width: 100%; height: 100%; object-fit: cover; }
@media (max-width: 760px) { .main { aspect-ratio: 1.1; } .art { width: 62%; } }
</style>
