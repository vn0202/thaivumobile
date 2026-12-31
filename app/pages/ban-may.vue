<script setup lang="ts">
import { Camera, CircleCheck, X } from 'lucide-vue-next'
const db = useDb(), route = useRoute(), { hotline, leaves } = useSite()
const GRADE_TEXT = { 99: 'Như mới, không thấy trầy', A: 'Trầy rất nhẹ, soi kỹ mới thấy', B: 'Trầy, móp nhỏ thấy rõ', C: 'Móp nhiều, nứt hoặc có lỗi' } as Record<string, string>
const { ready: photosReady, photo } = useCategoryPhotos()
const [{ data: models }] = await Promise.all([useBuybackPrices(), photosReady])
/** Tối đa 3 ảnh hàng thật ở đầu trang, mỗi ảnh một loại máy */
const heroPhotos = computed(() => { const all = [...new Set(leaves(false).map(c => photo(c.slug)).filter(Boolean))]; return all.length > 3 ? [all[0], all[Math.floor(all.length / 2)], all.at(-1)] : all })
const STEPS = ['Gửi thông tin và ảnh máy', 'Shop gọi báo giá, hẹn giờ', 'Mang máy đến, nhận tiền hoặc bù đổi']
// ?doi= mã máy cũ (M000128) hoặc id phiên bản máy mới khách muốn đổi lên
const want = String(route.query.doi ?? '')
const { data: wanted } = await useAsyncData(`wanted-${want}`, async () => {
  if (/^M\d+$/i.test(want)) { const d = await q<any>(db.from('v_used_devices').select('variant_id,code,product_name,storage_gb,color,sale_price').eq('code', want.toUpperCase()).maybeSingle()); return d && { id: d.variant_id, code: d.code, name: fullName(d) + ' cũ', price: d.sale_price } }
  if (/^[0-9a-f-]{36}$/i.test(want)) { const v = await q<any>(db.from('v_variants').select('variant_id,product_name,storage_gb,color,sale_price').eq('variant_id', want).maybeSingle()); return v && { id: v.variant_id, code: '', name: fullName(v), price: v.sale_price } }
  return null
})
useSeoMeta({ title: 'Bán máy cũ, đổi máy bù tiền - Thái Vũ Mobile', description: 'Xem giá thu điện thoại, iPad, laptop cũ và gửi yêu cầu bán máy cho Thái Vũ Mobile.' })

const f = reactive({ device: models.value.find(m => m.id === route.query.may)?.name ?? '', battery: '' as string | number, grade: GRADES.includes(String(route.query.loai)) ? String(route.query.loai) : 'A', goal: want ? 'trade' : 'sell', wanted: '', name: '', phone: '', note: '' })
const errors = reactive<Record<string, string>>({}), photos = ref<{ url: string, blob: Blob }[]>([]), photoBusy = ref(false), photoError = ref('')
// sửa ô nào thì bỏ báo lỗi của ô đó
for (const k of ['device', 'battery', 'name', 'phone'] as const) watch(() => f[k], () => { errors[k] = '' })
const sending = ref(false), failed = ref(''), done = ref<{ code: string, missing_photos: number } | null>(null)
const model = computed(() => models.value.find(m => m.name.toLowerCase() === f.device.trim().toLowerCase()))
const range = computed(() => model.value?.prices[f.grade])

async function addPhotos(e: Event) {
  const input = e.target as HTMLInputElement, files = [...input.files ?? []]
  photoError.value = files.length + photos.value.length > 6 ? 'Tối đa 6 ảnh, các ảnh sau không được thêm' : ''
  photoBusy.value = true
  try { for (const x of files.slice(0, 6 - photos.value.length)) { const blob = await shrinkImage(x, 1400, 0.78); photos.value.push({ url: URL.createObjectURL(blob), blob }) } }
  catch (err: any) { photoError.value = err.message }
  finally { photoBusy.value = false; input.value = '' }
}
const drop = (i: number) => { URL.revokeObjectURL(photos.value[i]!.url); photos.value.splice(i, 1) }
onUnmounted(() => photos.value.forEach(p => URL.revokeObjectURL(p.url)))

async function send() {
  failed.value = ''
  const pin = f.battery === '' ? null : Number(f.battery)
  Object.assign(errors, { device: f.device.trim() ? '' : 'Nhập tên máy', battery: pin === null || (Number.isInteger(pin) && pin >= 1 && pin <= 100) ? '' : 'Pin từ 1 đến 100', name: f.name ? '' : 'Nhập họ tên', phone: phoneError(f.phone) })
  if (Object.values(errors).some(Boolean)) { await nextTick(); document.querySelector<HTMLElement>('[aria-invalid=true]')?.focus(); return }
  if (sending.value || photoBusy.value) return
  sending.value = true
  try {
    const trade = f.goal === 'trade', body = new FormData()
    const target = trade ? (wanted.value ? `Muốn đổi lên ${wanted.value.name}${wanted.value.code ? ` (${wanted.value.code})` : ''}` : `Muốn đổi máy${f.wanted ? `: ${f.wanted}` : ''}`) : ''
    body.append('data', JSON.stringify({ variant_id: model.value?.id ?? null, device_description: model.value ? null : f.device, declared_grade: f.grade, declared_battery: pin, wanted_variant_id: trade ? wanted.value?.id ?? null : null,
      customer_name: f.name, customer_phone: f.phone, note: [target, f.note].filter(Boolean).join('. ') }))
    photos.value.forEach((p, i) => body.append('photo', p.blob, `${i + 1}.jpg`))
    done.value = await api('/api/buyback', body)
    scrollTo(0, 0)
  } catch (e: any) { failed.value = e.message } finally { sending.value = false }
}
</script>
<template>
  <div class="sheet form-page"><div class="wrap page">
    <BreadCrumb :items="[['Trang chủ', '/'], ['Bán, đổi máy']]" />
    <div v-if="done" class="box finish" role="status">
      <CircleCheck :size="56" aria-hidden="true" />
      <h1>Đã gửi yêu cầu {{ done.code }}</h1><p>Shop sẽ gọi số {{ f.phone }} để báo giá và hẹn xem máy.</p>
      <p v-if="done.missing_photos">Có {{ done.missing_photos }} ảnh chưa gửi được. Bạn gửi lại qua Zalo khi shop liên hệ nhé.</p>
      <div class="go"><BaseButton to="/">Về trang chủ</BaseButton></div>
    </div>
    <template v-else>
    <section class="hero"><div><h1>Bán máy cũ, đổi máy bù tiền</h1>
      <ol><li v-for="(t, n) in STEPS" :key="t"><b aria-hidden="true">{{ n + 1 }}</b>{{ t }}</li></ol></div>
      <div v-if="heroPhotos.length" class="shots"><img v-for="u in heroPhotos" :key="u" :src="u" alt=""></div></section>
    <form class="duo" novalidate @submit.prevent="send">
      <div class="main">
        <section class="box"><h2>Máy của bạn</h2><div class="fields">
          <TextField v-model="f.device" class="device" label="Tên máy" list="may-thu" placeholder="Gõ để tìm, ví dụ iPhone 13" :error="errors.device" autocomplete="off" maxlength="120" />
          <datalist id="may-thu"><option v-for="m in models" :key="m.id" :value="m.name" /></datalist>
          <TextField v-model="f.battery" class="battery" label="Pin còn (%)" type="number" inputmode="numeric" min="1" max="100" :error="errors.battery" hint="Xem trong Cài đặt, Pin" /></div></section>
        <section class="box"><h2 id="grade">Tình trạng máy</h2><div class="options two" role="radiogroup" aria-labelledby="grade"><OptionCard v-for="g in GRADES" :key="g" v-model="f.grade" name="grade" :value="g" :title="gradeText(g)" :text="GRADE_TEXT[g]" /></div></section>
        <section class="box"><h2>Ảnh máy</h2><p class="muted tip">Chụp mặt trước, mặt sau và chỗ trầy nếu có. Tối đa 6 ảnh.</p>
          <div class="photos">
            <figure v-for="(p, i) in photos" :key="p.url"><img :src="p.url" :alt="`Ảnh ${i + 1}`"><button type="button" :aria-label="`Bỏ ảnh ${i + 1}`" @click="drop(i)"><X :size="18" /></button></figure>
            <label v-if="photos.length < 6" :class="{ wide: !photos.length }"><Camera :size="28" aria-hidden="true" />{{ photoBusy ? 'Đang xử lý...' : photos.length ? 'Thêm ảnh' : 'Chọn ảnh' }}<input type="file" accept="image/*" multiple :disabled="photoBusy" @change="addPhotos"></label>
          </div><p v-if="photoError" class="error photo-error" role="alert">{{ photoError }}</p></section>
        <section class="box"><h2 id="goal">Bạn muốn</h2><div class="options" role="radiogroup" aria-labelledby="goal"><OptionCard v-model="f.goal" name="goal" value="sell" title="Bán lấy tiền" /><OptionCard v-model="f.goal" name="goal" value="trade" title="Đổi lên máy khác" :text="wanted ? wanted.name : ''" /></div>
          <div v-if="f.goal === 'trade' && !wanted" class="fields extra"><TextField v-model.trim="f.wanted" label="Máy muốn đổi lên" placeholder="Ví dụ iPhone 15 Pro" maxlength="120" /></div></section>
        <section class="box"><h2>Liên hệ</h2><div class="fields"><TextField v-model.trim="f.name" label="Họ tên" :error="errors.name" autocomplete="name" maxlength="80" /><TextField v-model.trim="f.phone" label="Số điện thoại" type="tel" inputmode="tel" :error="errors.phone" hint="Shop gọi số này để báo giá" autocomplete="tel" maxlength="16" /></div>
          <div class="fields extra"><TextField v-model.trim="f.note" label="Ghi chú" placeholder="Đã thay pin, thay màn hình..." maxlength="300" /></div></section>
      </div>
      <aside class="box side">
        <h2>Giá thu dự kiến</h2>
        <div class="price-box" aria-live="polite">
          <template v-if="range"><p>{{ model!.name }}, {{ gradeText(f.grade) }}</p><p class="range">{{ money(range[0]) }}<br>đến {{ money(range[1]) }}</p>
            <p v-if="f.goal === 'trade' && wanted">Đổi lên {{ wanted.name }}, bù khoảng <b>{{ money(Math.max(0, wanted.price - range[1])) }}</b> đến <b>{{ money(Math.max(0, wanted.price - range[0])) }}</b>.</p></template>
          <p v-else class="ask">{{ f.device ? 'Shop sẽ báo giá sau khi xem thông tin và ảnh máy.' : 'Nhập tên máy để xem khoảng giá.' }}</p>
        </div>
        <p class="small">Giá chốt khi shop xem máy trực tiếp. Nhớ thoát iCloud hoặc tài khoản Google trước khi mang máy đến.</p>
        <p v-if="failed" class="error" role="alert">{{ failed }}<template v-if="hotline">. Hoặc gọi {{ hotline }}.</template></p>
        <BaseButton type="submit" large block :disabled="sending || photoBusy">{{ sending ? 'Đang gửi...' : 'Gửi yêu cầu' }}</BaseButton>
      </aside>
    </form>
    </template>
  </div></div>
</template>
<style scoped>
.hero { display: flex; align-items: center; justify-content: space-between; gap: 24px; margin-bottom: 14px; padding: 24px 28px; border-radius: 16px; background: linear-gradient(120deg, var(--brand), var(--brand-dark)); color: var(--on-brand); }
.hero h1 { margin-bottom: 16px; font-size: clamp(24px, 3.2vw, 36px); }
ol { display: grid; gap: 10px; margin: 0; padding: 0; list-style: none; } li { display: flex; align-items: center; gap: 10px; font-weight: 500; }
li b { flex: none; display: grid; place-items: center; width: 28px; height: 28px; border-radius: 50%; background: var(--accent); color: var(--on-accent); font-size: 15px; }
.shots { flex: none; display: flex; gap: 12px; } .shots img { width: 132px; height: 164px; padding: 8px; border-radius: 16px; background: #fff; object-fit: contain; }
.shots img:nth-child(2) { translate: 0 12px; }
.fields .battery { flex: 0 1 200px; } .fields .device { flex: 3 1 280px; }
.two { grid-template-columns: repeat(auto-fit, minmax(min(100%, 240px), 1fr)); }
.tip { margin: -8px 0 14px; font-size: 15px; } .extra { margin-top: 14px; } .photo-error { margin-top: 12px; }
.photos { display: grid; grid-template-columns: repeat(auto-fill, minmax(104px, 1fr)); gap: 10px; }
.photos label { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px; aspect-ratio: 1; border: 2px dashed var(--field); border-radius: 14px; font-weight: 600; cursor: pointer; }
.photos .wide { grid-column: 1 / -1; aspect-ratio: auto; min-height: 120px; }
.photos label:hover, .photos label:focus-within { border-color: var(--brand); color: var(--brand); }
.photos input { position: absolute; width: 1px; height: 1px; opacity: 0; }
figure { position: relative; margin: 0; } figure img { width: 100%; aspect-ratio: 1; object-fit: cover; border-radius: 14px; }
figure button { position: absolute; top: 4px; right: 4px; display: grid; place-items: center; width: 36px; height: 36px; border: 0; border-radius: 50%; background: #fff; }
.price-box { padding: 14px 16px; border-radius: 12px; background: var(--brand-soft); }
.range { margin: 4px 0; font: 800 24px/1.35 var(--display); letter-spacing: -.02em; color: var(--brand); }
.small { margin: 14px 0; font-size: 14px; color: var(--muted); } aside .error { margin-bottom: 14px; }
@media (max-width: 860px) { .shots { display: none; } }
@media (max-width: 760px) { .hero { padding: 18px 16px; } .fields .battery { flex-basis: 100%; } }
</style>
