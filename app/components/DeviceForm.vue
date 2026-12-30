<script setup lang="ts">
// Thông tin một chiếc máy, dùng khi nhập kho, chốt thu mua và sửa máy
const m = defineModel<any>({ required: true })
defineProps<{ mode: 'new' | 'buyback' | 'edit' }>()
const { isAdmin } = useSession()
const db = useDb()
const stores = ref<any[]>([]), suppliers = ref<any[]>([])
onMounted(async () => {
  try {
    stores.value = await q(db.from('stores').select('id,name').order('name'))
    if (isAdmin.value) suppliers.value = await q(db.from('suppliers').select('id,name').order('name'))
  } catch (e: any) { toast(e.message, false) }
})
const used = computed(() => m.value.condition === 'used')
</script>
<template>
  <div class="grid">
    <label class="field full"><span>Mẫu máy, phiên bản *</span><VariantPicker v-model="m.variant_id" tracking="serial" required /></label>
    <label v-if="mode === 'new'" class="field"><span>Tình trạng *</span>
      <select v-model="m.condition"><option value="used">Máy cũ</option><option value="new">Máy mới</option></select></label>
    <label class="field"><span>IMEI</span><input v-model.trim="m.imei" inputmode="numeric" pattern="[0-9]{15}" title="IMEI gồm đúng 15 số" maxlength="15" placeholder="15 số"></label>
    <label class="field"><span>IMEI 2</span><input v-model.trim="m.imei2" inputmode="numeric" pattern="[0-9]{15}" title="IMEI gồm đúng 15 số" maxlength="15"></label>
    <label class="field"><span>Serial (laptop, iPad)</span><input v-model.trim="m.serial"></label>
    <template v-if="used">
      <label class="field"><span>Loại</span><select v-model="m.grade"><option :value="null">Chưa xếp loại</option><option v-for="g in GRADES" :key="g" :value="g">{{ gradeText(g) }}</option></select></label>
      <label class="field"><span>Pin (%)</span><input v-model.number="m.battery_percent" type="number" min="1" max="100"></label>
    </template>
    <label class="field"><span>{{ used ? 'Giá bán' : 'Giá bán (trống = giá phiên bản)' }}</span><UiMoney v-model="m.price" /></label>
    <template v-if="mode === 'new' && isAdmin">
      <label class="field"><span>Giá nhập</span><UiMoney v-model="m.cost_price" /></label>
      <label class="field"><span>Nhà cung cấp</span><select v-model="m.supplier_id"><option :value="null">Không ghi</option><option v-for="s in suppliers" :key="s.id" :value="s.id">{{ s.name }}</option></select></label>
    </template>
    <label class="field"><span>Nguồn gốc</span><input v-model.trim="m.region" placeholder="VN/A, LL/A..." list="regions"><datalist id="regions"><option v-for="r in ['VN/A', 'LL/A', 'J/A', 'ZP/A', 'KH/A']" :key="r" :value="r" /></datalist></label>
    <label class="field"><span>Mạng</span><select v-model="m.network"><option value="unlocked">Quốc tế</option><option value="locked">Lock</option></select></label>
    <label class="field"><span>Bảo hành (tháng)</span><input v-model.number="m.warranty_months" type="number" min="0" max="60" placeholder="Mặc định"></label>
    <label class="field"><span>Loại bảo hành</span><select v-model="m.warranty_type"><option :value="null">Mặc định</option><option value="shop">Shop bảo hành</option><option value="manufacturer">Bảo hành hãng</option></select></label>
    <label v-if="stores.length" class="field"><span>Cửa hàng</span><select v-model="m.store_id"><option :value="null">Không ghi</option><option v-for="s in stores" :key="s.id" :value="s.id">{{ s.name }}</option></select></label>
    <label class="field"><span>Phụ kiện kèm máy</span><input v-model.trim="m.included_accessories" placeholder="Hộp, sạc, cáp..."></label>
  </div>
  <template v-if="used">
    <label class="check"><input v-model="m.account_cleared" type="checkbox"><span>Đã kiểm tra: máy đã thoát iCloud / tài khoản Google</span></label>
    <fieldset class="stack tight"><legend>Phiếu kiểm tra (khách xem được)</legend>
      <div class="grid"><label v-for="(t, k) in INSPECTION" :key="k" class="field"><span>{{ t }}</span>
        <input v-model.trim="m.inspection[k]" :list="k === 'replaced' ? undefined : 'checks'" :placeholder="k === 'replaced' ? 'Pin, màn...' : ''"></label></div>
      <datalist id="checks"><option v-for="c in ['Tốt', 'Zin', 'Đã thay', 'Lỗi nhẹ', 'Lỗi']" :key="c" :value="c" /></datalist></fieldset>
    <label class="field"><span>Mô tả lỗi, trầy xước (khách xem được)</span><textarea v-model.trim="m.defect_note" /></label>
  </template>
  <label class="field"><span>Ghi chú nội bộ</span><input v-model.trim="m.private_note"></label>
</template>
