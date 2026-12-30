export default defineEventHandler(async (event) => {
  limit(event, 'voucher', 20, 10)
  const b = await jsonBody(event)
  const discount = await callRpc<number>('check_voucher', { p_code: text(b.code, 30) ?? '', p_phone: text(b.phone, 20) ?? '', p_subtotal: whole(b.subtotal, 0, 1e12) ?? 0 })
  return { discount }
})
