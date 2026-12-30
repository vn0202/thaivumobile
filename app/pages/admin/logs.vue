<script setup lang="ts">
const db = useDb(), people = ref<Record<string, string>>({})
const TABLES: Record<string, string> = { devices: 'Máy', device_private: 'IMEI, nguồn nhập', device_costs: 'Giá vốn', product_variants: 'Phiên bản, giá', promotions: 'Chương trình sale', promotion_items: 'Hàng được sale', vouchers: 'Mã giảm giá', buyback_prices: 'Bảng giá thu', profiles: 'Tài khoản', settings: 'Cài đặt' }
const ACTIONS: Record<string, string> = { insert: 'Thêm', update: 'Sửa', delete: 'Xóa' }
const FIELDS: Record<string, string> = { price: 'giá', status: 'trạng thái', role: 'quyền', amount: 'số tiền', is_active: 'đang bật', grade: 'loại', battery_percent: 'pin', value: 'giá trị', min_price: 'giá thấp nhất', max_price: 'giá cao nhất', account_cleared: 'đã thoát iCloud', full_name: 'tên', name: 'tên', code: 'mã', sku: 'SKU', inspection: 'phiếu kiểm tra', imei: 'IMEI', in_stock: 'trong kho', kind: 'loại', note: 'ghi chú', color: 'màu' }
onMounted(async () => { for (const p of (await db.from('profiles').select('id,email,full_name')).data ?? []) people.value[p.id] = p.full_name || p.email })
const list = useList({ table: '' }, (f, from, to) => { let r = db.from('audit_logs').select('*', { count: 'exact' }).order('id', { ascending: false }).range(from, to); if (f.table) r = r.eq('table_name', f.table); return r }, 50)
const show = (k: string, v: any) => v == null ? 'trống' : v === true ? 'có' : v === false ? 'không' : /price|amount/.test(k) ? money(v) : k === 'status' ? DEVICE_STATUS[v]?.text ?? v : k === 'kind' ? COST_KIND[v]?.text ?? v : k === 'role' ? ROLE[v]?.text ?? v : typeof v === 'object' ? JSON.stringify(v) : String(v)
const HIDE = /(^id$|_id$|_at$|created_by)/
const text = (l: any) => l.action === 'update' ? Object.keys(l.new_data).filter(k => !HIDE.test(k)).map(k => `${FIELDS[k] ?? k}: ${show(k, l.old_data[k])} → ${show(k, l.new_data[k])}`).join('; ') : Object.entries(l.new_data ?? l.old_data).filter(([k, v]) => FIELDS[k] && !HIDE.test(k) && v != null && JSON.stringify(v) !== '{}').map(([k, v]) => `${FIELDS[k]}: ${show(k, v)}`).join('; ')
const link = (l: any) => l.table_name === 'devices' || l.table_name === 'device_private' ? l.record_id : l.table_name === 'device_costs' ? (l.new_data ?? l.old_data)?.device_id : null
</script>
<template>
  <div class="head"><h1>Nhật ký</h1><select v-model="list.f.table" style="width: 200px" aria-label="Loại dữ liệu"><option value="">Tất cả</option><option v-for="(t, k) in TABLES" :key="k" :value="k">{{ t }}</option></select></div>
  <div class="table-wrap"><table><thead><tr><th>Lúc</th><th>Người làm</th><th>Việc</th><th>Chi tiết</th></tr></thead><tbody><tr v-for="l in list.rows" :key="l.id"><td class="small" style="white-space: nowrap">{{ dateTime(l.created_at) }}</td><td>{{ l.actor_id ? people[l.actor_id] ?? 'Tài khoản đã xóa' : 'Hệ thống' }}</td><td>{{ ACTIONS[l.action] }}: {{ TABLES[l.table_name] ?? l.table_name }}<div v-if="link(l)" class="small"><NuxtLink :to="`/admin/devices/${link(l)}`">Xem máy</NuxtLink></div></td><td class="small wrap">{{ text(l) }}</td></tr></tbody></table><p v-if="!list.rows.length" class="empty">{{ list.loading ? 'Đang tải...' : 'Chưa có gì' }}</p></div>
  <UiPager :list="list" />
</template>
