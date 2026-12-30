<script setup lang="ts">
import { Phone } from 'lucide-vue-next'
// Nút liên hệ nổi ở góc phải dưới. Ô nào chưa điền trong Cài đặt thì nút đó không hiện.
const { hotline, tel, zalo, facebook } = useSite()
</script>
<template>
  <div v-if="hotline || zalo || facebook" class="contact-buttons" role="group" aria-label="Liên hệ shop">
    <a v-if="facebook" :href="facebook" target="_blank" rel="noopener" class="fb" aria-label="Facebook của shop"><span>Facebook</span><svg viewBox="0 0 24 24" width="26" height="26" fill="currentColor" aria-hidden="true"><path d="M13.6 22v-8.2h2.8l.5-3.4h-3.3V8.3c0-1 .4-1.8 1.9-1.8h1.6V3.6c-.6-.1-1.6-.2-2.5-.2-2.8 0-4.5 1.7-4.5 4.6v2.4H7.2v3.4h2.9V22z" /></svg></a>
    <a v-if="zalo" :href="zalo" target="_blank" rel="noopener" class="zalo" aria-label="Nhắn Zalo cho shop"><span>Nhắn Zalo</span><b aria-hidden="true">Zalo</b></a>
    <a v-if="hotline" :href="tel" class="call" :aria-label="`Gọi ${hotline}`"><span>{{ hotline }}</span><Phone :size="22" aria-hidden="true" /></a>
  </div>
</template>
<style scoped>
.contact-buttons { position: fixed; z-index: 25; right: 20px; bottom: 24px; display: flex; flex-direction: column; gap: 10px; }
a { position: relative; display: grid; place-items: center; width: 50px; height: 50px; border-radius: 50%; color: #fff; text-decoration: none; box-shadow: 0 0 0 2px #fff, 0 6px 16px rgb(18 19 26 / .28); transition: scale .15s; }
a:hover { scale: 1.07; }
.fb { background: #0866ff; } .zalo { background: #0068ff; } .zalo b { font-size: 15px; font-weight: 800; letter-spacing: -.03em; } .call { background: var(--accent); color: var(--on-accent); }
/* lắc nhẹ lần lượt từng nút, mỗi 5 giây một lần; dừng khi khách rê chuột hoặc máy đặt giảm chuyển động */
@keyframes shake { 0%, 14%, 100% { rotate: 0deg; } 2%, 6%, 10% { rotate: -11deg; } 4%, 8%, 12% { rotate: 11deg; } }
@media (prefers-reduced-motion: no-preference) {
  a { animation: shake 5s ease-in-out 2s infinite; }
  .zalo { animation-delay: 2.8s; } .fb { animation-delay: 3.6s; }
  .contact-buttons:is(:hover, :focus-within) a { animation: none; }
}
/* nhãn hiện khi rê chuột hoặc bấm Tab tới */
span { position: absolute; right: 60px; padding: 7px 12px; border-radius: 9px; background: var(--ink); color: #fff; font-size: 14px; font-weight: 600; white-space: nowrap; opacity: 0; visibility: hidden; transition: opacity .15s; }
a:is(:hover, :focus-visible) span { opacity: 1; visibility: visible; }
@media (max-width: 760px) { .contact-buttons { right: 12px; bottom: calc(74px + env(safe-area-inset-bottom, 0px)); gap: 8px; } a { width: 46px; height: 46px; } }
</style>
