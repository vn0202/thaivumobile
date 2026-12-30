<script setup lang="ts">
defineProps<{ label: string, items: { value: string, text: string }[] }>()
const model = defineModel<string>({ required: true })
</script>
<template>
  <div role="group" :aria-label="label" class="chips">
    <button v-for="i in items" :key="i.value" type="button" :aria-pressed="model === i.value" @click="model = i.value">{{ i.text }}</button>
  </div>
</template>
<style scoped>
.chips { display: flex; gap: 8px; margin: -4px; padding: 4px; overflow-x: auto; scrollbar-width: none; }
button { flex: none; min-height: 44px; padding: 0 18px; border: 0; border-radius: 999px; background: var(--gray); font-size: 15px; font-weight: 600; }
button:hover { background: #dfe2ea; }
button[aria-pressed=true] { background: var(--ink); color: #fff; }
</style>
