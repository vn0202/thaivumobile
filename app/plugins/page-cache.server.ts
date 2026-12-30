import { getResponseStatus, setResponseHeader } from 'h3'
// Cho CDN (Vercel) giữ trang bán hàng 1 phút, thêm 4 phút vừa trả bản cũ vừa lấy bản mới ở phía sau.
// Đặt hàng, tra cứu, quản trị không nằm trong danh sách. Trang bị lỗi cũng không giữ, để khách không thấy lỗi cũ.
const CACHED = /^\/($|may-cu$|may-moi$|phu-kien$|ban-may$|may\/|san-pham\/)/
export default defineNuxtPlugin((nuxt) => {
  const event = useRequestEvent()
  if (!event) return
  const path = useRoute().path.replace(/(.)\/$/, '$1')
  nuxt.hook('app:rendered', () => {
    const failed = nuxt.payload.error || Object.values(nuxt.payload._errors).some(Boolean) || getResponseStatus(event) !== 200
    setResponseHeader(event, 'Cache-Control', CACHED.test(path) && !failed ? 'public, max-age=0, s-maxage=60, stale-while-revalidate=240' : 'private, no-store')
  })
})
