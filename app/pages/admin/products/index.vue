<script setup lang="ts">
const db = useDb(), cats = ref<any[]>([])
onMounted(async () => { cats.value = (await db.from('categories').select('id,name,parent_id').order('sort_order')).data ?? [] })
const list = useList({ term: '', category: '' }, (f, from, to) => {
  let r = db.from('products').select('id,name,tracking,is_active,thumbnail_url,brand:brands(name),category:categories(name),product_variants(id,price)', { count: 'exact' }).order('created_at', { ascending: false }).range(from, to)
  if (cleanTerm(f.term)) r = r.ilike('name', `%${cleanTerm(f.term)}%`)
  if (f.category) r = r.in('category_id', [f.category, ...cats.value.filter(c => c.parent_id === f.category).map(c => c.id)])
  return r
})
const price = (p: any) => { const x = p.product_variants.map((v: any) => v.price); return !x.length ? '–' : Math.min(...x) === Math.max(...x) ? money(x[0]) : `${money(Math.min(...x))} – ${money(Math.max(...x))}` }
</script>
<template>
  <div class="head"><h1>Sản phẩm</h1><NuxtLink class="btn primary" to="/admin/products/new">Thêm sản phẩm</NuxtLink></div>
  <div class="row"><input v-model="list.f.term" class="grow" type="search" placeholder="Tìm tên sản phẩm" aria-label="Tìm sản phẩm"><select v-model="list.f.category" style="width: 180px" aria-label="Danh mục"><option value="">Mọi danh mục</option><option v-for="c in cats" :key="c.id" :value="c.id">{{ c.parent_id ? '– ' : '' }}{{ c.name }}</option></select></div>
  <div class="table-wrap cards"><table><thead><tr><th>Sản phẩm</th><th>Danh mục</th><th class="num">Phiên bản</th><th class="num">Giá hàng mới</th><th>Hiển thị</th><th /></tr></thead>
    <tbody><tr v-for="p in list.rows" :key="p.id" class="link" @click="navigateTo(`/admin/products/${p.id}`)"><td><div class="row" style="flex-wrap: nowrap"><img v-if="p.thumbnail_url" :src="p.thumbnail_url" alt="" class="thumb"><div v-else class="thumb" /><div><NuxtLink :to="`/admin/products/${p.id}`" class="strong" @click.stop>{{ p.name }}</NuxtLink><div class="small muted">{{ p.brand?.name }}</div></div></div></td>
      <td>{{ p.category?.name }}</td><td class="num">{{ p.product_variants.length }}</td><td class="num">{{ price(p) }}</td><td><span class="tag" :class="p.is_active ? 'green' : ''">{{ p.is_active ? 'Đang hiện' : 'Đang ẩn' }}</span></td><td class="num"><NuxtLink :to="`/admin/products/${p.id}`" class="btn sm" :aria-label="`Sửa ${p.name}`" @click.stop>Sửa</NuxtLink></td></tr></tbody></table>
    <p v-if="!list.rows.length" class="empty">{{ list.loading ? 'Đang tải...' : 'Chưa có sản phẩm nào' }}</p></div>
  <UiPager :list="list" />
</template>
