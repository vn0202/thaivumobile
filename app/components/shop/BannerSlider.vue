<script setup lang="ts">
export type Slide = { key: string, tab: string, sub: string, title: string, text: string, price?: string, cta: string, to: string, images: string[], look: 'brand' | 'dark' | 'accent' }
const props = defineProps<{ slides: Slide[] }>()
const now = ref(0), hold = ref(false)
let timer: ReturnType<typeof setInterval> | undefined
const stop = () => { clearInterval(timer); timer = undefined }
const pick = (i: number) => { stop(); now.value = i }
onMounted(() => {
  if (props.slides.length < 2 || matchMedia('(prefers-reduced-motion: reduce)').matches) return
  timer = setInterval(() => { if (!hold.value && !document.hidden) now.value = (now.value + 1) % props.slides.length }, 6000)
})
onUnmounted(stop)
</script>
<template>
  <div class="slider" @mouseenter="hold = true" @mouseleave="hold = false" @focusin="hold = true" @focusout="hold = false">
    <div v-if="slides.length > 1" class="tabs" role="group" aria-label="Chọn banner"><button v-for="(s, i) in slides" :key="s.key" type="button" :aria-pressed="i === now" @click="pick(i)"><b>{{ s.tab }}</b><span>{{ s.sub }}</span></button></div>
    <div class="stage">
      <NuxtLink v-for="(s, i) in slides" :key="s.key" :to="s.to" class="slide" :class="[s.look, { on: i === now }]" :inert="i !== now">
        <span class="say"><strong>{{ s.title }}</strong><span>{{ s.text }}</span><em v-if="s.price">{{ s.price }}</em><i>{{ s.cta }}</i></span>
        <span class="pics" :class="{ two: s.images.length > 1 }"><img v-for="m in s.images" :key="m" :src="m" alt="" :loading="i ? 'lazy' : 'eager'"><DeviceArt v-if="!s.images.length" kind="pro" tone="#c3c7d1" /></span>
      </NuxtLink>
    </div>
  </div>
</template>
<style scoped>
.slider { display: flex; flex-direction: column; border-radius: 16px; background: #fff; overflow: hidden; }
.tabs { display: flex; }
.tabs button { flex: 1 1 0; min-width: 0; padding: 9px 10px; border: 0; border-bottom: 3px solid transparent; background: none; font-size: 13px; line-height: 1.4; color: var(--muted); }
.tabs :is(b, span) { display: block; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; } .tabs b { font-size: 14px; }
.tabs [aria-pressed=true] { border-color: var(--brand); } .tabs [aria-pressed=true] b { color: var(--brand); }
.tabs button:focus-visible { outline-offset: -3px; }
.stage { display: grid; flex: 1; }
.slide { grid-area: 1 / 1; display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 1fr); align-items: center; gap: 12px; min-height: 300px; padding: 20px 20px 20px 36px; text-decoration: none; opacity: 0; visibility: hidden; transition: opacity .4s, visibility .4s; }
.on { opacity: 1; visibility: visible; }
.brand { background: linear-gradient(120deg, var(--brand), var(--brand-dark)); color: var(--on-brand); }
.dark { background: linear-gradient(120deg, var(--brand-dark), color-mix(in srgb, var(--brand) 82%, white)); color: var(--on-brand); }
.accent { background: var(--accent); color: var(--on-accent); }
.say { display: flex; flex-direction: column; align-items: flex-start; gap: 8px; }
strong { font-size: clamp(22px, 2.5vw, 34px); font-weight: 800; line-height: 1.2; letter-spacing: -.02em; text-wrap: balance; }
em { font: 800 clamp(20px, 2.1vw, 28px)/1.3 var(--display); font-style: normal; } .slide:not(.accent) em { color: var(--accent); }
.slide i { margin-top: 8px; padding: 10px 20px; border-radius: 999px; background: #fff; color: #12131a; font-style: normal; font-weight: 600; font-size: 15px; } .accent i { background: var(--brand); color: var(--on-brand); }
.pics { position: relative; display: grid; place-items: center; } .pics > * { width: min(100%, 290px); aspect-ratio: 1; object-fit: contain; border-radius: 20px; }
.two { display: flex; } .two > * { width: 58%; } .two > * + * { margin-left: -16%; }
@media (max-width: 1000px) { .tabs { display: none; } }
@media (max-width: 620px) { .slide { grid-template-columns: minmax(0, 1.15fr) minmax(0, 1fr); min-height: 196px; padding: 14px 6px 14px 16px; gap: 4px; } .say { gap: 4px; font-size: 13px; } strong { font-size: 20px; } em { font-size: 18px; } .slide i { margin-top: 6px; padding: 7px 14px; font-size: 14px; } }
</style>
