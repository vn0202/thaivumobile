export default defineNuxtConfig({
  compatibilityDate: '2026-12-01',
  css: [
    '@fontsource/be-vietnam-pro/400.css', '@fontsource/be-vietnam-pro/500.css',
    '@fontsource/be-vietnam-pro/600.css', '@fontsource/be-vietnam-pro/700.css',
    '@fontsource/be-vietnam-pro/800.css',
    '~/assets/brand.css'  // giao diện riêng của từng khu nằm trong layout: shop.css, admin.css
  ],
  app: { head: { htmlAttrs: { lang: 'vi' }, title: 'Thái Vũ Mobile', meta: [{ name: 'viewport', content: 'width=device-width, initial-scale=1' }] } },
  components: [{ path: '~/components', pathPrefix: false }],
  runtimeConfig: {
    // NUXT_SUPABASE_SERVICE_KEY: khóa bí mật, chỉ server đọc được, không bao giờ xuống trình duyệt
    supabaseServiceKey: '',
    // NUXT_TELEGRAM_BOT_TOKEN: khóa bot báo đơn, để trống thì không báo
    telegramBotToken: '',
    // NUXT_PUBLIC_SUPABASE_URL, NUXT_PUBLIC_SUPABASE_KEY (khóa publishable, công khai được)
    public: { supabaseUrl: '', supabaseKey: '' }
  },
  routeRules: {
    // Trang quản trị chạy hoàn toàn trên trình duyệt, bằng phiên của nhân viên
    '/admin/**': { ssr: false, headers: { 'X-Robots-Tag': 'noindex' } },
    '/login': { ssr: false, headers: { 'X-Robots-Tag': 'noindex' } }
  }
})
