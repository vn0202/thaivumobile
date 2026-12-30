export type DeviceKind = 'phone' | 'pro' | 'galaxy' | 'tablet' | 'laptop' | 'buds' | 'box'
export type Category = { id: string, name: string, slug: string, parent_id: string | null }
export type CardItem = {
  key: string, href: string, name: string, image: string | null, kind: DeviceKind, tone: string, bg: string
  used: boolean, grade?: string, battery?: number | null, note?: string, price: number, listPrice: number
}

export const USED_COLS = 'device_id,code,variant_id,product_name,slug,category_id,thumbnail_url,color,storage_gb,ram_gb,grade,battery_percent,list_price,sale_price,status'
export const NEW_COLS = 'variant_id,product_id,product_name,slug,category_id,thumbnail_url,color,storage_gb,ram_gb,tracking,sku,list_price,sale_price,in_stock,available_qty'

// Màu nền và màu máy khi vẽ hình thay ảnh, chọn theo tên màu của máy
const TONES: [RegExp, string, string][] = [
  [/tím|purple/i, '#c9b8f0', '#efeafb'], [/hồng|pink|rose/i, '#f7b7c5', '#fdecef'], [/đỏ|red/i, '#ff9e9e', '#fdeaea'], [/cam|orange/i, '#f2a07b', '#fdeee6'],
  [/vàng|gold|yellow/i, '#ffcf7d', '#fff4df'], [/xanh lá|green|rêu|bạc hà|mint/i, '#b9d3b4', '#eaf3e8'], [/xanh|blue/i, '#a9c4e8', '#e8f0fa'],
  [/trắng|white|kem|starlight|be|natural|tự nhiên/i, '#e8e1d3', '#f6f3ec'], [/đen|black|xám|gray|grey|graphite|midnight/i, '#8a90a3', '#eceef3'], [/bạc|silver/i, '#cfd5e2', '#f1f3f8']
]
export function tint(color?: string | null, seed = '') {
  const hit = color && TONES.find(([re]) => re.test(color))
  const t = hit || TONES[[...seed].reduce((n, c) => n + c.charCodeAt(0), 0) % 8]!
  return { tone: t[1], bg: t[2] }
}
export function deviceKind(name: string, category = ''): DeviceKind {
  const s = `${category} ${name}`
  if (/ipad|tablet|máy tính bảng|galaxy tab/i.test(s)) return 'tablet'
  if (/laptop|macbook/i.test(s)) return 'laptop'
  if (/tai nghe|airpods|buds/i.test(s)) return 'buds'
  if (/phụ kiện|sạc|cáp|ốp|cường lực/i.test(s)) return 'box'
  if (/iphone.*pro/i.test(s)) return 'pro'
  return /iphone/i.test(s) ? 'phone' : 'galaxy'
}

const gb = (n?: number | null) => !n ? '' : n >= 1024 && n % 1024 === 0 ? n / 1024 + 'TB' : n + 'GB'
/** Tên đủ của một chiếc máy: iPhone 14 Pro 128GB Tím */
export const fullName = (v: any) => [v.product_name, gb(v.storage_gb), v.color].filter(Boolean).join(' ')
export const storageText = (v: any) => [gb(v.ram_gb), gb(v.storage_gb)].filter(Boolean).join('/')

/** Số tiền giảm viết gọn trên nhãn: 500K, 1,2 triệu */
export const shortMoney = (n: number) => n >= 1e6 ? (Math.round(n / 1e5) / 10).toLocaleString('vi-VN') + ' triệu' : Math.round(n / 1e3) + 'K'

export const usedCard = (d: any, category = ''): CardItem => ({
  key: d.device_id, href: `/may/${d.code}`, name: fullName(d), image: d.image ?? d.thumbnail_url, kind: deviceKind(d.product_name, category), ...tint(d.color, d.slug),
  used: true, grade: gradeText(d.grade), battery: d.battery_percent, price: d.sale_price, listPrice: d.list_price
})

/** Gộp các phiên bản của cùng một sản phẩm thành một thẻ, giá lấy phiên bản rẻ nhất */
export function newCards(rows: any[], category: (id: string) => string = () => ''): CardItem[] {
  const by = new Map<string, any[]>()
  for (const r of rows) by.set(r.product_id, [...by.get(r.product_id) ?? [], r])
  return [...by.values()].map((vs) => {
    const v = vs.reduce((a, b) => b.sale_price < a.sale_price ? b : a)
    const colors = new Set(vs.map(x => x.color).filter(Boolean)).size, sizes = new Set(vs.map(x => x.storage_gb).filter(Boolean)).size
    return {
      key: v.product_id, href: `/san-pham/${v.slug}`, name: sizes === 1 ? `${v.product_name} ${gb(v.storage_gb)}` : v.product_name, image: v.thumbnail_url,
      kind: deviceKind(v.product_name, category(v.category_id)), ...tint(v.color, v.slug), used: false,
      note: [sizes > 1 && `${sizes} dung lượng`, colors > 1 && `${colors} màu`, v.tracking === 'quantity' ? 'phụ kiện mới' : 'máy mới'].filter(Boolean).join(', ').replace(/^./, c => c.toUpperCase()),
      price: v.sale_price, listPrice: v.list_price
    }
  })
}

/** Danh mục và mọi danh mục con */
export function categoryIds(all: Category[], slug: string): string[] {
  const root = all.find(c => c.slug === slug)
  if (!root) return []
  const ids = [root.id]
  for (let i = 0; i < ids.length; i++) ids.push(...all.filter(c => c.parent_id === ids[i]).map(c => c.id))
  return ids
}
export const ACCESSORY_SLUG = 'phu-kien'

/** Gắn ảnh thật đầu tiên của từng máy cũ */
export async function withPhotos(db: any, rows: any[]): Promise<any[]> {
  if (!rows.length) return rows
  const photos = await q<any[]>(db.from('device_images').select('device_id,image_url').in('device_id', rows.map(r => r.device_id)).order('sort_order', { ascending: false }))
  const first = new Map(photos.map(p => [p.device_id, p.image_url]))
  return rows.map(r => ({ ...r, image: first.get(r.device_id) }))
}
