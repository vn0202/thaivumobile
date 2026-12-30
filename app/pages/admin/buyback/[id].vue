<script setup lang="ts">
const db = useDb(), id = String(useRoute().params.id), { busy, run } = useBusy()
const r = ref<any>(null), photos = ref<any[]>([]), prices = ref<any[]>([]), orders = ref<any[]>([]), device = ref<any>(null), buying = ref(false)
const f = reactive<any>({ quoted_price: null, appointment_at: '', staff_note: '' }), deal = reactive<any>({ price: null, order: null, sell: false }), m = ref<any>(null)
const open = computed(() => r.value && ['new', 'quoted', 'scheduled'].includes(r.value.status))
async function load() {
  r.value = await q(db.from('buyback_requests').select('*, variant:product_variants!variant_id(id,price,color,ram_gb,storage_gb,product:products(name)), wanted:product_variants!wanted_variant_id(color,ram_gb,storage_gb,product:products(name)), buyback_images(id,storage_path), order:orders!order_id(id,code)').eq('id', id).maybeSingle())
  if (!r.value) throw new Error('Không tìm thấy phiếu')
  Object.assign(f, { quoted_price: r.value.quoted_price, appointment_at: toLocalInput(r.value.appointment_at), staff_note: r.value.staff_note ?? '' })
  const paths = r.value.buyback_images.map((i: any) => i.storage_path)
  photos.value = paths.length ? (await q<any[]>(db.storage.from('buyback').createSignedUrls(paths, 3600))).filter(x => x.signedUrl) : []
  prices.value = r.value.variant_id ? await q(db.from('buyback_prices').select('grade,min_price,max_price').eq('variant_id', r.value.variant_id)) : []
  if (r.value.status === 'purchased') { const p = await q(db.from('device_private').select('device:devices(id,code,status)').eq('buyback_request_id', id).maybeSingle()); device.value = p?.device }
}
onMounted(() => run(load))
const save = (status?: string) => run(async () => {
  if (status === 'quoted' && f.quoted_price == null) throw new Error('Nhập giá báo cho khách trước')
  if (status === 'scheduled' && !f.appointment_at) throw new Error('Chọn giờ hẹn trước')
  await q(db.from('buyback_requests').update({ quoted_price: f.quoted_price, appointment_at: fromLocalInput(f.appointment_at), staff_note: f.staff_note || null, ...(status && { status }) }).eq('id', id)); await load()
}, 'Đã lưu')
const startBuying = () => run(async () => {
  m.value = { ...emptyDevice('used'), variant_id: r.value.variant_id, grade: r.value.declared_grade, battery_percent: r.value.declared_battery }
  deal.price = f.quoted_price
  orders.value = await q(db.from('orders').select('id,code,total').eq('customer_phone', r.value.customer_phone).in('status', ['pending', 'confirmed']))
  buying.value = true
})
const buy = async () => {
  if (!confirm(`Chốt mua máy với giá ${money(deal.price)}? Bước này không hoàn tác được.`)) return
  let dev = ''
  const ok = await run(async () => {
    if (deal.sell && !(m.value.grade && m.value.price && m.value.account_cleared)) throw new Error('Muốn bán ngay cần có loại, giá bán và đã thoát iCloud/Google')
    const { cost_price, supplier_id, ...p } = devicePayload(m.value)
    dev = await q(db.rpc('complete_buyback', { p_request: id, p_final_price: deal.price, p_device: p, p_order: deal.order }))
    if (deal.sell) { try { await q(db.from('devices').update({ status: 'available' }).eq('id', dev)) } catch (e: any) { toast(`Đã mua máy nhưng chưa đưa lên bán được: ${e.message}`, false) } }
  }, 'Đã mua máy, máy đã vào kho')
  if (ok) navigateTo(deal.order ? `/admin/orders/${deal.order}` : `/admin/devices/${dev}`)
}
async function addPhotos(e: Event) {
  const input = e.target as HTMLInputElement, files = [...input.files ?? []]
  await run(async () => { for (const x of files) await q(db.from('buyback_images').insert({ request_id: id, storage_path: await uploadImage('buyback', id, x) })); await load() }, 'Đã thêm ảnh')
  input.value = ''
}
</script>
<template>
  <p v-if="!r" class="empty">{{ busy ? 'Đang tải...' : 'Không tìm thấy phiếu' }}</p>
  <template v-else>
    <div class="head"><div><div class="row"><h1>{{ r.code }}</h1><UiTag :of="BUYBACK_STATUS" :value="r.status" /></div><p class="muted small">{{ dateTime(r.created_at) }}</p></div>
      <div v-if="open && !buying" class="row"><button class="btn primary" :disabled="busy" @click="startBuying">Chốt mua</button><button class="btn danger" :disabled="busy" @click="save('rejected')">Từ chối</button><button class="btn" :disabled="busy" @click="save('cancelled')">Khách không bán</button></div></div>
    <p v-if="device" class="note" style="background: var(--green-soft); color: var(--green)">Đã mua giá {{ money(r.final_price) }}. Máy trong kho: <NuxtLink :to="`/admin/devices/${device.id}`">{{ device.code }}</NuxtLink><template v-if="r.order">, trừ vào đơn <NuxtLink :to="`/admin/orders/${r.order.id}`">{{ r.order.code }}</NuxtLink></template>.</p>
    <form v-if="buying" class="card stack" @submit.prevent="buy"><h2>Chốt mua máy</h2>
      <div class="grid"><label class="field"><span>Giá chốt với khách *</span><UiMoney v-model="deal.price" required /></label>
        <label class="field"><span>Trừ vào đơn hàng</span><select v-model="deal.order"><option :value="null">Không, trả tiền cho khách</option><option v-for="o in orders" :key="o.id" :value="o.id">{{ o.code }} ({{ money(o.total) }})</option></select></label></div>
      <DeviceForm v-model="m" mode="buyback" /><label class="check"><input v-model="deal.sell" type="checkbox"><span>Đưa lên bán ngay</span></label>
      <div class="row"><button class="btn primary" :disabled="busy">Chốt mua</button><button type="button" class="btn" @click="buying = false">Quay lại</button></div></form>
    <div v-else class="cols">
      <section class="card stack"><h2>Máy khách bán</h2>
        <dl class="dl"><dt>Máy</dt><dd class="strong">{{ r.variant ? `${r.variant.product.name} ${variantLabel(r.variant)}` : r.device_description }}</dd><dt>Khách tự đánh giá</dt><dd>{{ gradeText(r.declared_grade) || '–' }}</dd><dt>Pin</dt><dd>{{ r.declared_battery ? r.declared_battery + '%' : '–' }}</dd>
          <template v-for="(v, k) in r.declared_condition" :key="k"><dt>{{ INSPECTION[k] ?? k }}</dt><dd>{{ v }}</dd></template><dt>Khách muốn bán</dt><dd>{{ money(r.expected_price) }}</dd><template v-if="r.wanted"><dt>Muốn đổi lên</dt><dd>{{ r.wanted.product.name }} {{ variantLabel(r.wanted) }}</dd></template><template v-if="r.note"><dt>Ghi chú</dt><dd>{{ r.note }}</dd></template></dl>
        <div v-if="photos.length" class="photos"><a v-for="p in photos" :key="p.path" :href="p.signedUrl" target="_blank" rel="noopener"><img :src="p.signedUrl" alt="Ảnh máy khách gửi"></a></div>
        <label v-if="open" class="btn upload">Thêm ảnh<input type="file" accept="image/*" multiple :disabled="busy" @change="addPhotos"></label></section>
      <div class="stack"><section class="card"><dl class="dl"><dt>Khách</dt><dd>{{ r.customer_name }}</dd><dt>Điện thoại</dt><dd><a :href="`tel:${r.customer_phone}`">{{ r.customer_phone }}</a></dd></dl></section>
        <section class="card stack"><h2>Báo giá</h2><dl v-if="prices.length" class="dl"><template v-for="g in GRADES" :key="g"><template v-if="prices.find(p => p.grade === g)"><dt>{{ gradeText(g) }}</dt><dd>{{ money(prices.find(p => p.grade === g).min_price) }} – {{ money(prices.find(p => p.grade === g).max_price) }}</dd></template></template></dl><p v-else class="muted small">Chưa có bảng giá thu cho máy này.</p>
          <label class="field"><span>Giá báo cho khách</span><UiMoney v-model="f.quoted_price" :disabled="!open" /></label><label class="field"><span>Hẹn khách mang máy đến</span><input v-model="f.appointment_at" type="datetime-local" :disabled="!open"></label><label class="field"><span>Ghi chú nội bộ</span><textarea v-model.trim="f.staff_note" :disabled="!open" /></label>
          <div v-if="open" class="row"><button class="btn" :disabled="busy" @click="save('quoted')">Đã báo giá</button><button class="btn" :disabled="busy" @click="save('scheduled')">Đã hẹn</button><button class="btn" :disabled="busy" @click="save()">Lưu</button></div></section></div></div>
  </template>
</template>
<style scoped>.photos { display: grid; grid-template-columns: repeat(auto-fill, minmax(120px, 1fr)); gap: 8px; } .photos img { display: block; width: 100%; aspect-ratio: 1; object-fit: cover; border-radius: 8px; } .upload { align-self: start; position: relative; } .upload input { position: absolute; opacity: 0; width: 1px; height: 1px; }</style>
