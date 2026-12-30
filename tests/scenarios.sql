\set ON_ERROR_STOP 1
SET client_min_messages = warning;
CREATE SCHEMA t; GRANT USAGE ON SCHEMA t TO PUBLIC;
CREATE TABLE t.r (n serial, name text); GRANT ALL ON t.r TO PUBLIC; GRANT ALL ON SEQUENCE t.r_n_seq TO PUBLIC;
CREATE TABLE t.v (k text PRIMARY KEY, id uuid); GRANT ALL ON t.v TO PUBLIC;
CREATE FUNCTION t.ok(b boolean, name text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF b IS NOT TRUE THEN RAISE EXCEPTION 'FAIL: %', name; END IF; INSERT INTO t.r(name) VALUES (name); END $$;
-- câu lệnh phải báo lỗi có chứa đoạn chữ msg
CREATE FUNCTION t.fails(q text, msg text, name text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN EXECUTE q; EXCEPTION WHEN OTHERS THEN
    IF sqlerrm NOT LIKE '%' || msg || '%' THEN RAISE EXCEPTION 'FAIL: % -> lỗi khác: %', name, sqlerrm; END IF;
    INSERT INTO t.r(name) VALUES (name); RETURN; END;
  RAISE EXCEPTION 'FAIL (không bị chặn): %', name;
END $$;
CREATE FUNCTION t.id(k text) RETURNS uuid LANGUAGE sql AS $$ SELECT id FROM t.v WHERE v.k = $1 $$;
CREATE FUNCTION t.paid(k text) RETURNS bigint LANGUAGE sql AS $$ SELECT due FROM public.v_order_balance WHERE order_id = t.id($1) $$;
ALTER DEFAULT PRIVILEGES GRANT EXECUTE ON FUNCTIONS TO PUBLIC;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA t TO PUBLIC;

\set admin 00000000-0000-0000-0000-00000000000a
\set staff 00000000-0000-0000-0000-00000000000b
\set cust  00000000-0000-0000-0000-00000000000c
INSERT INTO auth.users VALUES (:'admin','admin@x'),(:'staff','staff@x'),(:'cust','cust@x');
SELECT t.ok((SELECT count(*) = 3 FROM profiles WHERE role = 'customer'), 'Tài khoản mới luôn là customer');
UPDATE profiles SET role = split_part(email, '@', 1) WHERE email IN ('admin@x', 'staff@x');

-- Danh mục hàng
INSERT INTO products (name, slug, category_id, tracking) SELECT 'iPhone 13', 'iphone-13', id, 'serial' FROM categories WHERE slug = 'iphone';
INSERT INTO products (name, slug, category_id, tracking) SELECT 'Ốp lưng', 'op-lung', id, 'quantity' FROM categories WHERE slug = 'op-lung-cuong-luc';
INSERT INTO product_variants (product_id, sku, color, storage_gb, price) SELECT id, 'IP13', 'Đen', 128, 12000000 FROM products WHERE slug = 'iphone-13';
INSERT INTO product_variants (product_id, sku, price) SELECT id, 'OP', 100000 FROM products WHERE slug = 'op-lung';
INSERT INTO t.v SELECT sku, id FROM product_variants;

-- ===== NHẬP KHO =====
SET ROLE authenticated; SET request.uid = :'staff';
SELECT t.fails(format('SELECT receive_device(%L)', jsonb_build_object('variant_id', t.id('IP13'), 'condition', 'new', 'imei', '111111111111111', 'cost_price', 1)), 'Chỉ admin', 'Nhân viên không nhập được giá vốn');
SELECT t.fails(format('SELECT receive_stock(%L, 5, 1)', t.id('OP')), 'Chỉ admin', 'Nhân viên không nhập được phụ kiện kèm giá');
SET request.uid = :'admin';
INSERT INTO t.v SELECT 'new1', receive_device(jsonb_build_object('variant_id', t.id('IP13'), 'condition', 'new', 'imei', '100000000000001', 'cost_price', 11000000));
INSERT INTO t.v SELECT 'new2', receive_device(jsonb_build_object('variant_id', t.id('IP13'), 'condition', 'new', 'imei', '100000000000002', 'cost_price', 11000000));
SELECT receive_stock(t.id('OP'), 2, 40000); SELECT receive_stock(t.id('OP'), 2, 60000);
SELECT t.fails(format('SELECT receive_device(%L)', jsonb_build_object('variant_id', t.id('IP13'), 'condition', 'new', 'imei', '199999999999999', 'imei2', '100000000000001')), 'đã có trong kho', 'IMEI trùng (kể cả IMEI 2) bị chặn');
SELECT t.fails(format('SELECT receive_device(%L)', jsonb_build_object('variant_id', t.id('IP13'), 'condition', 'new')), 'violates check', 'Máy phải có IMEI hoặc serial');
SELECT t.ok((SELECT available_qty = 0 AND NOT in_stock FROM v_variants WHERE sku = 'IP13'), 'Máy đang kiểm tra chưa tính là còn hàng');
UPDATE devices SET status = 'available' WHERE id IN (t.id('new1'), t.id('new2'));
SELECT t.ok((SELECT available_qty = 2 AND in_stock FROM v_variants WHERE sku = 'IP13'), 'Còn 2 máy mới');

-- ===== THU MUA =====
SET ROLE service_role; SET request.uid = '';
INSERT INTO t.v SELECT 'bb1', (submit_buyback(jsonb_build_object('customer_name', 'Bán Máy', 'customer_phone', '+84 911 222 333', 'variant_id', t.id('IP13'), 'declared_grade', 'A')) ->> 'id')::uuid;
SET ROLE authenticated; SET request.uid = :'staff';
SELECT t.fails(format('UPDATE buyback_requests SET status = ''purchased'' WHERE id = %L', t.id('bb1')), 'policy', 'Chốt mua phải qua hàm');
INSERT INTO t.v SELECT 'used1', complete_buyback(t.id('bb1'), 7500000, '{"grade":"A","battery_percent":89,"imei":"200000000000001","price":8900000}');
SELECT t.ok((SELECT status = 'inspecting' AND condition = 'used' FROM devices WHERE id = t.id('used1')), 'Chốt thu mua tự tạo máy trong kho');
SELECT t.fails(format('UPDATE devices SET status = ''available'' WHERE id = %L', t.id('used1')), 'violates check', 'Máy cũ chưa thoát iCloud không lên bán được');
UPDATE devices SET account_cleared = true, status = 'available' WHERE id = t.id('used1');
SELECT t.fails(format('UPDATE devices SET status = ''sold'' WHERE id = %L', t.id('used1')), 'qua đơn hàng', 'Không tự đánh dấu đã bán');
SELECT t.ok((SELECT count(*) = 0 FROM device_costs) AND (SELECT count(*) = 0 FROM stock_movements) AND (SELECT count(*) = 0 FROM v_device_margin) AND (SELECT count(*) = 0 FROM audit_logs) AND (SELECT count(*) = 0 FROM suppliers), 'Nhân viên không thấy giá vốn, lãi, nhật ký');
SET request.uid = :'admin';
INSERT INTO device_costs (device_id, kind, amount, note) VALUES (t.id('used1'), 'repair', 400000, 'Thay pin');
SELECT t.ok((SELECT cost = 7900000 AND margin = 1000000 FROM v_device_margin WHERE device_id = t.id('used1')), 'Mua 7,5tr + pin 400k, bán 8,9tr = lãi 1tr');

-- ===== ĐẶT HÀNG WEB =====
SET ROLE service_role; SET request.uid = '';
INSERT INTO t.v SELECT 'o1', (place_order(jsonb_build_object('client_token', '00000000-0000-0000-0000-0000000000f1', 'customer_name', 'An', 'customer_phone', '0912345678', 'fulfillment', 'delivery', 'shipping_address', 'Hà Nội', 'payment_method', 'cod', 'manual_discount', 8000000, 'shipping_fee', -5, 'channel', 'store',
  'items', jsonb_build_array(jsonb_build_object('device_id', t.id('used1'), 'price', 1, 'is_gift', true)))) ->> 'id')::uuid;
SELECT t.ok((SELECT total = 8900000 AND status = 'pending' AND channel = 'web' FROM orders WHERE id = t.id('o1')), 'Khách gửi giá, quà, giảm giá giả đều bị bỏ qua');
SELECT t.ok((place_order(jsonb_build_object('client_token', '00000000-0000-0000-0000-0000000000f1', 'customer_name', 'An', 'customer_phone', '0912345678', 'items', '[{}]'::jsonb)) ->> 'id')::uuid = t.id('o1'), 'Bấm đặt hai lần chỉ ra một đơn');
SELECT t.fails(format('SELECT place_order(%L)', jsonb_build_object('customer_name', 'B', 'customer_phone', '0922222222', 'fulfillment', 'pickup', 'payment_method', 'cash', 'items', jsonb_build_array(jsonb_build_object('device_id', t.id('used1'))))), 'vừa có người đặt', 'Người thứ hai không đặt được máy đã giữ');
SELECT t.fails(format('SELECT place_order(%L)', jsonb_build_object('customer_name', 'B', 'customer_phone', '0922222222', 'fulfillment', 'pickup', 'payment_method', 'cash', 'items', jsonb_build_array(jsonb_build_object('variant_id', t.id('IP13'), 'quantity', 3)))), 'không đủ hàng', 'Đặt 3 khi còn 2 bị chặn');
SELECT t.ok((SELECT available_qty = 2 FROM v_variants WHERE sku = 'IP13'), 'Đơn lỗi không giữ mất hàng');
SELECT t.fails(format('SELECT place_order(%L)', jsonb_build_object('customer_name', 'B', 'customer_phone', '123', 'items', '[{}]'::jsonb)), 'Số điện thoại', 'SĐT sai bị chặn');

-- Hết hạn giữ chỗ
RESET ROLE; UPDATE orders SET hold_expires_at = now() - interval '1 minute' WHERE id = t.id('o1');
SELECT t.ok(expire_orders() = 1, 'Hủy đúng 1 đơn quá hạn');
SELECT t.ok((SELECT status = 'available' FROM devices WHERE id = t.id('used1')) AND (SELECT status = 'cancelled' FROM orders WHERE id = t.id('o1')), 'Quá hạn thì hủy đơn và mở bán lại');

-- ===== SALE + VOUCHER =====
SET ROLE authenticated; SET request.uid = :'staff';
SELECT t.fails('INSERT INTO vouchers (code, discount_type, value, ends_at) VALUES (''X12'', ''amount'', 1, now() + interval ''1 day'')', 'policy', 'Nhân viên không tạo được mã giảm giá');
SET request.uid = :'admin';
INSERT INTO promotions (id, name, discount_type, value, max_discount, starts_at, ends_at) VALUES
 ('00000000-0000-0000-0000-0000000000a1', 'Sale 5%', 'percent', 5, 500000, now() - interval '1 day', now() + interval '1 day'),
 ('00000000-0000-0000-0000-0000000000a2', 'Sale 100k', 'amount', 100000, NULL, now() - interval '1 day', now() + interval '1 day'),
 ('00000000-0000-0000-0000-0000000000a3', 'Chưa chạy', 'percent', 50, NULL, now() + interval '1 day', now() + interval '2 day');
INSERT INTO promotion_items (promotion_id, category_id) SELECT p.id, c.id FROM promotions p, categories c WHERE c.slug = 'dien-thoai';
INSERT INTO vouchers (code, discount_type, value, min_order, usage_limit, ends_at) VALUES ('TET200', 'amount', 200000, 5000000, 1, now() + interval '1 day');
SET ROLE anon; SET request.uid = '';
SELECT t.ok((SELECT sale_price = 8455000 AND promotion_name = 'Sale 5%' FROM v_used_devices WHERE device_id = t.id('used1')), 'Lấy sale tốt nhất, áp cả danh mục con, bỏ sale chưa chạy');
SELECT t.ok((SELECT sale_price = 11500000 FROM v_variants WHERE sku = 'IP13'), 'Sale phần trăm có mức giảm tối đa');
SELECT t.ok((SELECT count(*) = 2 FROM promotions), 'Khách không thấy sale sắp chạy');
SET ROLE service_role;
SELECT t.ok(check_voucher('tet200', '0912345678', 8455000) = 200000, 'Kiểm tra mã giảm giá');
INSERT INTO t.v SELECT 'o2', (place_order(jsonb_build_object('customer_name', 'An', 'customer_phone', '0912345678', 'fulfillment', 'delivery', 'shipping_address', 'Hà Nội', 'payment_method', 'cod', 'voucher_code', 'tet200',
  'items', jsonb_build_array(jsonb_build_object('device_id', t.id('used1')), jsonb_build_object('variant_id', t.id('OP'), 'quantity', 2)))) ->> 'id')::uuid;
SELECT t.ok((SELECT subtotal = 8655000 AND total = 8455000 FROM orders WHERE id = t.id('o2')), 'Tính đúng: sale + phụ kiện - voucher');
SELECT t.fails('SELECT check_voucher(''TET200'', ''0933333333'', 9000000)', 'hết lượt', 'Mã hết lượt bị chặn');
SELECT t.ok((SELECT available_qty = 2 FROM v_variants WHERE sku = 'OP'), 'Phụ kiện đang giữ không tính là còn');

-- ===== XỬ LÝ ĐƠN =====
SET ROLE authenticated; SET request.uid = :'staff';
SELECT t.fails(format('UPDATE orders SET status = ''completed'' WHERE id = %L', t.id('o2')), 'permission denied', 'Không sửa thẳng trạng thái đơn');
SELECT t.fails(format('SELECT complete_order(%L)', t.id('o2')), 'không làm được', 'Không nhảy cóc trạng thái');
SELECT confirm_order(t.id('o2')); SELECT add_payment(t.id('o2'), 'deposit', 'bank_transfer', 500000);
SELECT t.ok((SELECT hold_expires_at IS NULL FROM orders WHERE id = t.id('o2')), 'Đã cọc thì không tự hủy');
SELECT ship_order(t.id('o2'), 'GHTK', 'ABC'); SELECT complete_order(t.id('o2'));
SELECT t.fails(format('SELECT add_payment(%L, ''payment'', ''cod'', 9000000)', t.id('o2')), 'nhiều hơn số còn thiếu', 'Không thu quá số tiền');
SELECT add_payment(t.id('o2'), 'payment', 'cod', 7955000);
SELECT t.ok(t.paid('o2') = 0, 'Cọc + COD = đủ tiền');
SELECT t.ok((SELECT end_date = (start_date + interval '6 months')::date FROM warranties WHERE device_id = t.id('used1')), 'Tự tạo bảo hành 6 tháng');
SELECT t.ok((SELECT stock = 2 AND reserved = 0 FROM product_variants WHERE sku = 'OP'), 'Phụ kiện trừ kho khi hoàn thành');
SELECT t.ok((SELECT count(*) = 4 FROM order_logs WHERE order_id = t.id('o2')), 'Lưu đủ lịch sử trạng thái');
SET request.uid = :'admin';
SELECT t.ok((SELECT revenue = 8455000 AND cost = 8000000 AND profit = 455000 AND NOT has_missing_cost FROM v_order_profit WHERE order_id = t.id('o2')), 'Lãi đơn = doanh thu - vốn máy - vốn phụ kiện bình quân');
SET ROLE service_role; SET request.uid = '';
SELECT t.ok((SELECT is_valid FROM lookup_warranty('200000000000001', '0912345678')) AND NOT EXISTS (SELECT 1 FROM lookup_warranty('200000000000001', '0999999999')), 'Tra bảo hành cần đúng cả IMEI và SĐT');
SELECT t.ok(track_order('tv-000001', '0999999999') IS NULL AND (SELECT track_order(code, '0912345678') ->> 'status' = 'completed' FROM orders WHERE id = t.id('o2')), 'Tra đơn cần đúng SĐT');

-- ===== MUA LẠI MÁY TỪNG BÁN, ĐỔI MÁY CŨ LẤY MÁY MỚI =====
INSERT INTO t.v SELECT 'bb2', (submit_buyback(jsonb_build_object('customer_name', 'An', 'customer_phone', '0912345678', 'variant_id', t.id('IP13'))) ->> 'id')::uuid;
SET ROLE authenticated; SET request.uid = :'staff';
INSERT INTO t.v SELECT 'o3', (staff_create_order(jsonb_build_object('customer_name', 'An', 'customer_phone', '0912345678', 'fulfillment', 'pickup', 'payment_method', 'cash', 'channel', 'zalo',
  'items', jsonb_build_array(jsonb_build_object('variant_id', t.id('IP13')), jsonb_build_object('variant_id', t.id('OP'), 'is_gift', true))))).id;
SELECT t.ok((SELECT total = 11500000 AND channel = 'zalo' AND created_by = :'staff' FROM orders WHERE id = t.id('o3')), 'Đơn Zalo: máy mới tự giữ, quà tặng 0đ, ghi người tạo');
INSERT INTO t.v SELECT 'used2', complete_buyback(t.id('bb2'), 5000000, '{"grade":"B","imei":"200000000000001"}', t.id('o3'));
SELECT t.ok(t.paid('o3') = 6500000, 'Đổi máy cũ 5tr: khách bù phần còn lại; mua lại được IMEI đã bán');
SELECT swap_order_device((SELECT id FROM order_items WHERE order_id = t.id('o3') AND device_id = t.id('new1')), t.id('new2'));
SELECT t.ok((SELECT status = 'available' FROM devices WHERE id = t.id('new1')) AND (SELECT status = 'reserved' FROM devices WHERE id = t.id('new2')), 'Đổi sang máy khác cùng phiên bản');
SELECT add_payment(t.id('o3'), 'payment', 'cash', 6500000); SELECT complete_order(t.id('o3'));

-- ===== TRẢ HÀNG =====
SELECT return_items(t.id('o3'), ARRAY(SELECT id FROM order_items WHERE order_id = t.id('o3') AND device_id IS NOT NULL));
SELECT t.ok((SELECT status = 'inspecting' FROM devices WHERE id = t.id('new2')) AND (SELECT voided_at IS NOT NULL FROM warranties WHERE device_id = t.id('new2')) AND (SELECT status = 'completed' FROM orders WHERE id = t.id('o3')), 'Trả máy: về kiểm tra, hủy bảo hành, đơn còn món khác');
SELECT return_items(t.id('o3'));
SELECT t.ok((SELECT status = 'returned' FROM orders WHERE id = t.id('o3')) AND (SELECT stock = 2 FROM product_variants WHERE sku = 'OP'), 'Trả hết thì đơn thành đã trả, phụ kiện về kho');
SELECT t.fails(format('SELECT return_items(%L)', t.id('o2')), 'đã có trong kho', 'Không nhận trả máy mà shop đã mua lại');

-- ===== VIỆC TẠI QUẦY =====
INSERT INTO t.v SELECT 'bb3', (staff_create_buyback('{"customer_name":"Tại Quầy","customer_phone":"0933333333","device_description":"Máy lạ"}') ->> 'id')::uuid;
INSERT INTO buyback_images (request_id, storage_path) VALUES (t.id('bb3'), 'x/1.jpg');
SELECT t.ok((SELECT count(*) = 1 FROM buyback_images WHERE request_id = t.id('bb3')), 'Nhân viên tạo phiếu thu mua và thêm ảnh');
SELECT t.fails('SELECT staff_check_voucher(''KHONGCO'', ''0933333333'', 1000000)', 'giảm giá', 'Nhân viên xem trước mã giảm giá, mã sai bị báo');

-- ===== PHÂN QUYỀN =====
SELECT t.fails(format('UPDATE product_variants SET stock = 99 WHERE id = %L', t.id('OP')), 'permission denied', 'Không sửa thẳng tồn kho');
SELECT t.fails(format('SELECT adjust_stock(%L, -3, ''mất'')', t.id('OP')), 'Không điều chỉnh được', 'Không điều chỉnh tồn xuống âm');
UPDATE profiles SET role = 'admin' WHERE id = :'staff';
SELECT t.ok((SELECT role = 'staff' FROM profiles WHERE id = :'staff'), 'Nhân viên không tự lên admin');
UPDATE product_variants SET price = 12500000 WHERE sku = 'IP13';
SET request.uid = :'admin';
SELECT t.fails('UPDATE profiles SET role = ''customer'' WHERE email = ''admin@x''', 'tự đổi quyền', 'Admin không lỡ tay tự hạ quyền');
SELECT t.ok((SELECT old_data = '{"price": 12000000}' AND actor_id = :'staff' FROM audit_logs WHERE table_name = 'product_variants' ORDER BY id DESC LIMIT 1), 'Nhật ký ghi ai sửa giá, giá cũ bao nhiêu');
SELECT t.fails(format('DELETE FROM devices WHERE id = %L', t.id('used1')), 'violates foreign key', 'Không xóa được máy đã có giao dịch');

SET request.uid = :'cust';
UPDATE profiles SET role = 'admin';
SELECT t.ok((SELECT count(*) = 1 AND max(role) = 'customer' FROM profiles), 'Khách đăng nhập: chỉ thấy mình, không tự lên admin');
SELECT t.ok((SELECT count(*) = 0 FROM orders) AND (SELECT count(*) = 0 FROM customers) AND (SELECT count(*) = 0 FROM device_private) AND (SELECT count(*) = 0 FROM vouchers) AND (SELECT count(*) = 0 FROM device_costs) AND (SELECT count(*) = 0 FROM buyback_requests), 'Khách đăng nhập không thấy dữ liệu nội bộ');
SELECT t.fails(format('SELECT cancel_order(%L, ''x'')', t.id('o2')), 'không có quyền', 'Khách không gọi được hàm nhân viên');
SELECT t.fails('SELECT staff_create_buyback(''{}'')', 'không có quyền', 'Khách không tạo được phiếu tại quầy');
SELECT t.fails('SELECT staff_check_voucher(''A'', ''B'', 1)', 'không có quyền', 'Khách không dò được mã giảm giá');
SELECT t.fails(format('INSERT INTO buyback_images (request_id, storage_path) VALUES (%L, ''y'')', t.id('bb3')), 'policy', 'Khách không thêm được ảnh thu mua');
SELECT t.fails('INSERT INTO storage.objects (bucket_id, name) VALUES (''products'', ''x'')', 'policy', 'Khách không tải ảnh lên được');

SET ROLE anon; SET request.uid = '';
DO $$ DECLARE x text; BEGIN
  FOREACH x IN ARRAY ARRAY['orders','customers','order_items','payments','device_private','device_costs','buyback_requests','vouchers','profiles','suppliers','audit_logs','stock_movements','warranties','v_order_profit','v_device_margin'] LOOP
    PERFORM t.fails('SELECT * FROM public.' || x, 'permission denied', 'Khách vãng lai không đọc được ' || x);
  END LOOP;
  FOREACH x IN ARRAY ARRAY['place_order(''{}'')','expire_orders()','track_order(''a'',''b'')','lookup_warranty(''a'',''b'')','staff_create_order(''{}'')','staff_create_buyback(''{}'')','staff_check_voucher(''a'',''b'',1)'] LOOP
    PERFORM t.fails('SELECT public.' || x, 'permission denied', 'Khách vãng lai không gọi thẳng được ' || x);
  END LOOP; END $$;
SELECT t.fails('UPDATE products SET name = ''x''', 'permission denied', 'Khách vãng lai không sửa được sản phẩm');
SELECT t.ok((SELECT count(*) = 1 FROM settings WHERE key = 'contact_info') AND (SELECT count(*) = 0 FROM settings WHERE key = 'order_rules'), 'Khách chỉ thấy cấu hình công khai');
SELECT t.ok((SELECT count(*) = 1 FROM v_used_devices WHERE status = 'sold') AND NOT EXISTS (SELECT 1 FROM devices WHERE status = 'inspecting'), 'Khách thấy máy vừa bán, không thấy máy đang kiểm tra');

RESET ROLE;
SELECT t.ok((SELECT count(*) = 30 FROM pg_tables WHERE schemaname = 'public'), 'Đủ 30 bảng');
SELECT t.ok(NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND NOT rowsecurity), 'Mọi bảng đều bật phân quyền');
\pset format unaligned
\pset tuples_only on
SELECT '✓ ' || name FROM t.r ORDER BY n;
SELECT count(*) || ' kiểm tra đạt' FROM t.r;
