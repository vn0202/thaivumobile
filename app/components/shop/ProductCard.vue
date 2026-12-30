<script setup lang="ts">
defineProps<{ item: CardItem }>()
</script>
<template>
  <NuxtLink :to="item.href" class="card-link">
    <div class="pic" :style="{ background: item.image ? 'var(--panel)' : item.bg }">
      <img v-if="item.image" :src="item.image" alt="" loading="lazy" decoding="async">
      <DeviceArt v-else :kind="item.kind" :tone="item.tone" class="art" />
      <span v-if="item.listPrice > item.price" class="off">-{{ shortMoney(item.listPrice - item.price) }}</span>
    </div>
    <div class="info">
      <h3>{{ item.name }}</h3>
      <div v-if="item.used" class="state">
        <b>{{ item.grade }}</b>
        <span v-if="item.battery" class="pin"><i aria-hidden="true"><i :style="{ width: item.battery + '%' }" /></i>Pin {{ item.battery }}%</span>
      </div>
      <p v-else>{{ item.note }}</p>
      <PriceTag :price="item.price" :list-price="item.listPrice" />
    </div>
  </NuxtLink>
</template>
<style scoped>
.card-link { display: flex; flex-direction: column; border-radius: var(--radius); color: var(--ink); text-decoration: none; }
.pic { position: relative; display: grid; place-items: center; aspect-ratio: 1 / 1.04; border-radius: var(--radius); overflow: hidden; }
.pic img { width: 100%; height: 100%; object-fit: cover; }
.pic img, .art { transition: scale .25s; }
.art { width: 70%; }
.card-link:hover :is(img, .art) { scale: 1.04; }
.off { position: absolute; top: 12px; left: 12px; padding: 4px 10px; border-radius: 999px; background: var(--accent); color: var(--on-accent); font-size: 14px; font-weight: 700; line-height: 1.4; }
.info { display: flex; flex-direction: column; gap: 6px; padding: 14px 2px 0; }
h3 { font-size: 17px; font-weight: 600; line-height: 1.3; letter-spacing: 0; text-wrap: wrap; }
.card-link:hover h3 { color: var(--brand); }
.state { display: flex; flex-wrap: wrap; align-items: center; gap: 6px 10px; font-size: 14px; }
.state b { padding: 2px 9px; border-radius: 7px; background: var(--ink); color: #fff; font-weight: 600; }
.pin { display: inline-flex; align-items: center; gap: 6px; white-space: nowrap; }
.pin > i { width: 26px; height: 13px; padding: 1.5px; border: 1.5px solid var(--ink); border-radius: 4px; }
.pin i i { display: block; height: 100%; border-radius: 1.5px; background: var(--brand); }
p { padding-block: 2px; font-size: 14px; color: var(--muted); }
@media (max-width: 620px) { .info { padding-top: 10px; } h3 { font-size: 15px; } .off { top: 8px; left: 8px; } .state, p { font-size: 13px; } .state { gap: 6px; } }
</style>
