type CartLine = { type: 'device' | 'variant', id: string, qty: number }
const KEY = 'thaivu-cart'

/** Giỏ hàng lưu trên máy khách. Chỉ giữ mã hàng; tên, giá và tồn kho luôn lấy mới từ database. */
export function useCart() {
  const lines = useState<CartLine[]>('cart', () => [])
  const count = computed(() => lines.value.reduce((n, l) => n + l.qty, 0))
  const save = (next: CartLine[]) => {
    lines.value = next
    try { localStorage.setItem(KEY, JSON.stringify(next)) } catch { /* trình duyệt chặn lưu thì giỏ chỉ sống trong tab này */ }
  }
  function load() {
    try {
      const x = JSON.parse(localStorage.getItem(KEY) ?? '[]')
      lines.value = Array.isArray(x) ? x.filter(l => ['device', 'variant'].includes(l?.type) && typeof l.id === 'string' && l.qty >= 1 && l.qty <= 10) : []
    } catch { lines.value = [] }
  }
  function add(type: CartLine['type'], id: string, qty = 1) {
    const old = lines.value.find(l => l.id === id)
    if (!old && lines.value.length >= 20) { toast('Giỏ hàng tối đa 20 món', false); return false }
    const n = type === 'device' ? 1 : Math.min(10, (old?.qty ?? 0) + qty)
    save(old ? lines.value.map(l => l.id === id ? { ...l, qty: n } : l) : [...lines.value, { type, id, qty: n }])
    return true
  }
  const setQty = (id: string, qty: number) => save(lines.value.map(l => l.id === id ? { ...l, qty: Math.max(1, Math.min(10, qty)) } : l))
  const remove = (id: string) => save(lines.value.filter(l => l.id !== id))
  return { lines, count, load, add, setQty, remove, clear: () => save([]) }
}
