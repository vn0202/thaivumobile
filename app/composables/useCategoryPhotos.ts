/** Ảnh đại diện từng danh mục, lấy từ sản phẩm mới nhất có ảnh của danh mục đó */
export function useCategoryPhotos() {
  const { site } = useSite(), db = useDb()
  const ready = useAsyncData('category-photos', async () => {
    const rows = await q<any[]>(db.from('products').select('category_id,thumbnail_url').eq('is_active', true).not('thumbnail_url', 'is', null).order('created_at', { ascending: false }).order('name').limit(200))
    return Object.fromEntries([...rows].reverse().map(p => [p.category_id, p.thumbnail_url])) as Record<string, string>
  }, { dedupe: 'defer', default: () => ({} as Record<string, string>), getCachedData: (k, app) => app.payload.data[k] })
  const photo = (slug: string) => categoryIds(site.value.categories, slug).map(id => ready.data.value[id]).find(Boolean)
  return { ready, photo }
}
