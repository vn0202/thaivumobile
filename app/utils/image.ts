/** Thu nhỏ ảnh, đổi sang JPG */
export async function shrinkImage(file: File, max = 1600, quality = 0.85): Promise<Blob> {
  let img: ImageBitmap
  try { img = await createImageBitmap(file) } catch { throw new Error(`Không đọc được ảnh "${file.name}". Hãy dùng ảnh JPG hoặc PNG.`) }
  const scale = Math.min(1, max / Math.max(img.width, img.height))
  const c = document.createElement('canvas')
  c.width = Math.round(img.width * scale); c.height = Math.round(img.height * scale)
  const ctx = c.getContext('2d')!
  ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, c.width, c.height)
  ctx.drawImage(img, 0, 0, c.width, c.height)
  img.close()
  const blob = await new Promise<Blob | null>(r => c.toBlob(r, 'image/jpeg', quality))
  if (!blob) throw new Error('Không xử lý được ảnh')
  return blob
}

/** Thu nhỏ ảnh rồi tải lên kho; trả về đường dẫn trong bucket */
export async function uploadImage(bucket: 'products' | 'posts' | 'buyback', folder: string, file: File): Promise<string> {
  const blob = await shrinkImage(file)
  const path = `${folder}/${crypto.randomUUID()}.jpg`
  await q(useDb().storage.from(bucket).upload(path, blob, { contentType: 'image/jpeg', cacheControl: '31536000' }))
  return path
}
