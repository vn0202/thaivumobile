<script setup lang="ts">
defineOptions({ inheritAttrs: false })
defineProps<{ label: string, error?: string, hint?: string }>()
const model = defineModel<string | number | null>()
const id = useId()
</script>
<template>
  <div class="text-field">
    <label :for="id">{{ label }}</label>
    <input :id="id" v-bind="$attrs" v-model="model" :aria-invalid="!!error || undefined" :aria-describedby="error || hint ? id + '-note' : undefined">
    <p v-if="error || hint" :id="id + '-note'" :class="{ bad: error }">{{ error || hint }}</p>
  </div>
</template>
<style scoped>
.text-field { flex: 1 1 220px; min-width: 0; }
label { display: block; margin-bottom: 6px; font-size: 15px; font-weight: 600; }
input { width: 100%; height: 50px; padding: 0 14px; border: 1.5px solid var(--field); border-radius: 12px; background: #fff; }
input::placeholder { color: #6b6e7c; opacity: 1; }
input[aria-invalid] { border-color: var(--red); }
p { margin-top: 6px; font-size: 14px; color: var(--muted); }
.bad { color: var(--red); font-weight: 500; }
</style>
