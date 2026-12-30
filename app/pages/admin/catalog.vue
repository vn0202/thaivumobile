<script setup lang="ts">
const db = useDb(), { busy, run } = useBusy()
const cats = ref<any[]>([]), brands = ref<any[]>([]), f = ref<any>(null)
async function load() { [cats.value, brands.value] = await Promise.all([q(db.from('categories').select('id,name,slug,parent_id,sort_order,is_active,show_on_homepage').order('sort_order')), q(db.from('brands').select('id,name,slug,sort_order').order('sort_order'))]) }
onMounted(() => run(load))
const tree = computed(() => cats.value.filter(c => !c.parent_id).map(c => ({ ...c, kids: cats.value.filter(x => x.parent_id === c.id) })))
const edit = (table: string, x: any = {}) => { f.value = { table, row: table === 'categories' ? { name: '', slug: '', parent_id: null, sort_order: 0, is_active: true, show_on_homepage: false, ...x } : { name: '', slug: '', sort_order: 0, ...x } }; delete f.value.row.kids }
const save = () => run(async () => {
  const { id, ...row } = f.value.row
  row.slug = slugify(row.slug || row.name); row.sort_order ||= 0
  await q(id ? db.from(f.value.table).update(row).eq('id', id) : db.from(f.value.table).insert(row))
  f.value = null; await load()
}, 'Đã lưu')
const remove = () => { if (confirm(`Xóa "${f.value.row.name}"?`)) run(async () => { await q(db.from(f.value.table).delete().eq('id', f.value.row.id)); f.value = null; await load() }, 'Đã xóa') }
</script>
<template>
  <h1>Danh mục, hãng</h1>
  <div class="grid">
    <section class="card stack tight"><div class="row between"><h2>Danh mục</h2><button class="btn sm" @click="edit('categories')">Thêm</button></div>
      <template v-for="c in tree" :key="c.id"><div class="row between"><span class="strong">{{ c.name }} <span v-if="!c.is_active" class="tag">Đang ẩn</span></span><button class="btn sm" @click="edit('categories', c)">Sửa</button></div>
        <div v-for="k in c.kids" :key="k.id" class="row between kid"><span>{{ k.name }} <span v-if="!k.is_active" class="tag">Đang ẩn</span></span><button class="btn sm" @click="edit('categories', k)">Sửa</button></div></template></section>
    <section class="card stack tight"><div class="row between"><h2>Hãng</h2><button class="btn sm" @click="edit('brands')">Thêm</button></div><div v-for="b in brands" :key="b.id" class="row between"><span>{{ b.name }}</span><button class="btn sm" @click="edit('brands', b)">Sửa</button></div></section>
  </div>
  <UiModal v-if="f" :title="(f.row.id ? 'Sửa ' : 'Thêm ') + (f.table === 'brands' ? 'hãng' : 'danh mục')" @close="f = null"><form class="stack" @submit.prevent="save">
    <label class="field"><span>Tên *</span><input v-model.trim="f.row.name" required></label>
    <label v-if="f.table === 'categories'" class="field"><span>Nằm trong</span><select v-model="f.row.parent_id" :disabled="tree.find(c => c.id === f.row.id)?.kids.length"><option :value="null">Danh mục chính</option><option v-for="c in tree.filter(c => c.id !== f.row.id)" :key="c.id" :value="c.id">{{ c.name }}</option></select></label>
    <div class="grid"><label class="field"><span>Đường dẫn</span><input v-model.trim="f.row.slug" placeholder="Tự tạo từ tên"></label><label class="field"><span>Thứ tự</span><input v-model.number="f.row.sort_order" type="number"></label></div>
    <template v-if="f.table === 'categories'"><label class="check"><input v-model="f.row.is_active" type="checkbox">Hiện trên web</label><label class="check"><input v-model="f.row.show_on_homepage" type="checkbox">Hiện ở trang chủ</label></template>
    <div class="row between"><button class="btn primary" :disabled="busy">Lưu</button><button v-if="f.row.id" type="button" class="btn danger" :disabled="busy" @click="remove">Xóa</button></div></form></UiModal>
</template>
<style scoped>.kid { padding-left: 16px; }</style>
