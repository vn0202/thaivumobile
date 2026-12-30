/** Gọi server của web (đặt hàng, thu mua, tra cứu). Lỗi trả về luôn là câu tiếng Việt cho khách. */
export async function api<T>(path: string, body: Record<string, any> | FormData): Promise<T> {
  try { return await $fetch<T>(path, { method: 'POST', body, retry: 0 }) as T }
  catch (e: any) { throw new Error(e.data?.message || 'Mạng đang chập chờn, vui lòng thử lại') }
}
export const phoneError = (p: string) => {
  const d = p.replace(/\D/g, '')
  return /^(0\d{9,10}|84\d{9,10})$/.test(d) ? '' : 'Số điện thoại cần có 10 số, ví dụ 0912345678'
}
