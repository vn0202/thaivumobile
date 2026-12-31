# thaivumobile

Web bán và thu mua điện thoại, máy tính, iPad cũ và mới.

- Thiết kế và cách dùng database: [docs/database.md](docs/database.md)
- Kiểm thử database trên máy có Postgres 15+: `./tests/run.sh`

## Chạy trang web

Cần Node 22+.

```bash
cp .env.example .env
npm install
npm run dev
```

Trang quản trị ở `/admin`. Tài khoản tạo trong Supabase (Authentication → Users), rồi cấp quyền `admin` hoặc `staff`:

- Người đầu tiên: `UPDATE public.profiles SET role = 'admin' WHERE email = '...';` trong SQL Editor.
- Những người sau: vào **Cài đặt → Nhân viên**.

Trang quản trị chạy trên trình duyệt bằng phiên của nhân viên; database kiểm tra quyền ở từng thao tác.

## Trang bán hàng

- Đổi màu thương hiệu: sửa `--brand` và `--accent` trong `app/assets/brand.css`, cả trang bán hàng và trang quản trị đổi theo.
- Component: nút, ô nhập, bộ lọc ở `app/components/base`; thẻ sản phẩm, đầu trang, giỏ hàng ở `app/components/shop`.
- Khách đọc hàng hóa bằng khóa publishable. Đặt hàng, mã giảm giá, thu mua và tra cứu đi qua `server/api`, cần khóa bí mật `NUXT_SUPABASE_SERVICE_KEY` (Supabase → Project Settings → API Keys → Secret keys). Chỉ đặt khóa này trong `.env` trên máy hoặc biến môi trường của nơi chạy web, không đưa vào mã nguồn hay biến có chữ `PUBLIC`.
- Báo đơn qua Telegram: điền `NUXT_TELEGRAM_BOT_TOKEN` (khóa lấy từ @BotFather), rồi vào `/admin/settings` chọn nơi nhận.
- Giới hạn số lần gửi đếm trong bộ nhớ của từng máy chủ.

## Hàng mẫu để thử

`supabase/demo/add.sql` thêm 10 sản phẩm có ảnh (ảnh ở `public/demo`), `supabase/demo/remove.sql` xóa sạch cùng các đơn thử trên hàng mẫu. Xóa trước khi mở bán.
