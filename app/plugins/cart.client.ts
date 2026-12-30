// Đọc giỏ sau khi trang đã dựng xong, để khớp với bản server gửi xuống. Hai tab cùng mở thì giỏ cũng khớp nhau.
export default defineNuxtPlugin((app) => {
  const cart = useCart()
  app.hook('app:suspense:resolve', cart.load)
  window.addEventListener('storage', e => { if (e.key === 'thaivu-cart') cart.load() })
})
