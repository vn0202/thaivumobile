# Database

## Cài lên Supabase

Dùng một dự án Supabase **mới, trống**. Trong SQL Editor, chạy lần lượt từng file, mỗi file một lần:

1. `supabase/migrations/0001_tables.sql`: 30 bảng
2. `supabase/migrations/0002_functions.sql`: hàm nghiệp vụ, trigger, view
3. `supabase/migrations/0003_security.sql`: phân quyền, kho ảnh
4. `supabase/migrations/0004_cron.sql`: tự hủy đơn quá hạn, 5 phút một lần
5. `supabase/migrations/0005_staff_counter.sql`: việc tại quầy (phiếu thu mua, ảnh, xem trước mã giảm giá)
6. `supabase/seed.sql`: danh mục, thương hiệu, cấu hình ban đầu

Tạo tài khoản admin đầu tiên: thêm user trong phần Authentication, rồi chạy

```sql
UPDATE public.profiles SET role = 'admin' WHERE email = 'email-cua-ban@example.com';
```

Sau đó tắt cho phép đăng ký tài khoản mới.

## Mô hình

`products` (mẫu máy) → `product_variants` (dung lượng, màu) → `devices` (từng máy).
`products.tracking`: `serial` = quản lý từng máy; `quantity` = phụ kiện, chỉ đếm `stock`.

Giá vốn của máy là tổng `device_costs`. IMEI nằm ở `device_private`. Không đưa hai loại dữ liệu này vào `devices`, vì khách đọc được bảng đó.

## Hàm

| Ai gọi | Hàm |
|---|---|
| Server, bằng `service_role` (sau khi chống spam) | `place_order`, `check_voucher`, `submit_buyback`, `track_order`, `lookup_warranty`, `expire_orders` |
| Nhân viên, bằng phiên đăng nhập | `receive_device`, `adjust_stock`, `staff_create_order`, `confirm_order`, `ship_order`, `complete_order`, `cancel_order`, `return_items`, `swap_order_device`, `add_payment`, `complete_buyback`, `staff_create_buyback`, `staff_check_voucher` |
| Chỉ admin | `receive_stock`; `receive_device` có `cost_price` hoặc `supplier_id` |

Server phải gọi các hàm nhân viên bằng **phiên của nhân viên**, không dùng `service_role`: hàm kiểm tra quyền và nhật ký ghi tên theo phiên này.
`service_role` bỏ qua phân quyền, nên không dùng nó để ghi thẳng vào bảng và không bao giờ để lộ ra trình duyệt.

## View

- Trang khách: `v_variants` (giá sau sale, còn hàng), `v_used_devices` (từng máy cũ)
- Nhân viên: `v_order_balance` (đã thu, còn thiếu)
- Admin: `v_device_margin` (vốn, lãi dự kiến, `below_cost`), `v_order_profit` (lãi từng đơn)

## Quy tắc

- Trạng thái đơn: `pending → confirmed → shipping → completed`, hoặc `cancelled`, `returned`. Nhận tại shop thì bỏ qua `shipping`.
- Giữ hàng 2 giờ khi chờ xác nhận, 24 giờ sau khi xác nhận; đã thu tiền thì giữ không thời hạn. Chỉnh trong `settings.order_rules`.
- Nhiều sale cùng lúc: lấy mức giảm lớn nhất, không cộng dồn. Mỗi đơn một voucher, trừ sau sale.
- Máy cũ chỉ lên bán được khi có loại, giá và `account_cleared` (đã thoát iCloud / Google).
- Máy bị trả, hoặc đơn hủy khi đang giao: máy về `inspecting`, phải kiểm tra lại mới bán tiếp.
- Nhân viên không xem được giá vốn, nhưng vẫn thấy giá chốt thu mua vì họ là người chốt với khách.
- Ảnh khách gửi khi thu mua nằm ở bucket riêng tư `buyback`; server tải lên và ghi vào `buyback_images`.
