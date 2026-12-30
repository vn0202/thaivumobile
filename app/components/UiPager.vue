<script setup lang="ts">const p = defineProps<{ list: { page: number, total: number, size: number } }>()
const pages = computed(() => Math.max(1, Math.ceil(p.list.total / p.list.size)))</script>
<template>
  <div v-if="list.total" class="row between small muted">
    <span>{{ list.total }} mục</span>
    <div v-if="pages > 1" class="row">
      <button class="btn sm" :disabled="list.page <= 1" @click="list.page--">Trước</button>
      <span>Trang {{ list.page }}/{{ pages }}</span>
      <button class="btn sm" :disabled="list.page >= pages" @click="list.page++">Sau</button>
    </div>
  </div>
</template>
