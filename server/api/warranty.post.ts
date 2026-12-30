export default defineEventHandler(async (event) => {
  limit(event, 'track', 15, 10)
  const b = await jsonBody(event), imei = text(b.imei, 40)
  if (!imei) throw fail(400, 'Nhập IMEI hoặc serial của máy')
  const rows = await callRpc<Record<string, any>[]>('lookup_warranty', { p_imei: imei, p_phone: text(b.phone, 20) ?? '' })
  if (!rows?.length) throw fail(404, 'Không tìm thấy máy khớp IMEI và số điện thoại này')
  return rows
})
