<script setup lang="ts">const list = useToasts()</script>
<template>
  <div class="toasts" role="status" aria-live="polite">
    <div v-for="t in list" :key="t.id" :class="{ bad: !t.ok }">{{ t.text }}</div>
  </div>
</template>
<style scoped>
.toasts { position: fixed; z-index: 100; right: 16px; bottom: 16px; display: flex; flex-direction: column; gap: 8px; max-width: min(400px, calc(100vw - 32px)); pointer-events: none; }
.toasts div { padding: 12px 16px; border-radius: 8px; background: var(--ink); color: #fff; box-shadow: 0 6px 20px #0003; }
.toasts .bad { background: var(--red); }
</style>
