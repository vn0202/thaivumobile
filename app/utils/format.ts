export const money = (n?: number | null) => n == null ? '–' : new Intl.NumberFormat('vi-VN').format(n) + 'đ'

// Luôn theo giờ Việt Nam, để server và trình duyệt ra cùng kết quả
const timeZone = 'Asia/Ho_Chi_Minh'
const dt = new Intl.DateTimeFormat('vi-VN', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit', timeZone })
const d = new Intl.DateTimeFormat('vi-VN', { day: '2-digit', month: '2-digit', year: 'numeric', timeZone })
export const dateTime = (s?: string | null) => s ? dt.format(new Date(s)) : '–'
export const dateOnly = (s?: string | null) => s ? d.format(new Date(s.length === 10 ? s + 'T00:00:00+07:00' : s)) : '–'
export const daysSince = (s: string) => Math.floor((Date.now() - +new Date(s)) / 864e5)

// <input type="datetime-local"> dùng giờ máy, database lưu giờ UTC
export const toLocalInput = (s?: string | null) => {
  if (!s) return ''
  const x = new Date(s)
  return new Date(+x - x.getTimezoneOffset() * 6e4).toISOString().slice(0, 16)
}
export const fromLocalInput = (s?: string) => s ? new Date(s).toISOString() : null

export const slugify = (s: string) => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/gi, 'd')
  .toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '')

const gb = (n: number) => n >= 1024 && n % 1024 === 0 ? n / 1024 + 'TB' : n + 'GB'
export const variantLabel = (v?: any) => !v ? '' :
  [[v.ram_gb && v.ram_gb + 'GB', v.storage_gb && gb(v.storage_gb)].filter(Boolean).join('/'), v.color].filter(Boolean).join(' - ')

// Bỏ ký tự có nghĩa đặc biệt trong bộ lọc tìm kiếm
export const cleanTerm = (s: string) => s.replace(/[,()"\\%*:]/g, ' ').trim()
