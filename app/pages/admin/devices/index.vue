<script setup lang="ts">
const db = useDb(), route = useRoute()
const list = useList({ status: String(route.query.status ?? 'available'), condition: '', term: '' }, async (f, from, to) => {
  let r = db.from('devices').select('id,code,condition,grade,battery_percent,price,status,created_at,variant:product_variants!inner(price,color,ram_gb,storage_gb,product:products!inner(name,thumbnail_url)),device_private(imei,serial),device_images(image_url,sort_order)', { count: 'exact' }).order('created_at', { ascending: false }).range(from, to)
  if (f.condition) r = r.eq('condition', f.condition)
  const t = cleanTerm(f.term)
  if (!t) return f.status ? r.eq('status', f.status) : r
  // có từ khóa thì tìm trong mọi trạng thái
  if (/^m\d+$/i.test(t)) return r.ilike('code', `%${t}%`)
  if (/\d{5,}/.test(t) && !t.includes(' ')) {
    const ids = await q<any[]>(db.from('device_private').select('device_id').or(`imei.ilike.*${t}*,imei2.ilike.*${t}*,serial.ilike.*${t}*`).limit(100))
    return r.in('id', ids.map(x => x.device_id))
  }
  return r.ilike('variant.product.name', `%${t}%`)
})
const cover = (d: any) => [...d.device_images].sort((a, b) => a.sort_order - b.sort_order)[0]?.image_url ?? d.variant.product.thumbnail_url
</script>
<template>
  <div class="head"><h1>Kho máy</h1><NuxtLink class="btn primary" to="/admin/devices/new">Nhập máy</NuxtLink></div>
  <div class="tabs"><button :class="{ on: !list.f.status }" @click="list.f.status = ''">Tất cả</button>
    <button v-for="o in options(DEVICE_STATUS)" :key="o.value" :class="{ on: list.f.status === o.value }" @click="list.f.status = o.value">{{ o.text }}</button></div>
  <div class="row"><input v-model="list.f.term" class="grow" type="search" placeholder="Tìm tên máy, mã máy, IMEI, serial" aria-label="Tìm máy">
    <select v-model="list.f.condition" style="width: 130px" aria-label="Tình trạng"><option value="">Mới và cũ</option><option value="new">Máy mới</option><option value="used">Máy cũ</option></select></div>
  <p v-if="list.f.term" class="small muted">Đang tìm trong mọi trạng thái.</p>
  <div class="table-wrap cards"><table><thead><tr><th>Máy</th><th>Tình trạng</th><th>Trạng thái</th><th>Ngày nhập</th><th class="num">Giá bán</th><th /></tr></thead>
    <tbody><tr v-for="d in list.rows" :key="d.id" class="link" @click="navigateTo(`/admin/devices/${d.id}`)">
      <td><div class="row" style="flex-wrap: nowrap"><img v-if="cover(d)" :src="cover(d)" alt="" class="thumb"><div v-else class="thumb" />
        <div><NuxtLink :to="`/admin/devices/${d.id}`" class="strong" @click.stop>{{ d.variant.product.name }} {{ variantLabel(d.variant) }}</NuxtLink><div class="small muted">{{ d.code }} · {{ d.device_private?.imei || d.device_private?.serial }}</div></div></div></td>
      <td>{{ d.condition === 'new' ? 'Mới' : 'Cũ ' + gradeText(d.grade) }}<div v-if="d.battery_percent" class="small muted">Pin {{ d.battery_percent }}%</div></td>
      <td><UiTag :of="DEVICE_STATUS" :value="d.status" /></td><td class="small">{{ dateOnly(d.created_at) }}</td><td class="num strong">{{ money(d.price ?? (d.condition === 'new' ? d.variant.price : null)) }}</td><td class="num"><NuxtLink :to="`/admin/devices/${d.id}`" class="btn sm" :aria-label="`${['sold', 'reserved'].includes(d.status) ? 'Xem' : 'Sửa'} ${d.code}`" @click.stop>{{ ['sold', 'reserved'].includes(d.status) ? 'Xem' : 'Sửa' }}</NuxtLink></td></tr></tbody></table>
    <p v-if="!list.rows.length" class="empty">{{ list.loading ? 'Đang tải...' : 'Không có máy nào' }}</p></div>
  <UiPager :list="list" />
</template>
