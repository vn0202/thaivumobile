-- DỮ LIỆU BAN ĐẦU: cấu hình, danh mục, thương hiệu. Chạy lại nhiều lần vẫn an toàn.
INSERT INTO public.settings (key, value, description, is_public) VALUES
  ('order_rules', '{"hold_pending_hours": 2, "hold_confirmed_hours": 24, "max_pending_per_phone": 3, "shipping_fee": 0, "used_warranty_months": 6}',
   'Quy tắc đơn hàng: số giờ giữ hàng, phí ship, bảo hành máy cũ', false),
  ('contact_info', '{"hotline": "", "zalo": "", "facebook": "", "address": ""}', 'Thông tin liên hệ', true),
  ('homepage_banners', '[]', 'Banner trang chủ', true)
ON CONFLICT (key) DO NOTHING;

INSERT INTO public.categories (name, slug, sort_order, show_on_homepage) VALUES
  ('Điện thoại', 'dien-thoai', 1, true), ('Máy tính bảng', 'may-tinh-bang', 2, true),
  ('Laptop', 'laptop', 3, true), ('Phụ kiện', 'phu-kien', 4, true)
ON CONFLICT (slug) DO NOTHING;
INSERT INTO public.categories (name, slug, parent_id, sort_order)
SELECT c.name, c.slug, p.id, c.sort_order
FROM (VALUES ('iPhone', 'iphone', 'dien-thoai', 1), ('Samsung', 'samsung', 'dien-thoai', 2), ('Xiaomi', 'xiaomi', 'dien-thoai', 3),
             ('OPPO', 'oppo', 'dien-thoai', 4), ('iPad', 'ipad', 'may-tinh-bang', 1), ('MacBook', 'macbook', 'laptop', 1),
             ('Laptop Windows', 'laptop-windows', 'laptop', 2), ('Sạc, cáp', 'sac-cap', 'phu-kien', 1),
             ('Ốp lưng, cường lực', 'op-lung-cuong-luc', 'phu-kien', 2), ('Tai nghe', 'tai-nghe', 'phu-kien', 3)
     ) AS c(name, slug, parent, sort_order)
JOIN public.categories p ON p.slug = c.parent
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.brands (name, slug, sort_order) VALUES
  ('Apple', 'apple', 1), ('Samsung', 'samsung', 2), ('Xiaomi', 'xiaomi', 3), ('OPPO', 'oppo', 4),
  ('Dell', 'dell', 5), ('HP', 'hp', 6), ('Lenovo', 'lenovo', 7), ('Asus', 'asus', 8)
ON CONFLICT DO NOTHING;
