type Toast = { id: number, text: string, ok: boolean }
export const useToasts = () => useState<Toast[]>('toasts', () => [])
export function toast(text: string, ok = true) {
  const list = useNuxtApp().$toasts as any
  const id = Date.now() + Math.random()
  list.value = [...list.value, { id, text, ok }]
  setTimeout(() => { list.value = list.value.filter((t: Toast) => t.id !== id) }, ok ? 3000 : 7000)
}

export const useDb = () => useNuxtApp().$db as import('@supabase/supabase-js').SupabaseClient<any>

// Hàm trong database đã trả lỗi tiếng Việt (P0001, 42501); ở đây dịch các lỗi có sẵn của Postgres
function translate(e: any): string {
  const m: string = e.message ?? String(e)
  if (e.code === '23505') return /slug/.test(m) ? 'Đường dẫn (slug) này đã được dùng' : /sku/.test(m) ? 'Mã SKU này đã được dùng' : 'Dữ liệu bị trùng với mục đã có'
  if (e.code === '23503') return 'Mục này đang được dùng ở nơi khác nên không xóa được. Bạn có thể tắt hiển thị thay vì xóa.'
  if (e.code === '23502') return 'Còn thiếu thông tin bắt buộc'
  if (e.code === '23514') {
    if (/device_private/.test(m)) return 'Cần nhập IMEI đúng 15 số, hoặc serial'
    if (/devices/.test(m)) return 'Máy cũ cần có loại, giá bán và đã thoát iCloud/Google trước khi bán'
    if (/orders/.test(m)) return 'Đơn giao hàng cần có địa chỉ'
    return 'Dữ liệu nhập chưa hợp lệ'
  }
  if (e.code === '22P02') return 'Đường dẫn hoặc dữ liệu nhập không đúng'
  if (e.code === '42501' && !/quyền|admin/.test(m)) return 'Bạn không có quyền thực hiện'
  if (/Failed to fetch|NetworkError/.test(m)) return 'Mất kết nối mạng, vui lòng thử lại'
  if (/JWT expired/.test(m)) return 'Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại'
  return m
}

/** Chờ một truy vấn, trả về data; có lỗi thì ném lỗi tiếng Việt */
export async function q<T = any>(query: PromiseLike<{ data: any, error: any }>): Promise<T> {
  const { data, error } = await query
  if (error) throw new Error(translate(error))
  return data as T
}

/** Như q nhưng kèm tổng số dòng, dùng cho danh sách có phân trang */
export async function qPage(query: PromiseLike<{ data: any, error: any, count: number | null }>) {
  const { data, error, count } = await query
  if (error) throw new Error(translate(error))
  return { rows: data as any[], total: count ?? 0 }
}

/** Lấy hết dữ liệu (API trả tối đa 1000 dòng mỗi lần) */
export async function qAll(build: () => any): Promise<any[]> {
  const out: any[] = []
  for (let i = 0; ; i += 1000) {
    const rows = await q<any[]>(build().range(i, i + 999))
    out.push(...rows)
    if (rows.length < 1000) return out
  }
}

/** Chạy một thao tác: khóa nút khi đang chạy, báo lỗi bằng thông báo. Trả về true nếu thành công */
export function useBusy() {
  const busy = ref(false)
  async function run(fn: () => Promise<any>, done?: string) {
    if (busy.value) return false
    busy.value = true
    try { await fn(); if (done) toast(done); return true }
    catch (e: any) { toast(e.message, false); return false }
    finally { busy.value = false }
  }
  return { busy, run }
}

/** Danh sách có bộ lọc và phân trang: tự tải lại khi bộ lọc đổi, bỏ kết quả của lần tìm cũ */
export function useList<F extends object>(filters: F, fetcher: (f: F, from: number, to: number) => PromiseLike<any> | Promise<PromiseLike<any>>, size = 30) {
  const rows = ref<any[]>([]), total = ref(0), page = ref(1), loading = ref(true)
  const f = reactive({ ...filters }) as F
  let seq = 0, timer: any
  async function load() {
    const my = ++seq
    loading.value = true
    try {
      const from = (page.value - 1) * size
      const r = await fetcher(f, from, from + size - 1)
      if (my !== seq) return
      if (r.error) throw new Error(translate(r.error))
      rows.value = r.data; total.value = r.count ?? r.data.length
    } catch (e: any) { if (my === seq) toast(e.message, false) }
    finally { if (my === seq) loading.value = false }
  }
  watch(f, () => { clearTimeout(timer); timer = setTimeout(() => { if (page.value === 1) load(); else page.value = 1 }, 250) })
  watch(page, load)
  onMounted(load)
  onUnmounted(() => clearTimeout(timer))
  return reactive({ rows, total, page, loading, size, f, load })
}
