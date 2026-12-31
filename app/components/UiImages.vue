<script setup lang="ts">
import { ArrowLeft, ImagePlus, Trash2 } from 'lucide-vue-next'
// Danh sách link ảnh; ảnh đầu tiên là ảnh đại diện
const model = defineModel<string[]>({ required: true })
// colors: các màu của sản phẩm; có thì hiện ô chọn màu dưới mỗi ảnh, lưu vào colorOf theo link ảnh
const props = defineProps<{ folder: string, colors?: string[] }>()
const colorOf = defineModel<Record<string, string>>('colorOf', { default: () => ({}) })
const { busy, run } = useBusy()
const db = useDb()
async function add(e: Event) {
  const input = e.target as HTMLInputElement
  const files = [...input.files ?? []]
  await run(async () => {
    for (const f of files) {
      const path = await uploadImage('products', props.folder, f)
      model.value = [...model.value, db.storage.from('products').getPublicUrl(path).data.publicUrl]
    }
  })
  input.value = ''
}
const first = (i: number) => { model.value = [model.value[i]!, ...model.value.filter((_, j) => j !== i)] }
</script>
<template>
  <div class="images">
    <figure v-for="(u, i) in model" :key="u">
      <img :src="u" alt="">
      <div>
        <button v-if="i" type="button" class="btn icon" title="Đưa lên đầu" aria-label="Đưa ảnh lên đầu" @click="first(i)"><ArrowLeft /></button>
        <button type="button" class="btn icon" title="Bỏ ảnh" aria-label="Bỏ ảnh" @click="model = model.filter((_, j) => j !== i)"><Trash2 /></button>
      </div>
      <select v-if="colors?.length" :value="colorOf[u] ?? ''" :aria-label="`Màu của ảnh ${i + 1}`" @change="colorOf = { ...colorOf, [u]: ($event.target as HTMLSelectElement).value }">
        <option value="">Mọi màu</option><option v-for="c in [...new Set([...colors, ...(colorOf[u] ? [colorOf[u]!] : [])])]" :key="c" :value="c">{{ c }}</option></select>
    </figure>
    <label :class="{ busy }"><ImagePlus /><span>{{ busy ? 'Đang tải...' : 'Thêm ảnh' }}</span>
      <input type="file" accept="image/*" multiple :disabled="busy" @change="add"></label>
  </div>
</template>
<style scoped>
.images { display: grid; grid-template-columns: repeat(auto-fill, minmax(104px, 1fr)); gap: 8px; }
figure { position: relative; margin: 0; }
img { display: block; width: 100%; aspect-ratio: 1; object-fit: cover; border-radius: 8px; border: 1px solid var(--line); }
select { min-height: 34px; margin-top: 4px; padding: 4px 6px; font-size: 13px; }
figure div { position: absolute; right: 4px; top: 4px; display: flex; gap: 4px; }
figure .btn { background: #fff; }
label { aspect-ratio: 1; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 4px; border: 1px dashed #9fadbc; border-radius: 8px; color: var(--muted); font-size: 13px; cursor: pointer; }
label:hover, label:focus-within { border-color: var(--brand); color: var(--brand); }
label input { position: absolute; opacity: 0; width: 1px; height: 1px; }
</style>
