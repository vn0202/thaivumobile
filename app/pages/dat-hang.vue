<script setup lang="ts">
import type { OrderLine } from '~/components/shop/OrderSummary.vue'
const db = useDb(), cart = useCart(), { site, categoryName, hotline } = useSite()
useHead({ title: 'Đặt hàng - Thái Vũ Mobile', meta: [{ name: 'robots', content: 'noindex' }] })
type Done = { code: string, total: number, hold_expires_at: string | null, phone: string }

const lines = ref<OrderLine[]>([]), loading = ref(true), loadError = ref(''), done = ref<Done | null>(null)
const f = reactive({ name: '', phone: '', way: 'pickup', store: '', address: '', pay: 'cash', note: '' }), errors = reactive<Record<string, string>>({})
const failed = ref(''), sending = ref(false)
let token = '', seq = 0
watch(() => f.phone, () => { token = '' })
// sửa ô nào thì bỏ báo lỗi của ô đó
for (const k of ['name', 'phone', 'address'] as const) watch(() => f[k], () => { errors[k] = '' })

/** Lấy tên, giá, tồn kho mới nhất cho các món trong giỏ */
async function refresh() {
  const my = ++seq, want = cart.lines.value
  loadError.value = ''
  try {
    const ids = (t: string) => want.filter(l => l.type === t).map(l => l.id)
    const [devices, variants] = await Promise.all([
      ids('device').length ? q<any[]>(db.from('v_used_devices').select(USED_COLS).in('device_id', ids('device'))).then(r => withPhotos(db, r)) : [],
      ids('variant').length ? q<any[]>(db.from('v_variants').select(NEW_COLS).in('variant_id', ids('variant'))) : []
    ])
    if (my !== seq) return
    lines.value = want.flatMap((l): OrderLine[] => {
      if (l.type === 'device') {
        const d = devices.find(x => x.device_id === l.id)
        if (!d) return []
        const c = usedCard(d, categoryName(d.category_id))
        return [{ ...l, ...c, listPrice: c.listPrice, sub: `Máy cũ ${gradeText(d.grade)}, ${d.code}`, max: 1, problem: d.status === 'available' ? '' : 'Máy này vừa có người đặt' }]
      }
      const v = variants.find(x => x.variant_id === l.id)
      if (!v) return []
      const max = Math.min(10, v.available_qty)
      return [{ ...l, name: fullName(v), sub: v.tracking === 'quantity' ? 'Phụ kiện mới' : 'Máy mới', href: `/san-pham/${v.slug}`, image: v.thumbnail_url, kind: deviceKind(v.product_name, categoryName(v.category_id)), ...tint(v.color, v.slug),
        price: v.sale_price, listPrice: v.list_price, max, problem: max < 1 ? 'Đang hết hàng' : l.qty > max ? `Chỉ còn ${max}` : '' }]
    })
    // món shop đã gỡ khỏi web
    for (const l of want) if (!lines.value.some(x => x.id === l.id)) cart.remove(l.id)
  } catch (e: any) { if (my === seq) loadError.value = e.message }
  finally { if (my === seq) loading.value = false }
}
const subtotal = computed(() => lines.value.reduce((n, l) => n + l.price * l.qty, 0))
const problem = computed(() => lines.value.some(l => l.problem))
onMounted(() => { cart.load(); f.store = site.value.stores[0]?.id ?? ''; refresh() })
watch(cart.lines, () => { if (!done.value) refresh() })

const voucher = reactive({ code: '', discount: 0, error: '', busy: false })
async function applyVoucher(code: string) {
  Object.assign(voucher, { code: '', discount: 0, error: '' })
  if (!code) return
  if (phoneError(f.phone)) { voucher.error = 'Nhập số điện thoại trước để kiểm tra mã'; return }
  voucher.busy = true
  try { const r = await api<{ discount: number }>('/api/voucher', { code, phone: f.phone, subtotal: subtotal.value }); Object.assign(voucher, { code: code.toUpperCase(), discount: r.discount }) }
  catch (e: any) { voucher.error = e.message } finally { voucher.busy = false }
}
// đổi giỏ hoặc số điện thoại thì mức giảm có thể khác: tính lại
watch([subtotal, () => f.phone], () => { if (voucher.code && !phoneError(f.phone)) applyVoucher(voucher.code) })

const ways = computed(() => [['pickup', 'Đến shop lấy', ''], ['delivery', 'Giao tận nơi', 'Shop báo phí giao khi gọi xác nhận']] as const)
const pays = computed(() => [f.way === 'pickup' ? ['cash', 'Tiền mặt', 'Trả tại shop'] : ['cod', 'Trả khi nhận hàng', ''], ['bank_transfer', 'Chuyển khoản', 'Shop gửi số tài khoản khi gọi xác nhận']] as const)
watch(() => f.way, (w) => { if (f.pay !== 'bank_transfer') f.pay = w === 'pickup' ? 'cash' : 'cod' })

async function send() {
  failed.value = ''
  Object.assign(errors, { name: f.name ? '' : 'Nhập họ tên', phone: phoneError(f.phone), address: f.way === 'delivery' && f.address.length < 8 ? 'Nhập đủ số nhà, đường, phường, tỉnh' : '' })
  if (Object.values(errors).some(Boolean)) { await nextTick(); document.querySelector<HTMLElement>('[aria-invalid=true]')?.focus(); return }
  if (sending.value) return
  sending.value = true
  token ||= crypto.randomUUID() // gửi lại do mạng chậm vẫn chỉ ra một đơn
  try {
    const r = await api<Omit<Done, 'phone'>>('/api/orders', {
      client_token: token, customer_name: f.name, customer_phone: f.phone, fulfillment: f.way, store_id: f.way === 'pickup' ? f.store || null : null, shipping_address: f.way === 'delivery' ? f.address : null,
      payment_method: f.pay, note: f.note, voucher_code: voucher.code, items: lines.value.map(l => l.type === 'device' ? { device_id: l.id } : { variant_id: l.id, quantity: l.qty })
    })
    done.value = { ...r, phone: f.phone }
    cart.clear(); scrollTo(0, 0)
  } catch (e: any) { failed.value = e.message; refresh() }
  finally { sending.value = false }
}
</script>
<template>
  <div class="wrap page">
    <div v-if="done" class="done" role="status">
      <h1>Đã đặt xong</h1>
      <p class="lead">Mã đơn <b>{{ done.code }}</b>, tổng {{ money(done.total) }}. Shop sẽ gọi số {{ done.phone }} để xác nhận.</p>
      <p v-if="done.hold_expires_at">Hàng được giữ cho bạn đến {{ dateTime(done.hold_expires_at) }}.</p>
      <p>Xem lại đơn bằng mã đơn và số điện thoại ở mục <NuxtLink to="/tra-cuu">Tra cứu</NuxtLink>.</p>
      <BaseButton to="/">Về trang chủ</BaseButton>
    </div>
    <template v-else>
      <h1>Đặt hàng</h1>
      <p v-if="loading" class="empty muted">Đang xem giỏ hàng...</p>
      <div v-else-if="loadError" class="empty"><p class="error" role="alert">{{ loadError }}</p><BaseButton @click="refresh">Tải lại</BaseButton></div>
      <div v-else-if="!lines.length" class="empty"><p>Giỏ hàng đang trống.</p><BaseButton to="/may-cu">Xem máy đang bán</BaseButton></div>
      <div v-else class="split">
        <form id="order" class="stack main" novalidate @submit.prevent="send">
          <section class="group"><h3>Người mua</h3><div class="fields">
            <TextField v-model.trim="f.name" label="Họ tên" :error="errors.name" autocomplete="name" maxlength="80" />
            <TextField v-model.trim="f.phone" label="Số điện thoại" type="tel" inputmode="tel" :error="errors.phone" hint="Shop gọi số này để xác nhận" autocomplete="tel" maxlength="16" /></div></section>
          <section class="group"><h3 id="way">Nhận hàng</h3><div class="options" role="radiogroup" aria-labelledby="way"><OptionCard v-for="[v, t, s] in ways" :key="v" v-model="f.way" name="way" :value="v" :title="t" :text="s" /></div>
            <div v-if="f.way === 'delivery'" class="fields extra"><TextField v-model.trim="f.address" label="Địa chỉ giao" placeholder="Số nhà, đường, phường, tỉnh" :error="errors.address" autocomplete="street-address" maxlength="250" /></div>
            <div v-else-if="site.stores.length > 1" class="options extra" role="radiogroup" aria-label="Chọn cửa hàng"><OptionCard v-for="s in site.stores" :key="s.id" v-model="f.store" name="store" :value="s.id" :title="s.name" :text="s.address" /></div>
            <p v-else-if="site.stores[0]" class="extra muted">{{ site.stores[0].address }}<template v-if="site.stores[0].opening_hours">, mở cửa {{ site.stores[0].opening_hours }}</template></p></section>
          <section class="group"><h3 id="pay">Thanh toán</h3><div class="options" role="radiogroup" aria-labelledby="pay"><OptionCard v-for="[v, t, s] in pays" :key="v" v-model="f.pay" name="pay" :value="v" :title="t" :text="s" /></div></section>
          <TextField v-model.trim="f.note" label="Ghi chú" placeholder="Giờ tiện nghe máy..." maxlength="500" class="note" />
        </form>
        <OrderSummary class="side" :lines="lines" :discount="voucher.discount" :voucher="voucher.code" :voucher-error="voucher.error" :voucher-busy="voucher.busy" @qty="cart.setQty" @remove="cart.remove" @apply="applyVoucher">
          <p v-if="failed" class="error" role="alert">{{ failed }}<template v-if="hotline">. Cần gấp, gọi {{ hotline }}.</template></p>
          <BaseButton type="submit" form="order" large block :disabled="sending || problem">{{ sending ? 'Đang gửi...' : 'Đặt hàng' }}</BaseButton>
          <p class="hint">{{ problem ? 'Bỏ hoặc sửa món báo đỏ để đặt hàng.' : 'Chưa cần trả tiền ngay. Shop giữ hàng và gọi xác nhận.' }}</p>
        </OrderSummary>
      </div>
    </template>
  </div>
</template>
<style scoped>
h1 { margin-bottom: 28px; }
.main { flex: 999 1 520px; } .side { flex: 1 1 340px; }
.extra { margin-top: 16px; }
.main .note { flex: none; }
.error { margin-bottom: 14px; }
.hint { margin-top: 12px; font-size: 14px; color: var(--muted); }
.empty { display: flex; flex-direction: column; align-items: flex-start; gap: 16px; }
.done { max-width: 640px; margin: 24px auto; padding: clamp(28px, 6vw, 56px); border-radius: 28px; background: var(--accent); color: var(--on-accent); }
.done h1 { margin-bottom: 16px; } .done p { margin-bottom: 10px; } .done a:not(.base-btn) { color: inherit; font-weight: 600; } .lead { font-size: 18px; } .done .base-btn { margin-top: 14px; }
</style>
