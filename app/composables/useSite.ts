type Site = { categories: Category[], contact: any, stores: any[] }
async function fetchSite(): Promise<Site> {
  const db = useDb()
  const [categories, contact, stores] = await Promise.all([
    q<Category[]>(db.from('categories').select('id,name,slug,parent_id').eq('is_active', true).order('sort_order')),
    q<any>(db.from('settings').select('value').eq('key', 'contact_info').maybeSingle()),
    q<any[]>(db.from('stores').select('id,name,address,phone,opening_hours,map_url').eq('is_active', true).order('created_at'))
  ])
  return { categories, contact: contact?.value ?? {}, stores }
}
const OPTIONS = { dedupe: 'defer' as const, default: (): Site => ({ categories: [], contact: {}, stores: [] }), getCachedData: (k: string, app: any) => app.payload.data[k] }

/** Dữ liệu dùng ở mọi trang: danh mục, liên hệ, cửa hàng. Chỉ tải một lần. Trang cần danh mục để truy vấn thì `await ready`. */
export function useSite() {
  const ready = useAsyncData<Site>('site', fetchSite, OPTIONS)
  const data = ready.data as Ref<Site>
  const categoryName = (id: string) => data.value.categories.find(c => c.id === id)?.name ?? ''
  const accessoryIds = computed(() => categoryIds(data.value.categories, ACCESSORY_SLUG))
  /** Danh mục nhỏ nhất của máy (iPhone, iPad, MacBook...) hoặc của phụ kiện */
  const leaves = (accessory: boolean) => {
    const all = data.value.categories, order = (c: Category) => all.findIndex(x => x.id === (c.parent_id ?? c.id))
    return all.filter(c => accessoryIds.value.includes(c.id) === accessory && c.slug !== ACCESSORY_SLUG && !all.some(x => x.parent_id === c.id)).sort((a, b) => order(a) - order(b))
  }
  const hotline = computed<string>(() => data.value.contact.hotline || data.value.stores[0]?.phone || '')
  const tel = computed(() => `tel:${hotline.value.replace(/[^\d+]/g, '')}`)
  // Zalo điền số điện thoại hay link đều được; chỉ nhận link https để không chèn được link lạ
  const zalo = computed(() => { const z = String(data.value.contact.zalo ?? ''), n = z.replace(/\D/g, ''); return /^https:\/\//i.test(z) ? z : n.length >= 9 ? `https://zalo.me/${n}` : '' })
  const facebook = computed(() => { const f = String(data.value.contact.facebook ?? ''); return /^https:\/\//i.test(f) ? f : '' })
  return { ready, site: data, categoryName, accessoryIds, leaves, hotline, tel, zalo, facebook }
}
