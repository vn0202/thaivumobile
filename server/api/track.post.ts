export default defineEventHandler(async (event) => {
  limit(event, 'track', 15, 10)
  const b = await jsonBody(event)
  const order = await callRpc<Record<string, any> | null>('track_order', { p_code: text(b.code, 30) ?? '', p_phone: text(b.phone, 20) ?? '' })
  if (!order) throw fail(404, 'Không tìm thấy đơn khớp mã và số điện thoại này')
  return order
})
