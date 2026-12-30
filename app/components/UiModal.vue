<script setup lang="ts">
import { X } from 'lucide-vue-next'
defineProps<{ title: string, wide?: boolean }>()
const emit = defineEmits<{ close: [] }>()
const el = ref<HTMLDialogElement>()
onMounted(() => el.value!.showModal())
</script>
<template>
  <dialog ref="el" :class="{ wide }" @cancel.prevent="emit('close')">
    <header class="row between"><h2>{{ title }}</h2>
      <button type="button" class="btn icon" aria-label="Đóng" @click="emit('close')"><X /></button></header>
    <div class="stack"><slot /></div>
    <ToastList />
  </dialog>
</template>
<style scoped>
dialog { width: min(520px, calc(100vw - 24px)); max-height: calc(100dvh - 24px); overflow-y: auto; padding: 16px; border: 0; border-radius: 12px; color: inherit; }
dialog.wide { width: min(860px, calc(100vw - 24px)); }
dialog::backdrop { background: #14202e80; }
header { margin-bottom: 12px; }
</style>
