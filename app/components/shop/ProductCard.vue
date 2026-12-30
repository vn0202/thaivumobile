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
.card-link { position: relative; display: flex; flex-direction: column; padding: 10px; border-radius: 16px; background: #fff; box-shadow: 0 0 0 1px var(--line); color: var(--ink); text-decoration: none; overflow: hidden; transition: box-shadow .2s; }
.card-link:hover { box-shadow: 0 0 0 1px var(--brand), 0 8px 20px rgb(18 19 26 / .1); }
.pic { display: grid; place-items: center; aspect-ratio: 1; border-radius: 12px; overflow: hidden; }
.pic img { width: 100%; height: 100%; object-fit: cover; }
.art { width: 70%; }
.off { position: absolute; z-index: 1; top: 0; left: 0; padding: 4px 12px; border-radius: 0 0 12px; background: var(--accent); color: var(--on-accent); font-size: 14px; font-weight: 700; line-height: 1.4; }
.info { display: flex; flex: 1; flex-direction: column; gap: 6px; padding: 12px 2px 4px; }
h3 { font-size: 15px; font-weight: 600; line-height: 1.4; letter-spacing: 0; text-wrap: wrap; }
.card-link:hover h3 { color: var(--brand); }
.state { display: flex; flex-wrap: wrap; align-items: center; gap: 6px 10px; font-size: 14px; }
.state b { padding: 2px 8px; border-radius: 6px; background: var(--gray); font-weight: 600; }
.pin { display: inline-flex; align-items: center; gap: 6px; white-space: nowrap; }
.pin > i { width: 24px; height: 12px; padding: 1.5px; border: 1.5px solid var(--ink); border-radius: 4px; }
.pin i i { display: block; height: 100%; border-radius: 1.5px; background: var(--brand); }
p { padding-block: 2px; font-size: 14px; color: var(--muted); }
.info :deep(.price) { margin-top: auto; } .info :deep(.price > span:first-child) { font-size: 18px; color: var(--brand); }
@media (max-width: 620px) { .card-link { padding: 8px; } h3 { font-size: 14px; } .off { padding: 3px 9px; font-size: 13px; } .state, p { font-size: 13px; } .state { gap: 6px; } .info :deep(.price > span:first-child) { font-size: 17px; } }
</style>
