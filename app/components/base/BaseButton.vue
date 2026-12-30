<script setup lang="ts">
import { NuxtLink } from '#components'
// Nút dùng chung: main = màu thương hiệu, accent = nổi bật, outline = viền. Có `to` thì thành đường link.
const props = withDefaults(defineProps<{ kind?: 'main' | 'accent' | 'outline', to?: string, large?: boolean, block?: boolean, type?: 'button' | 'submit' }>(), { kind: 'main', type: 'button' })
</script>
<template>
  <component :is="props.to ? NuxtLink : 'button'" :to="props.to" :type="props.to ? undefined : type" class="base-btn" :class="[kind, { large, block }]"><slot /></component>
</template>
<style scoped>
.base-btn { display: inline-flex; align-items: center; justify-content: center; gap: 8px; min-height: 48px; padding: 0 22px; border: 0; border-radius: 999px;
  font: 600 16px/1.2 'Be Vietnam Pro', sans-serif; text-align: center; text-decoration: none; cursor: pointer; transition: background-color .15s, box-shadow .15s; }
.main { background: var(--brand); color: var(--on-brand); }
.main:hover { background: var(--brand-dark); }
.accent { background: var(--accent); color: var(--on-accent); }
.accent:hover { background: color-mix(in srgb, var(--accent) 86%, black); }
.outline { background: transparent; color: inherit; box-shadow: inset 0 0 0 1.5px currentColor; }
.outline:hover { box-shadow: inset 0 0 0 2.5px currentColor; }
.outline:focus-visible { box-shadow: inset 0 0 0 1.5px currentColor, 0 0 0 2px #fff; }
.large { min-height: 56px; font-size: 17px; }
.block { width: 100%; }
.base-btn:disabled { opacity: .55; cursor: not-allowed; }
</style>
