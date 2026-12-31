const MAX_BYTES = 4_300_000 // Vercel nhận tối đa 4,5 MB mỗi lần gửi

export default defineEventHandler(async (event) => {
  limit(event, 'buyback', 6, 10)
  if (!(Number(getHeader(event, 'content-length')) <= MAX_BYTES)) throw fail(413, 'Ảnh quá nặng, hãy bớt ảnh rồi gửi lại')
  const parts = await readMultipartFormData(event).catch(() => null)
  let b: Record<string, any> | null = null
  try { b = JSON.parse(parts?.find(p => p.name === 'data')?.data.toString('utf8') ?? '') } catch { /* báo lỗi ở dưới */ }
  if (!b || typeof b !== 'object') throw fail(400, 'Dữ liệu gửi lên không hợp lệ')
  // trình duyệt đã đổi ảnh sang JPG; kiểm tra lại bằng nội dung file, không tin tên hay loại khai báo
  const photos = parts!.filter(p => p.name === 'photo').slice(0, 6).map(p => p.data)
  if (photos.some(d => !(d.length > 3 && d[0] === 0xff && d[1] === 0xd8 && d[2] === 0xff))) throw fail(400, 'Có ảnh không đọc được')

  const variant = uuid(b.variant_id), description = text(b.device_description, 120)
  if (!variant && !description) throw fail(400, 'Nhập tên máy của bạn')
  const r = await callRpc<{ id: string, code: string }>('submit_buyback', { p: {
    customer_name: text(b.customer_name, 80), customer_phone: text(b.customer_phone, 20), variant_id: variant, device_description: description,
    declared_grade: oneOf(b.declared_grade, ['99', 'A', 'B', 'C']), declared_battery: whole(b.declared_battery, 1, 100), wanted_variant_id: uuid(b.wanted_variant_id), note: text(b.note, 500)
  } })

  const db = serviceDb()
  const saved = await Promise.all(photos.map(async (data) => {
    const path = `${r.id}/${crypto.randomUUID()}.jpg`
    const up = await db.storage.from('buyback').upload(path, data, { contentType: 'image/jpeg' })
    const row = up.error ? up : await db.from('buyback_images').insert({ request_id: r.id, storage_path: path })
    if (row.error) console.error(`Ảnh thu mua ${r.code}: ${row.error.message}`)
    return !row.error
  }))
  notifyShop(event, async () => {
    const { data: x, error } = await serviceDb().from('buyback_requests').select('customer_name,customer_phone,device_description,declared_grade,declared_battery,note,variant:product_variants!variant_id(color,ram_gb,storage_gb,product:products(name))').eq('id', r.id).single<any>()
    if (error) throw error
    const v = x.variant, name = v ? [v.product.name, v.storage_gb && `${v.storage_gb}GB`, v.color].filter(Boolean).join(' ') : x.device_description
    return [`📱 Khách muốn bán máy ${r.code}`, `Máy: ${name}`, [x.declared_grade && (x.declared_grade === '99' ? '99%' : `Loại ${x.declared_grade}`), x.declared_battery && `pin ${x.declared_battery}%`, `${saved.filter(Boolean).length} ảnh`].filter(Boolean).join(', '),
      `Khách: ${x.customer_name}, ${x.customer_phone}`, x.note && `Ghi chú: ${x.note}`, adminLink(`buyback/${r.id}`)]
  })
  return { code: r.code, missing_photos: saved.filter(x => !x).length }
})
