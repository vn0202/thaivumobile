import type { H3Event } from 'h3'
// Báo tin cho shop qua Telegram. Khóa bot nằm ở NUXT_TELEGRAM_BOT_TOKEN; nơi nhận do admin chọn trong Cài đặt, lưu ở settings.telegram.

export async function telegram<T = any>(method: string, body: Record<string, unknown> = {}): Promise<T> {
  const token = useRuntimeConfig().telegramBotToken
  if (!token) throw fail(400, 'Chưa điền khóa bot NUXT_TELEGRAM_BOT_TOKEN')
  let r: any
  // không ghi lỗi gốc ra log vì đường dẫn có chứa khóa bot
  try { r = await (await fetch(`https://api.telegram.org/bot${token}/${method}`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body), signal: AbortSignal.timeout(6000) })).json() }
  catch { throw fail(502, 'Không kết nối được Telegram') }
  if (r?.ok) return r.result as T
  throw fail(400, r?.error_code === 401 || r?.error_code === 404 ? 'Khóa bot Telegram không đúng' : r?.error_code === 403 ? 'Bot đã bị chặn hoặc bị đưa ra khỏi nhóm' : `Telegram báo lỗi: ${r?.description ?? 'không rõ'}`)
}

export type TelegramChat = { chat_id: number, name: string }
export async function telegramChat(): Promise<TelegramChat | null> {
  const { data } = await serviceDb().from('settings').select('value').eq('key', 'telegram').maybeSingle()
  return data?.value?.chat_id ? data.value : null
}

export const telegramOn = () => !!useRuntimeConfig().telegramBotToken

/** Gửi tin sau khi đã trả lời khách. Lỗi ở đây chỉ ghi log, không bao giờ làm hỏng đơn. */
export function notifyShop(event: H3Event, build: () => Promise<(string | null | undefined | false)[]>) {
  if (!telegramOn()) return
  event.waitUntil((async () => {
    try {
      const chat = await telegramChat()
      if (!chat) return
      const text = (await build()).filter(Boolean).join('\n').slice(0, 4000)
      await telegram('sendMessage', { chat_id: chat.chat_id, text, link_preview_options: { is_disabled: true } })
    } catch (e: any) { console.error(`Báo Telegram: ${e.message}`) }
  })())
}

/** Link mở trang admin. Chỉ dùng tên miền do Vercel khai báo, không lấy từ yêu cầu của khách. */
export function adminLink(path: string) {
  const host = (globalThis as any).process?.env?.VERCEL_PROJECT_PRODUCTION_URL
  return host ? `\nMở: https://${host}/admin/${path}` : ''
}
export const vnd = (n: number) => `${Number(n).toLocaleString('vi-VN')}đ`
