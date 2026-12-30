export default defineNuxtConfig({
  compatibilityDate: '2026-12-01',
  css: [
    '@fontsource/be-vietnam-pro/400.css', '@fontsource/be-vietnam-pro/500.css',
    '@fontsource/be-vietnam-pro/600.css', '@fontsource/be-vietnam-pro/700.css',
    '~/assets/main.css'
  ],
  app: { head: { htmlAttrs: { lang: 'vi' }, title: 'Thái Vũ Mobile', meta: [{ name: 'viewport', content: 'width=device-width, initial-scale=1' }] } },
  runtimeConfig: {
    // NUXT_PUBLIC_SUPABASE_URL, NUXT_PUBLIC_SUPABASE_KEY (khóa publishable, công khai được)
    public: { supabaseUrl: '', supabaseKey: '' }
  },
  routeRules: {
    // Trang quản trị chạy hoàn toàn trên trình duyệt, bằng phiên của nhân viên
    '/admin/**': { ssr: false, headers: { 'X-Robots-Tag': 'noindex' } },
    '/login': { ssr: false, headers: { 'X-Robots-Tag': 'noindex' } }
  }
})
