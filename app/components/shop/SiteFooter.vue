<script setup lang="ts">
const { site, hotline } = useSite()
const cols = [
  { title: 'Mua máy', links: [['Máy cũ', '/may-cu'], ['Máy mới', '/may-moi'], ['Phụ kiện', '/phu-kien'], ['Đang sale', '/may-cu?sale=1']] },
  { title: 'Dịch vụ', links: [['Bán máy cho shop', '/ban-may'], ['Đổi máy cũ lấy máy mới', '/ban-may?doi=1']] },
  { title: 'Hỗ trợ', links: [['Tra cứu đơn hàng', '/tra-cuu'], ['Tra cứu bảo hành', '/tra-cuu?muc=bao-hanh']] }
]
const zalo = computed(() => { const z = String(site.value.contact.zalo ?? ''); return /^https:\/\//.test(z) ? z : z.replace(/\D/g, '') && `https://zalo.me/${z.replace(/\D/g, '')}` })
const facebook = computed(() => /^https:\/\//.test(site.value.contact.facebook ?? '') ? site.value.contact.facebook : '')
const year = new Date().getFullYear()
</script>
<template>
  <footer>
    <div class="wrap">
      <div class="cols">
        <div class="about">
          <div class="name">thaivu<span>mobile</span></div>
          <p class="soft">Mua bán điện thoại, máy tính, iPad cũ và mới.</p>
          <template v-if="site.stores.length">
            <p v-for="s in site.stores" :key="s.id"><a v-if="/^https?:\/\//.test(s.map_url ?? '')" :href="s.map_url" target="_blank" rel="noopener">{{ s.address }}</a><template v-else>{{ s.address }}</template><template v-if="s.opening_hours"><br>Mở cửa {{ s.opening_hours }}</template></p>
          </template>
          <p v-else-if="site.contact.address">{{ site.contact.address }}</p>
          <a v-if="hotline" class="hotline" :href="`tel:${hotline.replace(/[^\d+]/g, '')}`">{{ hotline }}</a>
          <p v-if="zalo || facebook" class="social"><a v-if="zalo" :href="zalo" target="_blank" rel="noopener">Zalo</a><a v-if="facebook" :href="facebook" target="_blank" rel="noopener">Facebook</a></p>
        </div>
        <nav v-for="c in cols" :key="c.title" :aria-label="c.title"><h2>{{ c.title }}</h2><NuxtLink v-for="[t, to] in c.links" :key="t" :to="to">{{ t }}</NuxtLink></nav>
      </div>
      <p class="end">© {{ year }} Thái Vũ Mobile</p>
    </div>
  </footer>
</template>
<style scoped>
footer { background: #12131a; color: #fff; font-size: 15px; }
.wrap { padding-block: 48px 28px; }
.cols { display: flex; flex-wrap: wrap; gap: 32px; }
.about { flex: 2 1 280px; }
nav { flex: 1 1 170px; }
a { color: inherit; }
.name { font: 800 26px/1 var(--display); letter-spacing: -.03em; }
.name span { color: var(--accent); }
.about p { margin-top: 12px; max-width: 38ch; }
.soft { color: #c9ccd8; }
.hotline { display: inline-block; margin-top: 12px; font: 700 22px/1.4 var(--display); text-decoration: none; }
.social { display: flex; gap: 20px; }
h2 { margin-bottom: 10px; font-size: 16px; font-weight: 600; letter-spacing: 0; }
nav a { display: block; padding: 7px 0; color: #c9ccd8; text-decoration: none; }
nav a:hover { color: #fff; text-decoration: underline; }
.end { margin-top: 36px; padding-top: 18px; border-top: 1px solid #343642; color: #a9acba; font-size: 14px; }
:focus-visible { outline-color: var(--accent); box-shadow: none; }
</style>
