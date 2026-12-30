export default defineEventHandler(async (event) => {
  limit(event, 'order', 10, 10)
  const b = await jsonBody(event)
  const fulfillment = oneOf(b.fulfillment, ['pickup', 'delivery']), payment = oneOf(b.payment_method, ['cash', 'cod', 'bank_transfer'])
  const address = text(b.shipping_address, 250)
  if (!fulfillment || !payment) throw fail(400, 'Chọn cách nhận hàng và thanh toán')
  if (fulfillment === 'delivery' && !address) throw fail(400, 'Đơn giao hàng cần có địa chỉ')
  const items = (Array.isArray(b.items) ? b.items : []).slice(0, 21).map((i: any) => uuid(i?.device_id) ? { device_id: i.device_id } : { variant_id: uuid(i?.variant_id), quantity: whole(i?.quantity, 1, 10) })
  if (!items.length || items.some(i => !('device_id' in i) && !(i.variant_id && i.quantity))) throw fail(400, 'Giỏ hàng trống hoặc không hợp lệ')
  const o = await callRpc<{ code: string, total: number, hold_expires_at: string | null }>('place_order', { p: {
    client_token: uuid(b.client_token), customer_name: text(b.customer_name, 80), customer_phone: text(b.customer_phone, 20), fulfillment, payment_method: payment,
    store_id: fulfillment === 'pickup' ? uuid(b.store_id) : null, shipping_address: fulfillment === 'delivery' ? address : null, note: text(b.note, 500), voucher_code: text(b.voucher_code, 30), items
  } })
  return { code: o.code, total: o.total, hold_expires_at: o.hold_expires_at }
})
