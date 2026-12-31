export default defineEventHandler(async (event) => {
  limit(event, 'order', 10, 10)
  const b = await jsonBody(event)
  const fulfillment = oneOf(b.fulfillment, ['pickup', 'delivery']), payment = oneOf(b.payment_method, ['cash', 'cod', 'bank_transfer'])
  const address = text(b.shipping_address, 250)
  if (!fulfillment || !payment) throw fail(400, 'Chọn cách nhận hàng và thanh toán')
  if (fulfillment === 'delivery' && !address) throw fail(400, 'Đơn giao hàng cần có địa chỉ')
  const items = (Array.isArray(b.items) ? b.items : []).slice(0, 21).map((i: any) => uuid(i?.device_id) ? { device_id: i.device_id } : { variant_id: uuid(i?.variant_id), quantity: whole(i?.quantity, 1, 10) })
  if (!items.length || items.some(i => !('device_id' in i) && !(i.variant_id && i.quantity))) throw fail(400, 'Giỏ hàng trống hoặc không hợp lệ')
  const token = uuid(b.client_token)
  // khách bấm lại do mạng chậm thì database trả đơn cũ: không báo shop lần nữa
  const again = token && telegramOn() ? !!(await serviceDb().from('orders').select('id').eq('client_token', token).maybeSingle()).data : false
  const o = await callRpc<{ id: string, code: string, total: number, hold_expires_at: string | null }>('place_order', { p: {
    client_token: token, customer_name: text(b.customer_name, 80), customer_phone: text(b.customer_phone, 20), fulfillment, payment_method: payment,
    store_id: fulfillment === 'pickup' ? uuid(b.store_id) : null, shipping_address: fulfillment === 'delivery' ? address : null, note: text(b.note, 500), voucher_code: text(b.voucher_code, 30), items
  } })
  if (!again) notifyShop(event, async () => {
    const { data: x, error } = await serviceDb().from('orders').select('customer_name,customer_phone,note,order_items(product_name,variant_name,quantity)').eq('id', o.id).single()
    if (error) throw error
    return [`🛒 Đơn mới ${o.code}: ${vnd(o.total)}`, ...x.order_items.map((i: any) => `- ${i.product_name} ${i.variant_name ?? ''}${i.quantity > 1 ? ` x${i.quantity}` : ''}`), `Khách: ${x.customer_name}, ${x.customer_phone}`,
      fulfillment === 'pickup' ? 'Đến shop lấy' : 'Giao tận nơi', x.note && `Ghi chú: ${x.note}`,
      o.hold_expires_at && `Giữ hàng đến ${new Date(o.hold_expires_at).toLocaleString('vi-VN', { timeZone: 'Asia/Ho_Chi_Minh', hour: '2-digit', minute: '2-digit', day: '2-digit', month: '2-digit' })}, hãy gọi xác nhận trước giờ này.`, adminLink(`orders/${o.id}`)]
  })
  return { code: o.code, total: o.total, hold_expires_at: o.hold_expires_at }
})
