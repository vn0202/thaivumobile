/** Admin nối bot Telegram của shop: xem trạng thái, tìm nơi vừa nhắn cho bot, chọn nơi nhận, gửi thử, tắt */
export default defineEventHandler(async (event) => {
  limit(event, 'telegram', 40, 10)
  const db = serviceDb(), jwt = getHeader(event, 'authorization')?.replace(/^Bearer /i, '')
  const { data } = jwt ? await db.auth.getUser(jwt) : { data: null }
  const { data: me } = data?.user ? await db.from('profiles').select('role').eq('id', data.user.id).eq('is_active', true).maybeSingle() : { data: null }
  if (me?.role !== 'admin') throw fail(403, 'Chỉ quản trị mới dùng được mục này')

  const b = await jsonBody(event)
  const store = async (value: TelegramChat | null) => {
    const { error } = value ? await db.from('settings').upsert({ key: 'telegram', value, description: 'Nơi nhận tin báo đơn qua Telegram', is_public: false }) : await db.from('settings').delete().eq('key', 'telegram')
    if (error) { console.error(`Lưu Telegram: ${error.message}`); throw fail(500, 'Chưa lưu được, vui lòng thử lại') }
  }
  const hello = (chat_id: number) => telegram('sendMessage', { chat_id, text: 'Thái Vũ Mobile: đã nối thành công. Đơn hàng và yêu cầu bán máy mới sẽ báo ở đây.' })

  if (b.action === 'find') {
    // người hoặc nhóm nhắn cho bot trong 24 giờ qua
    const seen = new Map<number, TelegramChat>()
    for (const u of await telegram<any[]>('getUpdates')) {
      const c = (u.message ?? u.my_chat_member)?.chat
      if (c && c.type !== 'channel') seen.set(c.id, { chat_id: c.id, name: String(c.title ?? [c.first_name, c.last_name].filter(Boolean).join(' ')).slice(0, 80) + (c.type === 'private' ? '' : ' (nhóm)') })
    }
    return { chats: [...seen.values()].reverse().slice(0, 10) }
  }
  if (b.action === 'save') {
    const chat_id = Number(b.chat_id)
    if (!Number.isSafeInteger(chat_id) || !chat_id) throw fail(400, 'Nơi nhận không hợp lệ')
    await hello(chat_id) // gửi được mới lưu
    await store({ chat_id, name: text(b.name, 90) ?? String(chat_id) })
  } else if (b.action === 'test') {
    const chat = await telegramChat()
    if (!chat) throw fail(400, 'Chưa chọn nơi nhận')
    await hello(chat.chat_id)
  } else if (b.action === 'off') await store(null)

  const bot = telegramOn() ? await telegram<{ username: string }>('getMe').then(x => ({ name: x.username, error: '' }), e => ({ name: '', error: String(e.message) })) : null
  return { bot, chat: await telegramChat() }
})
