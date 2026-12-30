<script setup lang="ts">
const db = useDb(), id = String(useRoute().params.id)
const { busy, run } = useBusy()
const o = ref<any>(null), logs = ref<any[]>([]), modal = ref(''), form = ref<any>({})
const paid = computed(() => o.value?.payments.reduce((a: number, p: any) => a + (p.kind === 'refund' ? -p.amount : p.amount), 0) ?? 0)
const due = computed(() => (o.value?.total ?? 0) - paid.value)
const closed = computed(() => ['cancelled', 'returned'].includes(o.value?.status))
async function load() {
  o.value = await q(db.from('orders').select('*, order_items(*, device:devices(id,code,status,condition,device_private(imei,serial)), warranties(id,end_date,voided_at)), payments(*)').eq('id', id).maybeSingle())
  if (!o.value) throw new Error('Không tìm thấy đơn hàng')
  o.value.payments.sort((a: any, b: any) => a.created_at.localeCompare(b.created_at))
  logs.value = await q(db.from('order_logs').select('*').eq('order_id', id).order('id'))
}
onMounted(() => run(load))
const open = (m: string, f: any = {}) => { form.value = f; modal.value = m }
const act = async (fn: string, args: any, done: string) => { if (await run(async () => { await q(db.rpc(fn, { p_order: id, ...args })); modal.value = ''; await load() }, done) === false) await load().catch(() => {}) }
const complete = () => { if (due.value <= 0 || confirm(`Khách còn thiếu ${money(due.value)}. Vẫn hoàn thành đơn?`)) act('complete_order', {}, 'Đơn đã hoàn thành') }
const pay = () => act('add_payment', { p_kind: form.value.kind, p_method: form.value.method, p_amount: form.value.amount, p_note: form.value.note || null }, form.value.kind === 'refund' ? 'Đã ghi hoàn tiền' : 'Đã ghi nhận tiền')
const saveInfo = () => run(async () => { await q(db.from('orders').update(form.value).eq('id', id)); modal.value = ''; await load() }, 'Đã lưu')
const editInfo = () => { const { recipient_name, recipient_phone, shipping_address, carrier, tracking_code, note } = o.value; open('info', { recipient_name, recipient_phone, shipping_address, carrier, tracking_code, note }) }
const giveBack = () => { if (!form.value.items.length) return toast('Chọn món khách trả', false); act('return_items', { p_items: form.value.items }, 'Đã nhận hàng trả. Nhớ ghi hoàn tiền nếu có.') }
async function openSwap(i: any) {
  await run(async () => { const list = await q(db.from('devices').select('id,code,battery_percent,grade,price,device_private(imei,serial)').eq('variant_id', i.variant_id).eq('condition', i.device.condition).eq('status', 'available').order('created_at')); open('swap', { item: i.id, list }) })
}
const swap = (d: string) => run(async () => { await q(db.rpc('swap_order_device', { p_item: form.value.item, p_new_device: d })); modal.value = ''; await load() }, 'Đã đổi máy')
</script>
<template>
  <p v-if="!o" class="empty">{{ busy ? 'Đang tải...' : 'Không tìm thấy đơn hàng' }}</p>
  <template v-else>
    <div class="head"><div><div class="row"><h1>{{ o.code }}</h1><UiTag :of="ORDER_STATUS" :value="o.status" /></div><p class="muted small">{{ dateTime(o.created_at) }} · {{ CHANNEL[o.channel]?.text }}</p></div>
      <div class="row">
        <button v-if="o.status === 'pending'" class="btn primary" :disabled="busy" @click="act('confirm_order', {}, 'Đã xác nhận đơn')">Xác nhận đơn</button>
        <button v-if="o.status === 'confirmed' && o.fulfillment === 'delivery'" class="btn primary" :disabled="busy" @click="open('ship', { carrier: o.carrier, tracking: o.tracking_code })">Gửi hàng</button>
        <button v-if="o.status === 'shipping' || (o.status === 'confirmed' && o.fulfillment === 'pickup')" class="btn primary" :disabled="busy" @click="complete">Khách đã nhận hàng</button>
        <button v-if="o.status === 'completed'" class="btn" :disabled="busy" @click="open('return', { items: [] })">Khách trả hàng</button>
        <button v-if="['pending', 'confirmed', 'shipping'].includes(o.status)" class="btn danger" :disabled="busy" @click="open('cancel', { reason: '' })">Hủy đơn</button></div></div>
    <p v-if="o.hold_expires_at" class="note">Đang giữ hàng đến {{ dateTime(o.hold_expires_at) }}. Quá giờ mà chưa thu tiền, đơn sẽ tự hủy.</p>
    <p v-if="closed && paid > 0" class="note red">Đơn đã {{ o.status === 'cancelled' ? 'hủy' : 'trả hàng' }} nhưng shop còn giữ {{ money(paid) }} của khách.</p>
    <div class="cols">
      <div class="stack">
        <section class="card stack tight"><h2>Sản phẩm</h2>
          <div v-for="i in o.order_items" :key="i.id" class="item">
            <div class="grow"><div class="strong wrap">{{ i.product_name }} {{ i.variant_name }}<template v-if="i.quantity > 1"> x{{ i.quantity }}</template></div>
              <div v-if="i.device" class="small muted"><NuxtLink :to="`/admin/devices/${i.device.id}`">{{ i.device.code }}</NuxtLink> · {{ i.device.device_private?.imei || i.device.device_private?.serial }}</div>
              <div class="row"><span v-if="i.is_gift" class="tag green">Quà tặng</span><span v-if="i.returned_at" class="tag red">Đã trả</span>
                <span v-if="i.warranties && !i.warranties.voided_at" class="small muted">Bảo hành đến {{ dateOnly(i.warranties.end_date) }}</span>
                <button v-if="i.device && ['pending', 'confirmed'].includes(o.status)" class="btn sm" :disabled="busy" @click="openSwap(i)">Đổi máy khác</button></div></div>
            <div class="num"><div class="strong">{{ money(i.unit_price * i.quantity) }}</div><s v-if="i.discount" class="small muted">{{ money(i.list_price * i.quantity) }}</s></div>
          </div></section>
        <section class="card stack tight"><div class="row between"><h2>Tiền đã thu</h2>
          <div class="row"><button v-if="!closed && due > 0" class="btn sm" @click="open('pay', { kind: o.status === 'completed' || o.status === 'shipping' ? 'payment' : 'deposit', method: o.payment_method, amount: due, note: '' })">Thu tiền</button>
            <NuxtLink v-if="['pending', 'confirmed'].includes(o.status) && due > 0" class="btn sm" :to="`/admin/buyback?new=1&phone=${o.customer_phone}&name=${encodeURIComponent(o.customer_name)}`">Đổi máy cũ</NuxtLink>
            <button v-if="paid > 0" class="btn sm" @click="open('pay', { kind: 'refund', method: 'cash', amount: closed ? paid : null, note: '' })">Hoàn tiền</button></div></div>
          <p v-if="!o.payments.length" class="muted">Chưa thu tiền</p>
          <div v-for="p in o.payments" :key="p.id" class="item"><div class="grow">{{ PAY_KIND[p.kind]?.text }} · {{ PAY_METHOD[p.method]?.text }}<div class="small muted">{{ dateTime(p.created_at) }}<template v-if="p.note"> · {{ p.note }}</template></div></div>
            <div class="num strong" :class="{ neg: p.kind === 'refund' }">{{ p.kind === 'refund' ? '-' : '' }}{{ money(p.amount) }}</div></div></section>
        <section class="card stack tight"><h2>Lịch sử</h2><div v-for="l in logs" :key="l.id" class="row small"><span class="muted">{{ dateTime(l.created_at) }}</span><UiTag :of="ORDER_STATUS" :value="l.to_status" /><span v-if="l.note">{{ l.note }}</span></div></section>
      </div>
      <div class="stack">
        <section class="card"><dl class="dl"><dt>Tạm tính</dt><dd>{{ money(o.subtotal) }}</dd>
          <template v-if="o.voucher_discount"><dt>Mã {{ o.voucher_code }}</dt><dd>-{{ money(o.voucher_discount) }}</dd></template>
          <template v-if="o.manual_discount"><dt>Giảm thêm</dt><dd>-{{ money(o.manual_discount) }}</dd></template>
          <template v-if="o.fulfillment === 'delivery'"><dt>Phí ship</dt><dd>{{ money(o.shipping_fee) }}</dd></template>
          <dt class="total">Tổng</dt><dd class="total">{{ money(o.total) }}</dd><dt>Đã thu</dt><dd>{{ money(paid) }}</dd>
          <template v-if="!closed"><dt class="strong">Còn thiếu</dt><dd class="strong" :class="{ neg: due > 0 }">{{ money(due) }}</dd></template></dl></section>
        <section class="card stack tight"><div class="row between"><h2>Khách và giao hàng</h2><button class="btn sm" @click="editInfo">Sửa</button></div>
          <dl class="dl"><dt>Khách</dt><dd>{{ o.customer_name }}</dd><dt>Điện thoại</dt><dd><a :href="`tel:${o.customer_phone}`">{{ o.customer_phone }}</a></dd>
            <dt>Nhận hàng</dt><dd>{{ o.fulfillment === 'pickup' ? 'Tại shop' : 'Giao tận nơi' }}</dd>
            <template v-if="o.fulfillment === 'delivery'"><dt>Người nhận</dt><dd>{{ o.recipient_name }}<br>{{ o.recipient_phone }}</dd><dt>Địa chỉ</dt><dd>{{ o.shipping_address }}</dd>
              <template v-if="o.carrier || o.tracking_code"><dt>Vận chuyển</dt><dd>{{ o.carrier }} {{ o.tracking_code }}</dd></template></template>
            <dt>Thanh toán</dt><dd>{{ PAY_METHOD[o.payment_method]?.text }}</dd><template v-if="o.note"><dt>Ghi chú</dt><dd>{{ o.note }}</dd></template></dl></section>
      </div>
    </div>
    <UiModal v-if="modal === 'cancel'" title="Hủy đơn" @close="modal = ''"><form class="stack" @submit.prevent="act('cancel_order', { p_reason: form.reason }, 'Đã hủy đơn')">
      <p v-if="o.status === 'shipping'" class="note">Hàng đang giao: máy sẽ về trạng thái đang kiểm tra, cần kiểm tra lại trước khi bán.</p>
      <label class="field"><span>Lý do *</span><input v-model.trim="form.reason" required></label><button class="btn danger" :disabled="busy">Hủy đơn này</button></form></UiModal>
    <UiModal v-if="modal === 'ship'" title="Gửi hàng" @close="modal = ''"><form class="stack" @submit.prevent="act('ship_order', { p_carrier: form.carrier || null, p_tracking: form.tracking || null }, 'Đã chuyển sang đang giao')">
      <label class="field"><span>Đơn vị vận chuyển</span><input v-model.trim="form.carrier" placeholder="GHTK, Viettel Post, shop tự giao..."></label><label class="field"><span>Mã vận đơn</span><input v-model.trim="form.tracking"></label><button class="btn primary" :disabled="busy">Xác nhận đã gửi</button></form></UiModal>
    <UiModal v-if="modal === 'pay'" :title="form.kind === 'refund' ? 'Hoàn tiền cho khách' : 'Thu tiền'" @close="modal = ''"><form class="stack" @submit.prevent="pay"><div class="grid">
      <label v-if="form.kind !== 'refund'" class="field"><span>Loại</span><select v-model="form.kind"><option value="deposit">Đặt cọc</option><option value="payment">Thanh toán</option></select></label>
      <label class="field"><span>Hình thức</span><select v-model="form.method"><option v-for="m in options(PAY_METHOD).filter(x => x.value !== 'trade_in')" :key="m.value" :value="m.value">{{ m.text }}</option></select></label>
      <label class="field"><span>Số tiền *</span><UiMoney v-model="form.amount" required /></label></div><label class="field"><span>Ghi chú</span><input v-model.trim="form.note"></label>
      <button class="btn primary" :disabled="busy || !form.amount">{{ form.kind === 'refund' ? 'Ghi hoàn tiền' : 'Ghi nhận' }}</button></form></UiModal>
    <UiModal v-if="modal === 'return'" title="Khách trả hàng" @close="modal = ''"><form class="stack" @submit.prevent="giveBack">
      <label v-for="i in o.order_items.filter((x: any) => !x.returned_at)" :key="i.id" class="check"><input v-model="form.items" type="checkbox" :value="i.id"><span>{{ i.product_name }} {{ i.variant_name }}</span></label>
      <p class="muted small">Máy trả sẽ về trạng thái đang kiểm tra và bị hủy bảo hành. Phụ kiện cộng lại vào kho.</p><button class="btn primary" :disabled="busy">Nhận hàng trả</button></form></UiModal>
    <UiModal v-if="modal === 'swap'" title="Đổi sang máy khác" @close="modal = ''"><p class="muted small">Chỉ hiện máy cùng phiên bản đang bán. Giá trên đơn giữ nguyên.</p><p v-if="!form.list.length">Không còn máy nào khác.</p>
      <div v-for="d in form.list" :key="d.id" class="row between"><span>{{ d.code }} · {{ d.device_private?.imei || d.device_private?.serial }} <span class="muted">{{ gradeText(d.grade) }} {{ d.battery_percent ? d.battery_percent + '%' : '' }}</span></span><button class="btn sm" :disabled="busy" @click="swap(d.id)">Chọn</button></div></UiModal>
    <UiModal v-if="modal === 'info'" title="Thông tin giao hàng" @close="modal = ''"><form class="stack" @submit.prevent="saveInfo"><div class="grid">
      <label class="field"><span>Người nhận</span><input v-model.trim="form.recipient_name"></label><label class="field"><span>Điện thoại</span><input v-model.trim="form.recipient_phone" type="tel"></label>
      <label class="field full"><span>Địa chỉ</span><input v-model.trim="form.shipping_address" :required="o.fulfillment === 'delivery'"></label>
      <label class="field"><span>Vận chuyển</span><input v-model.trim="form.carrier"></label><label class="field"><span>Mã vận đơn</span><input v-model.trim="form.tracking_code"></label>
      <label class="field full"><span>Ghi chú</span><input v-model.trim="form.note"></label></div><button class="btn primary" :disabled="busy">Lưu</button></form></UiModal>
  </template>
</template>
<style scoped>.item { display: flex; align-items: flex-start; gap: 12px; padding: 10px 0; border-top: 1px solid var(--line); }</style>
