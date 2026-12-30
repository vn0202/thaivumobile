-- HÀNG MẪU để thử web: 10 sản phẩm có ảnh. Giá, IMEI, tình trạng đều là số liệu thử.
-- Chạy trong SQL Editor. Xóa sạch bằng remove.sql. Mã SKU đều bắt đầu bằng DEMO-.
BEGIN;
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM public.product_variants WHERE sku LIKE 'DEMO-%') THEN RAISE EXCEPTION 'Hàng mẫu đã có sẵn'; END IF;
END $$;

CREATE TEMP TABLE demo_p (slug text, name text, brand text, category text, tracking text, photos int, specs jsonb, about text) ON COMMIT DROP;
INSERT INTO demo_p VALUES
 ('iphone-13-pro', 'iPhone 13 Pro', 'apple', 'iphone', 'serial', 3, '{"Màn hình": "6.1 inch, 120Hz", "Chip": "A15 Bionic", "Camera sau": "3 x 12MP"}', 'Màn hình 120Hz mượt, ba camera sau có zoom quang 3x.'),
 ('iphone-x', 'iPhone X', 'apple', 'iphone', 'serial', 3, '{"Màn hình": "5.8 inch", "Chip": "A11 Bionic", "Camera sau": "2 x 12MP"}', 'Gọn nhẹ, có Face ID, hợp làm máy phụ.'),
 ('galaxy-s10', 'Galaxy S10', 'samsung', 'samsung', 'serial', 3, '{"Màn hình": "6.1 inch", "RAM": "8GB", "Pin": "3400 mAh"}', 'Màn hình cong sắc nét, còn giắc tai nghe 3.5mm.'),
 ('oppo-k1', 'OPPO K1', 'oppo', 'oppo', 'serial', 3, '{"Màn hình": "6.4 inch", "Pin": "3600 mAh"}', 'Mặt lưng chuyển màu, vân tay dưới màn hình.'),
 ('ipad-mini-6', 'iPad mini 6', 'apple', 'ipad', 'serial', 3, '{"Màn hình": "8.3 inch", "Chip": "A15 Bionic", "Cổng sạc": "USB-C"}', 'Nhỏ gọn cầm một tay, đọc sách và ghi chú tiện.'),
 ('macbook-pro-14', 'MacBook Pro 14 M1 Pro', 'apple', 'macbook', 'serial', 3, '{"Màn hình": "14.2 inch, 120Hz", "Chip": "M1 Pro", "RAM": "16GB"}', 'Máy khỏe cho dựng phim, lập trình, pin dùng cả ngày.'),
 ('dell-xps-13', 'Dell XPS 13 9300', 'dell', 'laptop-windows', 'serial', 3, '{"Màn hình": "13.4 inch", "Chip": "Intel Core i7 đời 10", "RAM": "16GB"}', 'Vỏ nhôm mỏng nhẹ, viền màn hình mỏng.'),
 ('airpods-3', 'AirPods 3', 'apple', 'tai-nghe', 'quantity', 3, '{"Kết nối": "Bluetooth 5.0", "Chống nước": "IPX4"}', 'Tai nghe không dây, hộp sạc đi kèm.'),
 ('op-iphone-12', 'Ốp silicone iPhone 12', 'apple', 'op-lung-cuong-luc', 'quantity', 3, '{"Chất liệu": "Silicone", "Dùng cho": "iPhone 12, 12 Pro"}', 'Ốp mềm, có nam châm MagSafe.'),
 ('sac-iphone', 'Bộ sạc iPhone 5W', 'apple', 'sac-cap', 'quantity', 2, '{"Công suất": "5W", "Đầu cáp": "USB-A sang Lightning"}', 'Củ sạc và cáp Lightning.');
INSERT INTO public.products (name, slug, brand_id, category_id, tracking, description, specifications, thumbnail_url)
SELECT d.name, d.slug, b.id, c.id, d.tracking, d.about, d.specs, '/demo/' || d.slug || '-1.webp'
FROM demo_p d JOIN public.categories c ON c.slug = d.category LEFT JOIN public.brands b ON b.slug = d.brand;
INSERT INTO public.product_images (product_id, image_url, alt_text, sort_order)
SELECT p.id, '/demo/' || d.slug || '-' || n || '.webp', d.name, n FROM demo_p d JOIN public.products p USING (slug), generate_series(1, d.photos) n;

CREATE TEMP TABLE demo_v (slug text, sku text, color text, ram int, gb int, price bigint, stock int) ON COMMIT DROP;
INSERT INTO demo_v VALUES
 ('iphone-13-pro', 'DEMO-13P-128', 'Xanh', NULL, 128, 16990000, 0), ('iphone-13-pro', 'DEMO-13P-256', 'Xanh', NULL, 256, 18990000, 0),
 ('iphone-x', 'DEMO-X-64', 'Xám', NULL, 64, 6990000, 0), ('galaxy-s10', 'DEMO-S10-128', 'Đen', 8, 128, 7990000, 0),
 ('oppo-k1', 'DEMO-K1-64', 'Tím', 4, 64, 3990000, 0), ('ipad-mini-6', 'DEMO-MINI6-64', 'Trắng', NULL, 64, 11990000, 0),
 ('macbook-pro-14', 'DEMO-MBP14-512', 'Xám', 16, 512, 39990000, 0), ('dell-xps-13', 'DEMO-XPS13-512', 'Bạc', 16, 512, 24990000, 0),
 ('airpods-3', 'DEMO-AIRPODS3', 'Trắng', NULL, NULL, 3490000, 8), ('op-iphone-12', 'DEMO-OP12', 'Đỏ mận', NULL, NULL, 290000, 20), ('sac-iphone', 'DEMO-SAC5W', 'Trắng', NULL, NULL, 350000, 15);
INSERT INTO public.product_variants (product_id, sku, color, ram_gb, storage_gb, price, stock)
SELECT p.id, d.sku, d.color, d.ram, d.gb, d.price, d.stock FROM demo_v d JOIN public.products p USING (slug);
INSERT INTO public.stock_movements (variant_id, quantity, reason, unit_cost, note)
SELECT id, stock, 'purchase', (price * 0.6)::bigint, 'Hàng mẫu' FROM public.product_variants WHERE sku LIKE 'DEMO-%' AND stock > 0;

CREATE TEMP TABLE demo_d (n int, sku text, cond text, grade text, pin int, price bigint, defect text, extra text) ON COMMIT DROP;
INSERT INTO demo_d VALUES
 (1, 'DEMO-13P-128', 'used', '99', 93, 12990000, NULL, 'hộp, cáp'), (2, 'DEMO-13P-256', 'used', 'A', 87, 13990000, 'Viền dưới có vết xước nhỏ', 'cáp'),
 (3, 'DEMO-X-64', 'used', 'B', 80, 3990000, 'Trầy nhẹ mặt lưng', NULL), (4, 'DEMO-S10-128', 'used', 'A', 86, 4290000, NULL, 'củ sạc, cáp'),
 (5, 'DEMO-K1-64', 'used', 'B', 84, 1890000, 'Cấn nhẹ góc trên', NULL), (6, 'DEMO-MINI6-64', 'used', '99', 96, 8990000, NULL, 'hộp, củ sạc, cáp'),
 (7, 'DEMO-MBP14-512', 'used', 'A', 91, 28990000, NULL, 'sạc 67W'), (8, 'DEMO-XPS13-512', 'used', 'A', 88, 15490000, 'Mòn nhẹ phím cách', 'sạc'),
 (9, 'DEMO-13P-128', 'new', NULL, NULL, NULL, NULL, NULL), (10, 'DEMO-13P-256', 'new', NULL, NULL, NULL, NULL, NULL), (11, 'DEMO-MINI6-64', 'new', NULL, NULL, NULL, NULL, NULL), (12, 'DEMO-MBP14-512', 'new', NULL, NULL, NULL, NULL, NULL);
CREATE TEMP TABLE demo_ids ON COMMIT DROP AS
SELECT d.n, p.slug, d.cond, private.insert_device(jsonb_build_object('variant_id', v.id, 'condition', d.cond, 'grade', d.grade, 'battery_percent', d.pin, 'price', d.price,
  'account_cleared', true, 'region', 'VN/A', 'imei', lpad((990000000000000 + d.n)::text, 15, '0'), 'cost_price', (coalesce(d.price, v.price) * 0.85)::bigint, 'defect_note', d.defect, 'included_accessories', d.extra,
  'inspection', CASE WHEN d.cond = 'used' THEN '{"screen": "zin, không trầy", "camera": "tốt", "face_id": "tốt", "speaker": "tốt", "buttons": "tốt", "signal": "tốt", "charging": "tốt", "replaced": "không có"}'::jsonb ELSE '{}'::jsonb END)) AS id
FROM demo_d d JOIN public.product_variants v USING (sku) JOIN public.products p ON p.id = v.product_id ORDER BY d.n;
UPDATE public.devices x SET status = 'available', created_at = now() - make_interval(mins => i.n) FROM demo_ids i WHERE i.id = x.id;
INSERT INTO public.device_images (device_id, image_url, sort_order)
SELECT i.id, m.image_url, m.sort_order FROM demo_ids i JOIN public.products p USING (slug) JOIN public.product_images m ON m.product_id = p.id WHERE i.cond = 'used';

INSERT INTO public.buyback_prices (variant_id, grade, min_price, max_price)
SELECT v.id, g.grade, round(v.price * g.k / 100000) * 100000, round(v.price * (g.k + 0.05) / 100000) * 100000
FROM public.product_variants v, (VALUES ('99', 0.60), ('A', 0.53), ('B', 0.44), ('C', 0.30)) g(grade, k) WHERE v.sku LIKE 'DEMO-%' AND v.stock = 0;
WITH pr AS (INSERT INTO public.promotions (name, discount_type, value, applies_to, starts_at, ends_at)
  VALUES ('DEMO Sale thử', 'amount', 500000, 'used', now(), now() + interval '30 days') RETURNING id)
INSERT INTO public.promotion_items (promotion_id, product_id) SELECT pr.id, p.id FROM pr, public.products p WHERE p.slug IN ('iphone-13-pro', 'ipad-mini-6');
INSERT INTO public.vouchers (code, discount_type, value, min_order, per_phone_limit, ends_at) VALUES ('DEMO100', 'amount', 100000, 1000000, NULL, now() + interval '30 days');
COMMIT;
