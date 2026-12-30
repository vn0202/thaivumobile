-- THAIVUMOBILE 3/4: PHÂN QUYỀN
-- Nguyên tắc: thu hồi hết quyền mặc định của Supabase, rồi chỉ mở đúng phần cần.
BEGIN;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon, authenticated;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM anon, authenticated;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC, anon, authenticated;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA private FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT ALL ON ALL TABLES IN SCHEMA public TO service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO service_role;
-- bảng/hàm tạo sau này cũng không tự mở
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON FUNCTIONS FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

GRANT USAGE ON SCHEMA private TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION private.has_role(text[]), private.is_admin(), private.is_staff(),
  private.calc_discount(text, bigint, bigint, bigint), private.best_promo(uuid, uuid, text, bigint),
  private.make_code(text, bigint) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION private.order_paid(uuid) TO authenticated, service_role;

DO $$
DECLARE t text;
BEGIN
  FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'public' LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
  END LOOP;

  -- Khách xem được
  FOREACH t IN ARRAY ARRAY['stores','settings','post_categories','posts','brands','categories','products','product_variants',
      'product_images','buyback_prices','devices','device_images','promotions','promotion_items'] LOOP
    EXECUTE format('GRANT SELECT ON public.%I TO anon, authenticated', t);
  END LOOP;

  -- Nhân viên xem
  FOREACH t IN ARRAY ARRAY['stores','settings','post_categories','posts','brands','categories','products','product_variants',
      'product_images','buyback_prices','devices','device_images','device_private','customers','buyback_requests','buyback_images',
      'orders','order_items','payments','order_logs','warranties','warranty_claims','promotions','promotion_items','vouchers'] LOOP
    EXECUTE format('GRANT SELECT ON public.%I TO authenticated', t);
    EXECUTE format('CREATE POLICY staff_read ON public.%I FOR SELECT TO authenticated USING ((SELECT private.is_staff()))', t);
  END LOOP;

  -- Nhân viên thêm / sửa / xóa trực tiếp
  FOREACH t IN ARRAY ARRAY['post_categories','posts','brands','categories','products','product_images','device_images','buyback_prices'] LOOP
    EXECUTE format('GRANT INSERT, UPDATE, DELETE ON public.%I TO authenticated', t);
    EXECUTE format('CREATE POLICY staff_write ON public.%I FOR ALL TO authenticated
                    USING ((SELECT private.is_staff())) WITH CHECK ((SELECT private.is_staff()))', t);
  END LOOP;

  -- Chỉ admin thêm / sửa / xóa
  FOREACH t IN ARRAY ARRAY['stores','settings','suppliers','device_costs','promotions','promotion_items','vouchers'] LOOP
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON public.%I TO authenticated', t);
    EXECUTE format('CREATE POLICY admin_write ON public.%I FOR ALL TO authenticated
                    USING ((SELECT private.is_admin())) WITH CHECK ((SELECT private.is_admin()))', t);
  END LOOP;

  -- Chỉ admin xem, không ai sửa được
  FOREACH t IN ARRAY ARRAY['audit_logs','stock_movements'] LOOP
    EXECUTE format('GRANT SELECT ON public.%I TO authenticated', t);
    EXECUTE format('CREATE POLICY admin_read ON public.%I FOR SELECT TO authenticated USING ((SELECT private.is_admin()))', t);
  END LOOP;
END $$;

-- Điều kiện khách xem
CREATE POLICY public_read ON public.stores FOR SELECT USING (is_active);
CREATE POLICY public_read ON public.settings FOR SELECT USING (is_public);
CREATE POLICY public_read ON public.post_categories FOR SELECT USING (true);
CREATE POLICY public_read ON public.posts FOR SELECT USING (is_published AND published_at <= now());
CREATE POLICY public_read ON public.brands FOR SELECT USING (true);
CREATE POLICY public_read ON public.categories FOR SELECT USING (is_active);
CREATE POLICY public_read ON public.products FOR SELECT USING (is_active);
CREATE POLICY public_read ON public.product_variants FOR SELECT USING (is_active);
CREATE POLICY public_read ON public.product_images FOR SELECT USING (true);
CREATE POLICY public_read ON public.buyback_prices FOR SELECT USING (true);
CREATE POLICY public_read ON public.devices FOR SELECT USING (
  status IN ('available', 'reserved') OR (status = 'sold' AND sold_at > now() - interval '7 days'));
CREATE POLICY public_read ON public.device_images FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.devices d WHERE d.id = device_id));
CREATE POLICY public_read ON public.promotions FOR SELECT USING (is_active AND now() >= starts_at AND now() < ends_at);
CREATE POLICY public_read ON public.promotion_items FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.promotions p WHERE p.id = promotion_id));

-- Tài khoản: mỗi người xem dòng của mình; admin xem và đổi quyền người khác
GRANT SELECT ON public.profiles TO authenticated;
GRANT UPDATE (full_name, phone, role, is_active) ON public.profiles TO authenticated;
CREATE POLICY own_read ON public.profiles FOR SELECT TO authenticated USING (id = (SELECT auth.uid()) OR (SELECT private.is_admin()));
CREATE POLICY admin_update ON public.profiles FOR UPDATE TO authenticated
  USING ((SELECT private.is_admin())) WITH CHECK ((SELECT private.is_admin()));

-- Phiên bản: sửa được giá, KHÔNG sửa trực tiếp tồn kho (dùng receive_stock / adjust_stock)
GRANT INSERT (product_id, sku, color, ram_gb, storage_gb, attributes, price, low_stock_threshold, is_active),
      UPDATE (sku, color, ram_gb, storage_gb, attributes, price, low_stock_threshold, is_active), DELETE
  ON public.product_variants TO authenticated;
CREATE POLICY staff_write ON public.product_variants FOR ALL TO authenticated
  USING ((SELECT private.is_staff())) WITH CHECK ((SELECT private.is_staff()));

-- Máy: nhập bằng receive_device; sửa thông tin trực tiếp; chỉ admin xóa (máy đã có đơn thì không xóa được)
GRANT UPDATE (variant_id, store_id, condition, grade, battery_percent, region, network, account_cleared, inspection, defect_note,
              included_accessories, price, warranty_type, warranty_months, status), DELETE ON public.devices TO authenticated;
CREATE POLICY staff_update ON public.devices FOR UPDATE TO authenticated
  USING ((SELECT private.is_staff())) WITH CHECK ((SELECT private.is_staff()));
CREATE POLICY admin_delete ON public.devices FOR DELETE TO authenticated USING ((SELECT private.is_admin()));
GRANT UPDATE (imei, imei2, serial, note) ON public.device_private TO authenticated;
CREATE POLICY staff_update ON public.device_private FOR UPDATE TO authenticated
  USING ((SELECT private.is_staff())) WITH CHECK ((SELECT private.is_staff()));

-- Đơn, khách, thu mua, bảo hành: chỉ sửa các cột thông tin; tiền và trạng thái đơn đi qua hàm
GRANT UPDATE (name, email, address, note) ON public.customers TO authenticated;
GRANT UPDATE (recipient_name, recipient_phone, shipping_address, carrier, tracking_code, note) ON public.orders TO authenticated;
GRANT UPDATE (variant_id, quoted_price, status, appointment_at, staff_note) ON public.buyback_requests TO authenticated;
GRANT INSERT (warranty_id, issue), UPDATE (issue, resolution, status) ON public.warranty_claims TO authenticated;
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['customers', 'orders', 'warranty_claims'] LOOP
    EXECUTE format('CREATE POLICY staff_update ON public.%I FOR UPDATE TO authenticated
                    USING ((SELECT private.is_staff())) WITH CHECK ((SELECT private.is_staff()))', t);
  END LOOP;
END $$;
CREATE POLICY staff_update ON public.buyback_requests FOR UPDATE TO authenticated
  USING ((SELECT private.is_staff()) AND status <> 'purchased')
  WITH CHECK ((SELECT private.is_staff()) AND status <> 'purchased'); -- chốt mua phải qua complete_buyback
CREATE POLICY staff_insert ON public.warranty_claims FOR INSERT TO authenticated WITH CHECK ((SELECT private.is_staff()));

GRANT SELECT ON public.v_variants, public.v_used_devices TO anon, authenticated;
GRANT SELECT ON public.v_order_balance, public.v_device_margin, public.v_order_profit TO authenticated;

-- Hàm cho nhân viên (bên trong tự kiểm tra quyền)
GRANT EXECUTE ON FUNCTION public.receive_device(jsonb), public.receive_stock(uuid, int, bigint, uuid, text),
  public.adjust_stock(uuid, int, text), public.staff_create_order(jsonb), public.confirm_order(uuid),
  public.ship_order(uuid, text, text), public.complete_order(uuid), public.cancel_order(uuid, text),
  public.return_items(uuid, uuid[]), public.swap_order_device(uuid, uuid),
  public.add_payment(uuid, text, text, bigint, text), public.complete_buyback(uuid, bigint, jsonb, uuid) TO authenticated;
-- Hàm cho khách: chỉ server gọi bằng service_role, để chống spam và dò dữ liệu
GRANT EXECUTE ON FUNCTION public.place_order(jsonb), public.check_voucher(text, text, bigint), public.submit_buyback(jsonb),
  public.track_order(text, text), public.lookup_warranty(text, text), public.expire_orders() TO service_role;

-- ============ KHO ẢNH ============
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types) VALUES
  ('products', 'products', true, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp']),
  ('posts', 'posts', true, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp']),
  ('buyback', 'buyback', false, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp'])
ON CONFLICT (id) DO UPDATE SET public = excluded.public, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;
CREATE POLICY thaivu_staff_images ON storage.objects FOR ALL TO authenticated
  USING (bucket_id IN ('products', 'posts', 'buyback') AND (SELECT private.is_staff()))
  WITH CHECK (bucket_id IN ('products', 'posts', 'buyback') AND (SELECT private.is_staff()));

COMMIT;
