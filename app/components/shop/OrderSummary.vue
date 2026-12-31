<script setup lang="ts">
import { Minus, Plus, X } from 'lucide-vue-next'
export type OrderLine = { type: 'device' | 'variant', id: string, qty: number, name: string, sub: string, href: string, image: string | null, kind: DeviceKind, tone: string, bg: string, price: number, listPrice: number, max: number, problem: string }
const props = defineProps<{ lines: OrderLine[], discount: number, voucher: string, voucherError: string, voucherBusy: boolean }>()
const emit = defineEmits<{ qty: [id: string, n: number], remove: [id: string], apply: [code: string] }>()
const code = ref(props.voucher)
const full = computed(() => props.lines.reduce((n, l) => n + l.listPrice * l.qty, 0)), sub = computed(() => props.lines.reduce((n, l) => n + l.price * l.qty, 0))
</script>
<template>
  <aside>
    <h2>Đơn của bạn</h2>
    <ul>
      <li v-for="l in lines" :key="l.id">
        <span class="pic" :style="{ background: l.image ? 'var(--panel)' : l.bg }"><img v-if="l.image" :src="l.image" alt=""><DeviceArt v-else :kind="l.kind" :tone="l.tone" /></span>
        <div class="what">
          <NuxtLink :to="l.href">{{ l.name }}</NuxtLink><small>{{ l.sub }}</small>
          <p v-if="l.problem" class="bad">{{ l.problem }}</p>
          <div v-if="l.type === 'variant' && l.max > 0" class="qty">
            <button type="button" :disabled="l.qty <= 1" :aria-label="`Bớt ${l.name}`" @click="emit('qty', l.id, l.qty - 1)"><Minus :size="16" /></button><span>{{ l.qty }}</span>
            <button type="button" :disabled="l.qty >= l.max" :aria-label="`Thêm ${l.name}`" @click="emit('qty', l.id, l.qty + 1)"><Plus :size="16" /></button>
          </div>
          <b v-if="lines.length > 1 && !l.problem">{{ money(l.price * l.qty) }}</b>
        </div>
        <button type="button" class="x" :aria-label="`Bỏ ${l.name} khỏi đơn`" @click="emit('remove', l.id)"><X :size="20" /></button>
      </li>
    </ul>
    <form class="code" @submit.prevent="emit('apply', code)">
      <TextField v-model.trim="code" label="Mã giảm giá" :error="voucherError" autocapitalize="characters" autocomplete="off" maxlength="30" />
      <BaseButton kind="outline" type="submit" :disabled="voucherBusy">{{ voucherBusy ? 'Đang xem' : 'Áp dụng' }}</BaseButton>
    </form>
    <dl>
      <dt>Tiền hàng</dt><dd>{{ money(full) }}</dd>
      <template v-if="full > sub"><dt>Sale</dt><dd>-{{ money(full - sub) }}</dd></template>
      <template v-if="discount"><dt>Mã {{ voucher }}</dt><dd>-{{ money(discount) }}</dd></template>
      <dt class="total">Tổng</dt><dd class="total">{{ money(sub - discount) }}</dd>
    </dl>
    <slot />
  </aside>
</template>
<style scoped>
li { display: flex; align-items: flex-start; gap: 12px; padding: 12px 0; border-top: 1px solid var(--line); }
.pic { flex: none; display: grid; place-items: center; width: 76px; height: 82px; border-radius: 12px; overflow: hidden; }
.pic svg { width: 78%; } .pic img { width: 100%; height: 100%; object-fit: cover; }
.what { flex: 1; min-width: 0; display: flex; flex-direction: column; align-items: flex-start; gap: 4px; }
.what a { color: var(--ink); font-weight: 600; text-decoration: none; } .what a:hover { text-decoration: underline; }
small { font-size: 14px; color: var(--muted); }
.bad { color: var(--red); font-size: 14px; font-weight: 600; }
.x { display: grid; place-items: center; width: 44px; height: 44px; margin: -8px -10px 0 0; border: 0; border-radius: 50%; background: none; color: var(--muted); }
.x:hover { background: #e3e5ec; color: var(--ink); }
.qty { display: flex; align-items: center; border-radius: 12px; background: var(--gray); }
.qty button { display: grid; place-items: center; width: 44px; height: 44px; border: 0; background: none; } .qty button:disabled { opacity: .35; }
.qty span { min-width: 24px; text-align: center; font-weight: 600; }
.code { display: flex; align-items: flex-start; gap: 8px; margin-top: 6px; padding-top: 14px; border-top: 1px solid var(--line); }
.code .base-btn { min-height: 50px; margin-top: 29px; padding: 0 16px; border-radius: 12px; }
.code .text-field { flex-basis: 0; }
dl { display: grid; grid-template-columns: 1fr auto; gap: 8px; margin: 20px 0; }
dd { text-align: right; }
.total { padding-top: 10px; font: 700 18px/1.4 var(--display); } dd.total { font-size: 24px; font-weight: 800; line-height: 1.1; color: var(--brand); }
</style>
