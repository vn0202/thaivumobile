<script setup lang="ts">
const db = useDb(), route = useRoute()
const list = useList({ status: String(route.query.status ?? ''), term: '', channel: '' }, (f, from, to) => {
  let r = db.from('orders').select('id,code,created_at,customer_name,customer_phone,channel,status,total,hold_expires_at,order_items(product_name,variant_name,quantity)', { count: 'exact' }).order('created_at', { ascending: false }).range(from, to)
  if (f.status) r = r.eq('status', f.status)
  if (f.channel) r = r.eq('channel', f.channel)
  const t = cleanTerm(f.term)
  if (t) r = r.or(`code.ilike.*${t}*,customer_phone.ilike.*${t}*,customer_name.ilike.*${t}*`)
  return r
})
const names = (o: any) => o.order_items.map((i: any) => `${i.product_name} ${i.variant_name}${i.quantity > 1 ? ' x' + i.quantity : ''}`.trim()).join(', ')
</script>
<template>
  <div class="head"><h1>Đơn hàng</h1><NuxtLink class="btn primary" to="/admin/orders/new">Tạo đơn</NuxtLink></div>
  <div class="tabs"><button :class="{ on: !list.f.status }" @click="list.f.status = ''">Tất cả</button>
    <button v-for="o in options(ORDER_STATUS)" :key="o.value" :class="{ on: list.f.status === o.value }" @click="list.f.status = o.value">{{ o.text }}</button></div>
  <div class="row"><input v-model="list.f.term" class="grow" type="search" placeholder="Tìm mã đơn, tên, số điện thoại" aria-label="Tìm đơn">
    <select v-model="list.f.channel" style="width: 150px" aria-label="Kênh bán"><option value="">Mọi kênh</option><option v-for="o in options(CHANNEL)" :key="o.value" :value="o.value">{{ o.text }}</option></select></div>
  <div class="table-wrap cards"><table>
    <thead><tr><th>Đơn</th><th>Khách</th><th>Sản phẩm</th><th>Trạng thái</th><th class="num">Tổng tiền</th></tr></thead>
    <tbody><tr v-for="o in list.rows" :key="o.id" class="link" @click="navigateTo(`/admin/orders/${o.id}`)">
      <td><NuxtLink :to="`/admin/orders/${o.id}`" class="strong" @click.stop>{{ o.code }}</NuxtLink><div class="small muted">{{ dateTime(o.created_at) }}</div></td>
      <td>{{ o.customer_name }}<div class="small muted">{{ o.customer_phone }}</div></td>
      <td class="products">{{ names(o) }}</td>
      <td><UiTag :of="ORDER_STATUS" :value="o.status" /><div class="small muted">{{ CHANNEL[o.channel]?.text }}</div></td>
      <td class="num strong">{{ money(o.total) }}</td></tr></tbody></table>
    <p v-if="!list.rows.length" class="empty">{{ list.loading ? 'Đang tải...' : 'Chưa có đơn nào' }}</p></div>
  <UiPager :list="list" />
</template>
<style scoped>.products { min-width: 200px; max-width: 360px; }</style>
