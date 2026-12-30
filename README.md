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

Trang quản trị chạy trên trình duyệt bằng phiên của nhân viên; database kiểm tra quyền ở từng thao tác. Không đặt khóa `service_role` vào web.
