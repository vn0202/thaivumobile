<script setup lang="ts">
// Thẻ chọn một trong nhiều. Dùng radio thật để bàn phím và trình đọc màn hình hiểu được.
defineProps<{ value: string, title: string, text?: string, name: string }>()
const model = defineModel<string>()
</script>
<template>
  <label class="option">
    <input v-model="model" type="radio" :name="name" :value="value">
    <strong>{{ title }}</strong><span v-if="text">{{ text }}</span>
  </label>
</template>
<style scoped>
.option { position: relative; display: flex; flex-direction: column; justify-content: center; gap: 2px; min-height: 60px; padding: 12px 18px; border: 2px solid #c9ccd6; border-radius: 16px; background: #fff; cursor: pointer; }
.option:hover { border-color: var(--field); }
.option:has(:checked) { border-color: var(--brand); background: var(--brand-soft); }
.option:has(:focus-visible) { outline: 3px solid var(--ink); outline-offset: 2px; }
input { position: absolute; opacity: 0; width: 1px; height: 1px; }
strong { font-weight: 600; }
span { font-size: 15px; line-height: 1.4; }
</style>
