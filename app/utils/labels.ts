type Label = { text: string, tone?: 'blue' | 'green' | 'amber' | 'red' | 'gray' }
type Labels = Record<string, Label>

export const ORDER_STATUS: Labels = {
  pending: { text: 'Chờ xác nhận', tone: 'amber' }, confirmed: { text: 'Đã xác nhận', tone: 'blue' },
  shipping: { text: 'Đang giao', tone: 'blue' }, completed: { text: 'Hoàn thành', tone: 'green' },
  cancelled: { text: 'Đã hủy', tone: 'gray' }, returned: { text: 'Đã trả hàng', tone: 'red' }
}
export const DEVICE_STATUS: Labels = {
  inspecting: { text: 'Đang kiểm tra', tone: 'amber' }, available: { text: 'Đang bán', tone: 'green' },
  reserved: { text: 'Giữ cho đơn', tone: 'blue' }, sold: { text: 'Đã bán', tone: 'gray' },
  broken: { text: 'Hỏng', tone: 'red' }, supplier_returned: { text: 'Trả nhà cung cấp', tone: 'gray' }
}
export const BUYBACK_STATUS: Labels = {
  new: { text: 'Mới', tone: 'amber' }, quoted: { text: 'Đã báo giá', tone: 'blue' }, scheduled: { text: 'Hẹn kiểm tra', tone: 'blue' },
  purchased: { text: 'Đã mua', tone: 'green' }, rejected: { text: 'Từ chối', tone: 'red' }, cancelled: { text: 'Khách hủy', tone: 'gray' }
}
export const CLAIM_STATUS: Labels = {
  received: { text: 'Đã nhận máy', tone: 'amber' }, processing: { text: 'Đang xử lý', tone: 'blue' },
  done: { text: 'Đã xong', tone: 'green' }, rejected: { text: 'Từ chối', tone: 'red' }
}
export const CHANNEL: Labels = { web: { text: 'Web' }, store: { text: 'Tại shop' }, zalo: { text: 'Zalo' }, facebook: { text: 'Facebook' }, phone: { text: 'Điện thoại' } }
export const PAY_METHOD: Labels = { cash: { text: 'Tiền mặt' }, bank_transfer: { text: 'Chuyển khoản' }, cod: { text: 'COD' }, card: { text: 'Thẻ' }, trade_in: { text: 'Máy cũ' } }
export const PAY_KIND: Labels = { deposit: { text: 'Đặt cọc' }, payment: { text: 'Thanh toán' }, refund: { text: 'Hoàn tiền' } }
export const CONDITION: Labels = { new: { text: 'Mới', tone: 'blue' }, used: { text: 'Cũ', tone: 'gray' } }
export const ROLE: Labels = { admin: { text: 'Quản trị' }, staff: { text: 'Nhân viên' }, customer: { text: 'Chưa có quyền' } }
export const COST_KIND: Labels = { purchase: { text: 'Giá nhập' }, repair: { text: 'Sửa chữa, linh kiện' }, other: { text: 'Khác' } }
export const GRADES = ['99', 'A', 'B', 'C']
export const gradeText = (g?: string | null) => g ? (g === '99' ? '99%' : 'Loại ' + g) : ''
export const INSPECTION: Record<string, string> = {
  screen: 'Màn hình', camera: 'Camera', face_id: 'Face ID / vân tay', speaker: 'Loa, mic',
  buttons: 'Nút bấm', signal: 'Sóng, Wi-Fi', charging: 'Sạc', replaced: 'Linh kiện đã thay'
}
export const options = (l: Labels) => Object.entries(l).map(([value, x]) => ({ value, text: x.text }))
