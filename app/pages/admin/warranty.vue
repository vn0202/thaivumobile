<script setup lang="ts">
const db = useDb(), { busy, run } = useBusy()
const term = ref(''), found = ref<any[] | null>(null), f = ref<any>(null)
const W = 'id,type,start_date,end_date,voided_at,device:devices!inner(id,code),item:order_items(product_name,variant_name,order:orders(id,code,customer_name,customer_phone))'
const list = useList({ status: '' }, (x, from, to) => { let r = db.from('warranty_claims').select(`*,warranty:warranties(${W})`, { count: 'exact' }).order('created_at', { ascending: false }).range(from, to); if (x.status) r = r.eq('status', x.status); return r })
const search = () => run(async () => {
  const t = cleanTerm(term.value)
  if (t.length < 4) throw new Error('Nhập ít nhất 4 ký tự')
  let ids: string[]
  if (/^m\d+$/i.test(t)) ids = (await q<any[]>(db.from('devices').select('id').ilike('code', `%${t}%`).limit(50))).map(x => x.id)
  else {
    const p = await q<any[]>(db.from('device_private').select('device_id').or(`imei.ilike.*${t}*,imei2.ilike.*${t}*,serial.ilike.*${t}*`).limit(50))
    const o = await q<any[]>(db.from('order_items').select('device_id,order:orders!inner(customer_phone)').ilike('order.customer_phone', `%${t}%`).not('device_id', 'is', null).limit(50))
    ids = [...p, ...o].map(x => x.device_id)
  }
  found.value = ids.length ? await q(db.from('warranties').select(W).in('device_id', [...new Set(ids)]).order('end_date', { ascending: false })) : []
})
const today = () => toLocalInput(new Date().toISOString()).slice(0, 10)
const state = (w: any) => w.voided_at ? { text: 'Đã hủy', tone: 'red' } : w.end_date < today() ? { text: 'Hết hạn', tone: '' } : { text: 'Còn bảo hành', tone: 'green' }
const create = () => run(async () => { await q(db.from('warranty_claims').insert({ warranty_id: f.value.warranty.id, issue: f.value.issue })); f.value = null; await list.load() }, 'Đã nhận máy bảo hành')
const save = () => run(async () => { const { id, issue, resolution, status } = f.value; await q(db.from('warranty_claims').update({ issue, resolution: resolution || null, status }).eq('id', id)); f.value = null; await list.load() }, 'Đã lưu')
</script>
<template>
  <h1>Bảo hành</h1>
  <section class="card stack"><form class="row" @submit.prevent="search"><input v-model="term" class="grow" type="search" placeholder="IMEI, serial, mã máy hoặc số điện thoại khách" aria-label="Tra bảo hành"><button class="btn primary" :disabled="busy">Tra cứu</button></form>
    <p v-if="found && !found.length" class="muted">Không tìm thấy bảo hành nào.</p>
    <div v-for="w in found ?? []" :key="w.id" class="row between line"><div><div class="strong">{{ w.item.product_name }} {{ w.item.variant_name }} <span class="tag" :class="state(w).tone">{{ state(w).text }}</span></div><div class="small muted">{{ w.device.code }} · {{ dateOnly(w.start_date) }} đến {{ dateOnly(w.end_date) }} · {{ w.type === 'shop' ? 'Shop bảo hành' : 'Bảo hành hãng' }}<br><NuxtLink :to="`/admin/orders/${w.item.order.id}`">{{ w.item.order.code }}</NuxtLink> · {{ w.item.order.customer_name }} {{ w.item.order.customer_phone }}</div></div>
      <button v-if="!w.voided_at" class="btn sm" @click="f = { warranty: w, issue: '' }">Nhận bảo hành</button></div></section>
  <h2>Phiếu bảo hành</h2><div class="tabs"><button :class="{ on: !list.f.status }" @click="list.f.status = ''">Tất cả</button><button v-for="o in options(CLAIM_STATUS)" :key="o.value" :class="{ on: list.f.status === o.value }" @click="list.f.status = o.value">{{ o.text }}</button></div>
  <div class="table-wrap"><table><thead><tr><th>Ngày nhận</th><th>Máy</th><th>Lỗi</th><th>Trạng thái</th><th /></tr></thead><tbody><tr v-for="c in list.rows" :key="c.id"><td class="small">{{ dateTime(c.created_at) }}</td><td>{{ c.warranty.item.product_name }} {{ c.warranty.item.variant_name }}<div class="small muted">{{ c.warranty.device.code }} · {{ c.warranty.item.order.customer_name }} {{ c.warranty.item.order.customer_phone }}</div></td><td>{{ c.issue }}<div v-if="c.resolution" class="small muted">{{ c.resolution }}</div></td><td><UiTag :of="CLAIM_STATUS" :value="c.status" /></td><td class="num"><button class="btn sm" @click="f = { ...c }">Cập nhật</button></td></tr></tbody></table><p v-if="!list.rows.length" class="empty">{{ list.loading ? 'Đang tải...' : 'Chưa có phiếu nào' }}</p></div>
  <UiPager :list="list" />
  <UiModal v-if="f" :title="f.id ? 'Cập nhật bảo hành' : 'Nhận máy bảo hành'" @close="f = null"><form class="stack" @submit.prevent="f.id ? save() : create()"><p v-if="!f.id && state(f.warranty).text === 'Hết hạn'" class="note">Máy này đã hết hạn bảo hành.</p><label class="field"><span>Lỗi khách báo *</span><textarea v-model.trim="f.issue" required /></label>
    <template v-if="f.id"><label class="field"><span>Cách xử lý</span><textarea v-model.trim="f.resolution" /></label><label class="field"><span>Trạng thái</span><select v-model="f.status"><option v-for="o in options(CLAIM_STATUS)" :key="o.value" :value="o.value">{{ o.text }}</option></select></label></template><button class="btn primary" :disabled="busy">Lưu</button></form></UiModal>
</template>
<style scoped>.line { padding-top: 12px; border-top: 1px solid var(--line); }</style>
