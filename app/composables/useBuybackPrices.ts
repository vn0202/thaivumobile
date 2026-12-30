export type BuybackModel = { id: string, name: string, prices: Record<string, [number, number]> }
/** Bảng giá thu của shop, gộp theo từng phiên bản máy */
export const useBuybackPrices = () => useAsyncData('buyback-prices', async () => {
  const db = useDb()
  const rows = await qAll(() => db.from('buyback_prices').select('variant_id,grade,min_price,max_price,v:product_variants(color,ram_gb,storage_gb,p:products(name))').order('id'))
  const by = new Map<string, BuybackModel>()
  for (const r of rows) {
    if (!r.v?.p) continue // sản phẩm đã ẩn
    const m: BuybackModel = by.get(r.variant_id) ?? { id: r.variant_id, name: fullName({ ...r.v, product_name: r.v.p.name }), prices: {} }
    m.prices[r.grade] = [r.min_price, r.max_price]
    by.set(r.variant_id, m)
  }
  return [...by.values()].sort((a, b) => a.name.localeCompare(b.name, 'vi'))
}, { default: () => [] as BuybackModel[] })
