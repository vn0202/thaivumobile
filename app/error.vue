<script setup lang="ts">
import type { NuxtError } from '#app'
const props = defineProps<{ error: NuxtError }>()
const missing = computed(() => props.error.statusCode === 404)
useHead({ title: 'Thái Vũ Mobile' })
const back = (to: string) => clearError({ redirect: to })
</script>
<template>
  <NuxtLayout name="default">
    <div class="wrap page box">
      <h1>{{ missing ? 'Không tìm thấy trang này' : 'Trang đang gặp lỗi' }}</h1>
      <p>{{ missing ? 'Máy có thể đã bán hoặc đường dẫn bị sai.' : 'Bạn tải lại trang sau ít phút nhé.' }}</p>
      <BaseButton @click="back(missing ? '/may-cu' : $route.fullPath)">{{ missing ? 'Xem máy đang bán' : 'Tải lại' }}</BaseButton>
    </div>
  </NuxtLayout>
</template>
<style scoped>.box { display: flex; flex-direction: column; align-items: flex-start; gap: 20px; }</style>
