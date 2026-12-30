<script setup lang="ts">
// Chọn phiên bản sản phẩm. tracking: chỉ máy (serial) hoặc chỉ phụ kiện (quantity)
const props = defineProps<{ tracking?: 'serial' | 'quantity', placeholder?: string, required?: boolean }>()
const id = defineModel<string | null>()
const emit = defineEmits<{ pick: [any] }>()
const db = useDb(), label = ref('')
const shape = (v: any) => ({ ...v, label: [v.product.name, variantLabel(v)].filter(Boolean).join(' '), hint: `${v.sku} · ${money(v.price)}` })
const base = () => db.from('product_variants').select('id,sku,color,ram_gb,storage_gb,price,product:products!inner(name,tracking)')
let all: any[] | null = null
// Tải danh sách một lần rồi lọc tại chỗ, để gõ không dấu vẫn tìm được ("op lung" -> "Ốp lưng")
async function search(t: string) {
  all ??= (await qAll(() => {
    const r = base().eq('is_active', true).order('id')
    return props.tracking ? r.eq('product.tracking', props.tracking) : r
  })).map(shape).sort((a, b) => a.label.localeCompare(b.label, 'vi'))
  const words = slugify(t).split('-').filter(Boolean)
  return all.filter(v => { const s = slugify(v.label + ' ' + v.sku); return words.every(w => s.includes(w)) }).slice(0, 30)
}
watch(id, async (v) => { if (!v) label.value = ''; else if (!label.value) { const x = await q(base().eq('id', v).maybeSingle()); if (x) label.value = shape(x).label } }, { immediate: true })
function pick(v: any) { label.value = v.label; id.value = v.id; emit('pick', v) }
</script>
<template><UiPicker :search="search" :placeholder="placeholder ?? 'Tìm: iPhone 13 128 đen'" :picked="id ? label || '...' : null" :required="required" @pick="pick" @clear="id = null" /></template>
