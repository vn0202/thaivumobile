import type { H3Event } from 'h3'

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i
export const text = (v: unknown, max: number) => typeof v === 'string' ? v.trim().slice(0, max) || null : null
export const uuid = (v: unknown) => typeof v === 'string' && UUID.test(v) ? v : null
export const oneOf = <T extends string>(v: unknown, list: readonly T[]) => list.includes(v as T) ? v as T : null
export const whole = (v: unknown, min: number, max: number) => { const n = Number(v); return v !== null && v !== '' && Number.isInteger(n) && n >= min && n <= max ? n : null }

export async function jsonBody(event: H3Event): Promise<Record<string, unknown>> {
  if (Number(getHeader(event, 'content-length') ?? 0) > 20_000) throw fail(413, 'Dữ liệu gửi lên quá lớn')
  const b = await readBody(event).catch(() => null)
  if (!b || typeof b !== 'object' || Array.isArray(b)) throw fail(400, 'Dữ liệu gửi lên không hợp lệ')
  return b
}

// Đếm trong bộ nhớ của từng máy chủ: đủ chặn bấm liên tục và dò mã đơn giản.
const hits = new Map<string, { n: number, until: number }>()
/** Tối đa `max` lần trong `minutes` phút cho mỗi địa chỉ IP */
export function limit(event: H3Event, name: string, max: number, minutes: number) {
  const now = Date.now(), key = `${name}:${getRequestIP(event, { xForwardedFor: true }) ?? ''}`
  if (hits.size > 5000) for (const [k, h] of hits) if (h.until < now) hits.delete(k)
  const h = hits.get(key)
  if (!h || h.until < now) { hits.set(key, { n: 1, until: now + minutes * 60_000 }); return }
  if (++h.n > max) throw fail(429, 'Bạn thao tác hơi nhanh, vui lòng đợi vài phút rồi thử lại')
}
