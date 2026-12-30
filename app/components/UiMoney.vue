<script setup lang="ts">
// Ô nhập tiền: hiện dấu chấm hàng nghìn, trả về số hoặc null
const model = defineModel<number | null>()
const text = computed(() => model.value == null ? '' : new Intl.NumberFormat('vi-VN').format(model.value))
function input(e: Event) {
  const el = e.target as HTMLInputElement
  const digits = el.value.replace(/\D/g, '').slice(0, 12)
  model.value = digits ? Number(digits) : null
  el.value = text.value
}
</script>
<template><input type="text" inputmode="numeric" autocomplete="off" :value="text" @input="input"></template>
