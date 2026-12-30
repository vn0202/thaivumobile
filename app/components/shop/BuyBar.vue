<script setup lang="ts">
// Thanh mua hàng luôn ở đáy màn hình điện thoại, thay chỗ thanh điều hướng
defineProps<{ price: number, listPrice?: number }>()
</script>
<template><div class="buy-bar"><PriceTag :price="price" :list-price="listPrice" /><slot /></div></template>
<style scoped>
.buy-bar { position: fixed; inset: auto 0 0; z-index: 30; display: none; align-items: center; gap: 10px; padding: 8px 12px calc(8px + env(safe-area-inset-bottom, 0px)); border-top: 1px solid var(--line); background: #fff; }
.price { flex: 1; gap: 0; } .price :deep(> span:first-child) { flex-basis: 100%; color: var(--brand); } .price :deep(s) { font-size: 13px; line-height: 1.2; }
@media (max-width: 760px) { .buy-bar { display: flex; } }
</style>
