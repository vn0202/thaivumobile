<script setup lang="ts">
type Chat = { chat_id: number, name: string }
type State = { bot: { name: string, error: string } | null, chat: Chat | null }
const db = useDb(), { busy, run } = useBusy()
const state = ref<State | null>(null), chats = ref<Chat[] | null>(null)
async function call<T>(body: Record<string, any>) {
  const { data } = await db.auth.getSession()
  try { return await $fetch<T>('/api/admin/telegram', { method: 'POST', retry: 0, body, headers: { authorization: `Bearer ${data.session?.access_token}` } }) as T }
  catch (e: any) { throw new Error(e.data?.message || 'Chưa kết nối được máy chủ') }
}
const load = () => run(async () => { state.value = await call<State>({ action: 'status' }) })
const find = () => run(async () => { chats.value = (await call<{ chats: Chat[] }>({ action: 'find' })).chats })
const save = (c: Chat) => run(async () => { state.value = await call<State>({ action: 'save', ...c }); chats.value = null }, 'Đã nối, hãy xem tin nhắn trên Telegram')
const test = () => run(async () => { state.value = await call<State>({ action: 'test' }) }, 'Đã gửi tin thử')
const off = () => { if (confirm('Tắt báo đơn qua Telegram?')) run(async () => { state.value = await call<State>({ action: 'off' }) }, 'Đã tắt') }
onMounted(load)
</script>
<template>
  <section class="card stack"><h2>Báo đơn mới qua Telegram</h2>
    <p class="muted small">Có đơn đặt trên web hoặc yêu cầu bán máy, điện thoại nhận tin ngay. Tin có tên và số điện thoại khách, nên chỉ nối với người của shop.</p>
    <template v-if="!state"><p v-if="busy" class="muted">Đang kiểm tra...</p><div v-else><button class="btn" @click="load">Kiểm tra kết nối</button></div></template>
    <p v-else-if="!state.bot" class="note">Chưa có bot. Mở Telegram, nhắn /newbot cho @BotFather để tạo bot, rồi điền khóa nhận được vào biến NUXT_TELEGRAM_BOT_TOKEN ở nơi chạy web.</p>
    <p v-else-if="state.bot.error" class="note red">{{ state.bot.error }}</p>
    <template v-else>
      <div v-if="state.chat" class="row between"><span>Đang gửi đến <b>{{ state.chat.name }}</b></span><div class="row"><button class="btn sm" :disabled="busy" @click="test">Gửi tin thử</button><button class="btn sm danger" :disabled="busy" @click="off">Tắt</button></div></div>
      <template v-else>
        <p>Mở <a :href="`https://t.me/${state.bot.name}`" target="_blank" rel="noopener">@{{ state.bot.name }}</a> trên Telegram, bấm Start hoặc nhắn một tin bất kỳ, rồi bấm nút dưới. Muốn cả nhóm cùng nhận thì thêm bot vào nhóm.</p>
        <div><button class="btn primary" :disabled="busy" @click="find">Tìm nơi nhận</button></div>
        <p v-if="chats && !chats.length" class="note">Chưa thấy ai nhắn cho bot. Nhắn một tin rồi tìm lại.</p>
        <div v-for="c in chats ?? []" :key="c.chat_id" class="row between"><span>{{ c.name }}</span><button class="btn sm" :disabled="busy" @click="save(c)">Gửi vào đây</button></div>
      </template>
    </template>
  </section>
</template>
