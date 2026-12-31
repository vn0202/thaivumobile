<script setup lang="ts">
import '~/assets/shop.css'
</script>
<template>
  <div class="shell">
    <a class="skip" href="#noi-dung">Đến nội dung chính</a>
    <SiteHeader />
    <main id="noi-dung"><slot /></main>
    <SiteFooter />
    <ContactButtons />
    <MobileNav />
  </div>
</template>
<style scoped>
.shell { display: flex; flex-direction: column; min-height: 100dvh; }
main { flex: 1 0 auto; } main:has(.sheet) { background: var(--panel); }
.skip { position: absolute; left: 12px; top: -80px; z-index: 50; padding: 12px 18px; border-radius: 12px; background: #fff; }
.skip:focus { top: 12px; }
@media (max-width: 760px) { main + footer { padding-bottom: 64px; } }
</style>
