<script setup lang="ts">
const db = useDb(), { busy, run } = useBusy()
const m = ref<any>(emptyDevice()), sell = ref(false), images = ref<string[]>([])
async function save(again: boolean) {
  let id = ''
  const ok = await run(async () => {
    if (sell.value && m.value.condition === 'used' && !(m.value.grade && m.value.price && m.value.account_cleared)) throw new Error('Muốn bán ngay, máy cũ cần có loại, giá bán và đã thoát iCloud/Google')
    const p = devicePayload(m.value)
    if (p.cost_price == null) delete p.cost_price
    id = await q(db.rpc('receive_device', { p }))
    // máy đã vào kho: lỗi ở bước sau thì mở trang máy để làm tiếp, không nhập lại
    try {
      if (images.value.length) await q(db.from('device_images').insert(images.value.map((image_url, sort_order) => ({ device_id: id, image_url, sort_order }))))
      if (sell.value) await q(db.from('devices').update({ status: 'available' }).eq('id', id))
    } catch (e: any) { toast(`Đã nhập máy nhưng chưa xong: ${e.message}`, false); again = false }
  }, 'Đã nhập máy vào kho')
  if (!ok) return
  if (again) { m.value = { ...m.value, imei: '', imei2: '', serial: '', battery_percent: null, account_cleared: false, inspection: {}, defect_note: '', private_note: '' }; images.value = [] }
  else navigateTo(`/admin/devices/${id}`)
}
</script>
<template>
  <h1>Nhập máy</h1>
  <form class="card stack" @submit.prevent="save(($event as SubmitEvent).submitter?.id === 'again')">
    <DeviceForm v-model="m" mode="new" />
    <div class="field"><span>Ảnh thật của máy</span><UiImages v-model="images" folder="devices" /></div>
    <label class="check"><input v-model="sell" type="checkbox"><span>Đưa lên bán ngay (bỏ trống: máy ở trạng thái đang kiểm tra)</span></label>
    <div class="row"><button class="btn primary" :disabled="busy">Nhập máy</button><button id="again" class="btn" :disabled="busy">Nhập và thêm máy cùng loại</button></div>
  </form>
</template>
