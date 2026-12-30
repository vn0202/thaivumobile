<script setup lang="ts">
import { ChevronLeft, ChevronRight } from 'lucide-vue-next'
// Một hàng thẻ sản phẩm vuốt ngang, có nút tới lui khi hàng dài hơn khung
defineProps<{ items: CardItem[] }>()
const el = ref<HTMLElement>(), back = ref(false), next = ref(false)
const check = () => { const e = el.value; if (e) { back.value = e.scrollLeft > 4; next.value = e.scrollLeft + e.clientWidth < e.scrollWidth - 4 } }
const move = (d: number) => el.value?.scrollBy({ left: d * el.value.clientWidth, behavior: 'smooth' })
let ro: ResizeObserver | undefined
onMounted(() => { ro = new ResizeObserver(check); ro.observe(el.value!) })
onUnmounted(() => ro?.disconnect())
onUpdated(check)
</script>
<template>
  <div class="scroller">
    <div ref="el" class="row" @scroll.passive="check"><ProductCard v-for="i in items" :key="i.key" :item="i" /></div>
    <button v-show="back" type="button" aria-label="Xem các máy trước" @click="move(-1)"><ChevronLeft :size="22" /></button>
    <button v-show="next" type="button" class="next" aria-label="Xem thêm máy" @click="move(1)"><ChevronRight :size="22" /></button>
  </div>
</template>
<style scoped>
.scroller { position: relative; }
.row { display: flex; gap: 12px; padding: 2px; overflow-x: auto; scroll-snap-type: x proximity; scrollbar-width: none; }
.row > * { flex: 0 0 calc((100% - 48px) / 5); min-width: 0; scroll-snap-align: start; }
button { position: absolute; left: -6px; top: 34%; display: grid; place-items: center; width: 44px; height: 44px; border: 1px solid var(--line); border-radius: 50%; background: #fff; box-shadow: 0 4px 14px rgb(18 19 26 / .16); }
.next { left: auto; right: -6px; }
@media (max-width: 1000px) { .row > * { flex-basis: calc((100% - 24px) / 3); } }
@media (max-width: 620px) { .row { gap: 10px; } .row > * { flex-basis: 45%; } button { display: none; } }
</style>
