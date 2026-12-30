export const emptyDevice = (condition: 'new' | 'used' = 'used') => ({
  variant_id: null, condition, imei: '', imei2: '', serial: '', grade: null, battery_percent: null, price: null, cost_price: null, supplier_id: null,
  region: '', network: 'unlocked', warranty_months: null, warranty_type: null, store_id: null, included_accessories: '', account_cleared: false,
  inspection: {} as Record<string, string>, defect_note: '', private_note: ''
})
const blank = (v: any) => v === '' || v === undefined ? null : v
/** Dữ liệu gửi cho hàm nhập máy: ô trống thành null, bỏ mục kiểm tra trống */
export function devicePayload(m: any) {
  const o: any = Object.fromEntries(Object.entries(m).map(([k, v]) => [k, blank(v)]))
  o.inspection = Object.fromEntries(Object.entries(m.inspection ?? {}).filter(([, v]) => v))
  if (m.condition === 'new') { o.grade = null; o.battery_percent = null }
  return o
}
