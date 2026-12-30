<script setup lang="ts">
const db = useDb(), code = String(useRoute().params.code).toUpperCase(), cart = useCart(), { ready, site, categoryName } = useSite()
await ready
const { data, error } = await useAsyncData(`device-${code}`, async () => {
  const d = await q<any>(db.from('v_used_devices').select('*').eq('code', code).maybeSingle())
  if (!d) return null
  const [photos, similar] = await Promise.all([
    q<any[]>(db.from('device_images').select('image_url').eq('device_id', d.device_id).order('sort_order')),
    q<any[]>(db.from('v_used_devices').select(USED_COLS).eq('status', 'available').neq('device_id', d.device_id)
      .gte('sale_price', Math.round(d.sale_price * 0.7)).lte('sale_price', Math.round(d.sale_price * 1.3)).order('created_at', { ascending: false }).limit(4))
  ])
  return { d, photos: photos.map(p => p.image_url as string), similar: (await withPhotos(db, similar)).map(x => usedCard(x, categoryName(x.category_id))) }
})
if (error.value) throw createError({ statusCode: 503, message: 'Chưa tải được máy này', fatal: true })
if (!data.value) throw createError({ statusCode: 404, message: 'Không tìm thấy máy này', fatal: true })

const d = computed(() => data.value!.d), name = computed(() => fullName(d.value))
const category = computed(() => categoryName(d.value.category_id)), dm = computed(() => site.value.categories.find(c => c.id === d.value.category_id)?.slug)
const images = computed(() => data.value!.photos.length ? data.value!.photos : [d.value.thumbnail_url].filter(Boolean))
const buy = () => { if (cart.add('device', d.value.device_id)) navigateTo('/dat-hang') }
const facts = computed(() => [['Độ mới', gradeText(d.value.grade)], ['Pin', d.value.battery_percent && d.value.battery_percent + '%'], ['Bảo hành', d.value.warranty_months ? d.value.warranty_months + ' tháng' : 'Không']].filter(f => f[1]))
useSeoMeta({
  title: () => `${name.value} cũ ${gradeText(d.value.grade)} - Thái Vũ Mobile`,
  description: () => `${name.value} cũ, ${gradeText(d.value.grade)}${d.value.battery_percent ? `, pin ${d.value.battery_percent}%` : ''}, giá ${money(d.value.sale_price)}, bảo hành ${d.value.warranty_months} tháng.`,
  ogImage: () => images.value[0]
})
</script>
<template>
  <div class="wrap page detail-page">
    <BreadCrumb :items="[['Máy cũ', '/may-cu'], [category, `/may-cu?dm=${dm}`], [d.product_name]]" />
    <div class="detail">
      <PhotoGallery :images="images" :name="name" :kind="deviceKind(d.product_name, category)" v-bind="tint(d.color, d.slug)" />
      <div>
        <h1>{{ name }}</h1>
        <p class="sub">{{ ['Máy cũ', `mã ${d.code}`, d.ram_gb && `RAM ${d.ram_gb}GB`, d.region && `bản ${d.region}`, d.network === 'locked' && 'máy khóa mạng'].filter(Boolean).join(', ') }}</p>
        <PriceTag large :price="d.sale_price" :list-price="d.list_price"><span v-if="d.promotion_name" class="sale">Sale đến {{ dateOnly(d.promotion_ends_at).slice(0, 5) }}</span></PriceTag>
        <dl class="facts"><div v-for="[t, v] in facts" :key="t"><dt>{{ t }}</dt><dd>{{ v }}</dd></div></dl>
        <template v-if="d.status === 'available'">
          <div class="actions"><BaseButton large @click="buy">Đặt mua máy này</BaseButton><BaseButton large kind="accent" :to="`/ban-may?doi=${d.code}`">Đổi máy cũ, bù tiền</BaseButton></div>
          <p class="hint">Chỉ có đúng một chiếc này. Đặt xong, shop giữ máy cho bạn và gọi xác nhận.</p>
        </template>
        <div v-else class="gone"><p><b>{{ d.status === 'sold' ? 'Máy này đã bán' : 'Máy này đang có người giữ' }}</b></p><BaseButton :to="`/tim-kiem?q=${encodeURIComponent(d.product_name)}`">Xem máy tương tự</BaseButton></div>
        <DeviceSpecs :device="d" class="specs" />
      </div>
    </div>
    <ProductSection v-if="data!.similar.length" title="Máy cùng tầm giá" :items="data!.similar" class="more" />
  </div>
</template>
