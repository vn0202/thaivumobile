<script setup lang="ts">
import { CircleAlert } from 'lucide-vue-next'
// Phiếu kiểm tra của một máy cũ
const props = defineProps<{ device: any }>()
const rows = computed(() => Object.entries(INSPECTION).map(([k, t]) => [t, props.device.inspection?.[k]]).filter(([, v]) => v))
const note = computed(() => [props.device.defect_note, props.device.included_accessories && `Kèm theo: ${props.device.included_accessories}`].filter(Boolean))
</script>
<template>
  <section v-if="rows.length || note.length">
    <h3>Phiếu kiểm tra máy</h3>
    <dl v-if="rows.length"><div v-for="[t, v] in rows" :key="t"><dt>{{ t }}</dt><dd>{{ v }}</dd></div></dl>
    <div v-if="note.length" class="note"><CircleAlert :size="22" aria-hidden="true" /><div><p v-for="n in note" :key="n">{{ n }}</p></div></div>
  </section>
</template>
<style scoped>
dl { margin-top: 12px; }
dl div { display: flex; justify-content: space-between; gap: 16px; padding: 11px 0; border-top: 1px solid var(--line); }
dd { font-weight: 600; text-align: right; }
dd::first-letter { text-transform: uppercase; }
.note { display: flex; gap: 12px; margin-top: 12px; padding: 14px 16px; border-radius: 16px; background: var(--warn); overflow-wrap: anywhere; }
.note svg { flex: none; margin-top: 1px; }
</style>
