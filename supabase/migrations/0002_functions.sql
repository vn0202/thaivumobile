-- THAIVUMOBILE 2/4: HÀM NGHIỆP VỤ, TRIGGER, VIEW
BEGIN;

-- ============ HÀM PHỤ ============
CREATE FUNCTION private.has_role(roles text[]) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT EXISTS (SELECT 1 FROM public.profiles
                 WHERE id = auth.uid() AND is_active AND role = ANY (roles))
$$;
CREATE FUNCTION private.is_admin() RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $$ SELECT private.has_role(ARRAY['admin']) $$;
CREATE FUNCTION private.is_staff() RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $$ SELECT private.has_role(ARRAY['admin', 'staff']) $$;

CREATE FUNCTION private.require_staff() RETURNS void
LANGUAGE plpgsql STABLE SET search_path = '' AS $$
BEGIN
  IF NOT private.is_staff() THEN RAISE EXCEPTION 'Bạn không có quyền thực hiện' USING ERRCODE = '42501'; END IF;
END $$;
CREATE FUNCTION private.require_admin() RETURNS void
LANGUAGE plpgsql STABLE SET search_path = '' AS $$
BEGIN
  IF NOT private.is_admin() THEN RAISE EXCEPTION 'Chỉ admin được thực hiện' USING ERRCODE = '42501'; END IF;
END $$;

-- "+84 912.345.678" -> "0912345678"
CREATE FUNCTION private.normalize_phone(p text) RETURNS text
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $$
DECLARE v text := regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g');
BEGIN
  IF v LIKE '84%' AND length(v) >= 11 THEN v := '0' || substr(v, 3); END IF;
  IF v !~ '^0[0-9]{9,10}$' THEN RAISE EXCEPTION 'Số điện thoại không hợp lệ'; END IF;
  RETURN v;
END $$;

CREATE FUNCTION private.variant_label(color text, ram_gb int, storage_gb int) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
  SELECT concat_ws(' - ',
    nullif(concat_ws('/', ram_gb || 'GB',
      CASE WHEN storage_gb >= 1024 AND storage_gb % 1024 = 0 THEN storage_gb / 1024 || 'TB' ELSE storage_gb || 'GB' END), ''),
    color)
$$;

CREATE FUNCTION private.setting_int(p_key text, p_field text, p_default int) RETURNS int
LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT coalesce((SELECT (value ->> p_field)::int FROM public.settings WHERE key = p_key), p_default)
$$;

-- Mức giảm, làm tròn xuống nghìn đồng với kiểu phần trăm, không vượt quá giá
CREATE FUNCTION private.calc_discount(p_type text, p_value bigint, p_max bigint, p_price bigint) RETURNS bigint
LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
  SELECT least(p_price, coalesce(p_max, p_price),
    CASE p_type WHEN 'percent' THEN p_price * p_value / 100 / 1000 * 1000 ELSE p_value END)
$$;

-- Sale tốt nhất đang chạy cho một phiên bản hoặc một máy (không cộng dồn)
CREATE FUNCTION private.best_promo(p_variant uuid, p_device uuid, p_condition text, p_price bigint)
RETURNS TABLE (promotion_id uuid, name text, ends_at timestamptz, discount bigint)
LANGUAGE sql STABLE SET search_path = '' AS $$
  WITH RECURSIVE prod AS (
    SELECT p.id, p.category_id FROM public.product_variants v
    JOIN public.products p ON p.id = v.product_id WHERE v.id = p_variant
  ), cats AS (
    SELECT c.id, c.parent_id FROM public.categories c JOIN prod ON prod.category_id = c.id
    UNION
    SELECT c.id, c.parent_id FROM public.categories c JOIN cats ON c.id = cats.parent_id
  )
  SELECT pr.id, pr.name, pr.ends_at, private.calc_discount(pr.discount_type, pr.value, pr.max_discount, p_price) AS d
  FROM public.promotions pr
  WHERE pr.is_active AND now() >= pr.starts_at AND now() < pr.ends_at
    AND pr.applies_to IN ('all', p_condition)
    AND EXISTS (SELECT 1 FROM public.promotion_items i WHERE i.promotion_id = pr.id AND (
          i.device_id = p_device OR i.variant_id = p_variant
          OR i.product_id IN (SELECT id FROM prod) OR i.category_id IN (SELECT id FROM cats)))
  ORDER BY d DESC, pr.ends_at LIMIT 1
$$;

-- ============ TRIGGER ============
CREATE FUNCTION private.touch_updated_at() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$ BEGIN new.updated_at := now(); RETURN new; END $$;
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['settings','posts','products','product_variants','buyback_prices',
                           'buyback_requests','devices','orders','warranty_claims'] LOOP
    EXECUTE format('CREATE TRIGGER touch_updated_at BEFORE UPDATE ON public.%I
                    FOR EACH ROW EXECUTE FUNCTION private.touch_updated_at()', t);
  END LOOP;
END $$;

-- Tài khoản mới luôn là customer. Cấp quyền: xem docs/database.md
CREATE FUNCTION private.handle_new_user() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  INSERT INTO public.profiles (id, email) VALUES (new.id, new.email) ON CONFLICT (id) DO NOTHING;
  RETURN new;
END $$;
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION private.handle_new_user();

CREATE FUNCTION private.guard_profile() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  IF new.id = auth.uid() AND (new.role, new.is_active) IS DISTINCT FROM (old.role, old.is_active) THEN
    RAISE EXCEPTION 'Không thể tự đổi quyền của chính mình';
  END IF;
  RETURN new;
END $$;
CREATE TRIGGER guard_profile BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION private.guard_profile();

-- Trạng thái "giữ chỗ" và "đã bán" chỉ đổi được qua các hàm đơn hàng.
-- Hàm này chạy với quyền người gọi nên current_user cho biết lệnh đến thẳng từ API hay từ hàm nghiệp vụ.
CREATE FUNCTION private.guard_device() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  IF current_user IN ('anon', 'authenticated', 'service_role') THEN
    IF new.status <> old.status AND (old.status IN ('reserved', 'sold') OR new.status IN ('reserved', 'sold')) THEN
      RAISE EXCEPTION 'Trạng thái này chỉ đổi được qua đơn hàng';
    END IF;
    IF old.status IN ('reserved', 'sold') AND (new.variant_id, new.condition) IS DISTINCT FROM (old.variant_id, old.condition) THEN
      RAISE EXCEPTION 'Máy đang có đơn, không đổi được phiên bản';
    END IF;
  END IF;
  RETURN new;
END $$;
CREATE TRIGGER guard_device BEFORE UPDATE ON public.devices
  FOR EACH ROW EXECUTE FUNCTION private.guard_device();

CREATE FUNCTION private.sync_in_stock() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  UPDATE public.device_private SET in_stock = new.status NOT IN ('sold', 'supplier_returned')
  WHERE device_id = new.id AND in_stock <> (new.status NOT IN ('sold', 'supplier_returned'));
  RETURN new;
END $$;
CREATE TRIGGER sync_in_stock AFTER UPDATE OF status ON public.devices
  FOR EACH ROW EXECUTE FUNCTION private.sync_in_stock();

-- IMEI 1 và IMEI 2 cũng không được trùng chéo giữa hai máy đang trong kho
CREATE FUNCTION private.check_imei() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NOT new.in_stock THEN RETURN new; END IF;
  PERFORM pg_advisory_xact_lock(hashtext('thaivumobile.imei'));
  IF EXISTS (SELECT 1 FROM public.device_private d WHERE d.in_stock AND d.device_id <> new.device_id
             AND (d.imei IN (new.imei, new.imei2) OR d.imei2 IN (new.imei, new.imei2) OR d.serial = new.serial)) THEN
    RAISE EXCEPTION 'IMEI hoặc serial này đã có trong kho';
  END IF;
  RETURN new;
END $$;
CREATE TRIGGER check_imei BEFORE INSERT OR UPDATE ON public.device_private
  FOR EACH ROW EXECUTE FUNCTION private.check_imei();

CREATE FUNCTION private.log_order_status() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF tg_op = 'INSERT' THEN
    INSERT INTO public.order_logs (order_id, to_status, actor_id) VALUES (new.id, new.status, auth.uid());
  ELSIF new.status <> old.status THEN
    INSERT INTO public.order_logs (order_id, from_status, to_status, note, actor_id)
    VALUES (new.id, old.status, new.status, new.cancel_reason, auth.uid());
  END IF;
  RETURN new;
END $$;
CREATE TRIGGER log_order_status AFTER INSERT OR UPDATE ON public.orders
  FOR EACH ROW EXECUTE FUNCTION private.log_order_status();

-- Nhật ký: chỉ ghi các cột bị đổi, bỏ qua thay đổi tồn kho tự động
CREATE FUNCTION private.write_audit() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  o jsonb := CASE WHEN tg_op <> 'INSERT' THEN to_jsonb(old) END;
  n jsonb := CASE WHEN tg_op <> 'DELETE' THEN to_jsonb(new) END;
  rid text := coalesce(n, o) ->> tg_argv[0];
  diff_o jsonb; diff_n jsonb;
BEGIN
  IF tg_op = 'UPDATE' THEN
    SELECT jsonb_object_agg(key, value), jsonb_object_agg(key, n -> key) INTO diff_o, diff_n
    FROM jsonb_each(o)
    WHERE value IS DISTINCT FROM n -> key AND key NOT IN ('updated_at', 'stock', 'reserved', 'in_stock');
    IF diff_o IS NULL THEN RETURN NULL; END IF;
    o := diff_o; n := diff_n;
  END IF;
  INSERT INTO public.audit_logs (table_name, record_id, action, old_data, new_data, actor_id)
  VALUES (tg_table_name, rid, lower(tg_op), o, n, auth.uid());
  RETURN NULL;
END $$;
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['devices','device_costs','product_variants','promotions','promotion_items',
                           'vouchers','buyback_prices','profiles'] LOOP
    EXECUTE format('CREATE TRIGGER write_audit AFTER INSERT OR UPDATE OR DELETE ON public.%I
                    FOR EACH ROW EXECUTE FUNCTION private.write_audit(''id'')', t);
  END LOOP;
END $$;
CREATE TRIGGER write_audit AFTER INSERT OR UPDATE OR DELETE ON public.device_private
  FOR EACH ROW EXECUTE FUNCTION private.write_audit('device_id');
CREATE TRIGGER write_audit AFTER INSERT OR UPDATE OR DELETE ON public.settings
  FOR EACH ROW EXECUTE FUNCTION private.write_audit('key');

-- ============ NHẬP KHO ============
-- Nhập một máy. Nhân viên nhập được máy, nhưng chỉ admin điền được cost_price.
CREATE FUNCTION private.insert_device(p jsonb) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_cond text := p ->> 'condition';
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.product_variants v JOIN public.products x ON x.id = v.product_id
                 WHERE v.id = (p ->> 'variant_id')::uuid AND x.tracking = 'serial') THEN
    RAISE EXCEPTION 'Phiên bản không tồn tại hoặc là phụ kiện (không quản lý theo IMEI)';
  END IF;
  INSERT INTO public.devices (variant_id, store_id, condition, grade, battery_percent, region, network, account_cleared,
      inspection, defect_note, included_accessories, price, warranty_type, warranty_months)
  VALUES ((p ->> 'variant_id')::uuid, (p ->> 'store_id')::uuid, v_cond, p ->> 'grade',
      (p ->> 'battery_percent')::int, p ->> 'region', coalesce(p ->> 'network', 'unlocked'),
      coalesce((p ->> 'account_cleared')::boolean, false), coalesce(p -> 'inspection', '{}'),
      p ->> 'defect_note', p ->> 'included_accessories', (p ->> 'price')::bigint,
      coalesce(p ->> 'warranty_type', CASE v_cond WHEN 'new' THEN 'manufacturer' ELSE 'shop' END),
      coalesce((p ->> 'warranty_months')::int,
               CASE v_cond WHEN 'new' THEN 12 ELSE private.setting_int('order_rules', 'used_warranty_months', 6) END))
  RETURNING id INTO v_id;
  INSERT INTO public.device_private (device_id, imei, imei2, serial, supplier_id, buyback_request_id, note)
  VALUES (v_id, nullif(p ->> 'imei', ''), nullif(p ->> 'imei2', ''), nullif(p ->> 'serial', ''),
          (p ->> 'supplier_id')::uuid, (p ->> 'buyback_request_id')::uuid, p ->> 'private_note');
  IF p ->> 'cost_price' IS NOT NULL THEN
    INSERT INTO public.device_costs (device_id, kind, amount) VALUES (v_id, 'purchase', (p ->> 'cost_price')::bigint);
  END IF;
  RETURN v_id;
END $$;

CREATE FUNCTION public.receive_device(p jsonb) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM private.require_staff();
  IF p ->> 'cost_price' IS NOT NULL OR p ->> 'supplier_id' IS NOT NULL THEN PERFORM private.require_admin(); END IF;
  RETURN private.insert_device(p - 'buyback_request_id');
END $$;

CREATE FUNCTION public.receive_stock(p_variant uuid, p_quantity int, p_unit_cost bigint,
                                     p_supplier uuid DEFAULT NULL, p_note text DEFAULT NULL) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM private.require_admin();
  IF coalesce(p_quantity, 0) <= 0 OR p_unit_cost IS NULL THEN RAISE EXCEPTION 'Cần số lượng lớn hơn 0 và giá nhập'; END IF;
  UPDATE public.product_variants v SET stock = stock + p_quantity FROM public.products x
  WHERE v.id = p_variant AND x.id = v.product_id AND x.tracking = 'quantity';
  IF NOT FOUND THEN RAISE EXCEPTION 'Phụ kiện không tồn tại'; END IF;
  INSERT INTO public.stock_movements (variant_id, quantity, reason, unit_cost, supplier_id, note)
  VALUES (p_variant, p_quantity, 'purchase', p_unit_cost, p_supplier, p_note);
END $$;

CREATE FUNCTION public.adjust_stock(p_variant uuid, p_delta int, p_note text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM private.require_staff();
  IF nullif(btrim(p_note), '') IS NULL THEN RAISE EXCEPTION 'Cần ghi lý do điều chỉnh'; END IF;
  UPDATE public.product_variants v SET stock = stock + p_delta FROM public.products x
  WHERE v.id = p_variant AND x.id = v.product_id AND x.tracking = 'quantity' AND stock + p_delta >= reserved;
  IF NOT FOUND THEN RAISE EXCEPTION 'Không điều chỉnh được: sai phụ kiện hoặc tồn thấp hơn số đang giữ cho đơn'; END IF;
  INSERT INTO public.stock_movements (variant_id, quantity, reason, note) VALUES (p_variant, p_delta, 'adjust', p_note);
END $$;

-- ============ ĐƠN HÀNG ============
CREATE FUNCTION private.voucher_for(p_code text, p_phone text, p_subtotal bigint, OUT voucher_id uuid, OUT discount bigint)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v public.vouchers;
BEGIN
  -- khóa mã để hai đơn cùng lúc không dùng vượt số lượt
  SELECT * INTO v FROM public.vouchers WHERE code = upper(btrim(p_code)) FOR UPDATE;
  IF NOT FOUND OR NOT v.is_active OR now() < v.starts_at OR now() >= v.ends_at THEN
    RAISE EXCEPTION 'Mã giảm giá không đúng hoặc đã hết hạn'; END IF;
  IF p_subtotal < v.min_order THEN RAISE EXCEPTION 'Đơn chưa đạt giá trị tối thiểu % đồng', v.min_order; END IF;
  IF v.usage_limit IS NOT NULL AND v.usage_limit <=
     (SELECT count(*) FROM public.orders o WHERE o.voucher_id = v.id AND o.status <> 'cancelled') THEN
    RAISE EXCEPTION 'Mã giảm giá đã hết lượt'; END IF;
  IF v.per_phone_limit IS NOT NULL AND v.per_phone_limit <=
     (SELECT count(*) FROM public.orders o WHERE o.voucher_id = v.id AND o.status <> 'cancelled' AND o.customer_phone = p_phone) THEN
    RAISE EXCEPTION 'Số điện thoại này đã dùng hết lượt của mã'; END IF;
  voucher_id := v.id;
  discount := private.calc_discount(v.discount_type, v.value, v.max_discount, p_subtotal);
END $$;

CREATE FUNCTION public.check_voucher(p_code text, p_phone text, p_subtotal bigint) RETURNS bigint
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
  SELECT discount FROM private.voucher_for(p_code, private.normalize_phone(p_phone), p_subtotal)
$$;

CREATE FUNCTION private.add_item(p_order uuid, p_variant uuid, p_device uuid, p_condition text,
                                 p_price bigint, p_qty int, p_gift boolean) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE promo record; v_disc bigint := 0; v_promo uuid;
BEGIN
  IF p_gift THEN v_disc := p_price;
  ELSE
    SELECT * INTO promo FROM private.best_promo(p_variant, p_device, p_condition, p_price);
    IF FOUND THEN v_disc := promo.discount; v_promo := promo.promotion_id; END IF;
  END IF;
  INSERT INTO public.order_items (order_id, variant_id, device_id, product_name, variant_name, list_price, discount, quantity, promotion_id, is_gift)
  SELECT p_order, v.id, p_device, x.name, private.variant_label(v.color, v.ram_gb, v.storage_gb), p_price, v_disc, p_qty, v_promo, p_gift
  FROM public.product_variants v JOIN public.products x ON x.id = v.product_id WHERE v.id = p_variant;
  RETURN (p_price - v_disc) * p_qty;
END $$;

-- p.items: [{"device_id": "..."}] cho máy cụ thể, [{"variant_id": "...", "quantity": 1}] cho hàng mới / phụ kiện.
-- Giá luôn do database tính, mọi giá gửi lên bị bỏ qua.
CREATE FUNCTION private.create_order(p jsonb, p_is_staff boolean) RETURNS public.orders
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  o public.orders; it record; d record; x record; vc record;
  v_phone text := private.normalize_phone(p ->> 'customer_phone');
  v_name text := nullif(btrim(p ->> 'customer_name'), '');
  v_token uuid := (p ->> 'client_token')::uuid;
  v_customer uuid; v_sub bigint := 0; v_manual bigint := 0; v_vdisc bigint := 0; v_vid uuid; v_got int;
BEGIN
  IF v_name IS NULL THEN RAISE EXCEPTION 'Cần nhập tên khách'; END IF;
  IF jsonb_typeof(p -> 'items') IS DISTINCT FROM 'array' OR jsonb_array_length(p -> 'items') NOT BETWEEN 1 AND 20 THEN
    RAISE EXCEPTION 'Giỏ hàng trống hoặc quá nhiều dòng'; END IF;

  -- xếp hàng theo SĐT: chặn bấm đúp và đếm đơn chờ chính xác
  PERFORM pg_advisory_xact_lock(hashtextextended('order:' || v_phone, 0));
  IF v_token IS NOT NULL THEN
    SELECT * INTO o FROM public.orders WHERE client_token = v_token;
    IF FOUND THEN
      IF o.customer_phone <> v_phone THEN RAISE EXCEPTION 'Mã phiên đặt hàng không hợp lệ'; END IF;
      RETURN o;
    END IF;
  END IF;
  IF NOT p_is_staff AND (SELECT count(*) FROM public.orders WHERE customer_phone = v_phone AND status = 'pending')
     >= private.setting_int('order_rules', 'max_pending_per_phone', 3) THEN
    RAISE EXCEPTION 'Bạn đang có nhiều đơn chờ xác nhận, vui lòng đợi shop gọi lại'; END IF;

  INSERT INTO public.customers (phone, name, email, address)
  VALUES (v_phone, v_name, nullif(p ->> 'customer_email', ''), nullif(p ->> 'shipping_address', ''))
  ON CONFLICT (phone) DO UPDATE SET phone = excluded.phone -- không ghi đè thông tin khách đã có
  RETURNING id INTO v_customer;

  INSERT INTO public.orders (client_token, channel, customer_id, customer_name, customer_phone, customer_email, fulfillment,
      store_id, recipient_name, recipient_phone, shipping_address, payment_method, shipping_fee, note, status, hold_expires_at)
  VALUES (v_token, CASE WHEN p_is_staff THEN coalesce(p ->> 'channel', 'store') ELSE 'web' END,
      v_customer, v_name, v_phone, nullif(p ->> 'customer_email', ''), p ->> 'fulfillment', (p ->> 'store_id')::uuid,
      coalesce(nullif(p ->> 'recipient_name', ''), v_name), coalesce(nullif(p ->> 'recipient_phone', ''), v_phone),
      p ->> 'shipping_address', p ->> 'payment_method',
      CASE WHEN p ->> 'fulfillment' = 'pickup' THEN 0
           WHEN p_is_staff AND p ->> 'shipping_fee' IS NOT NULL THEN (p ->> 'shipping_fee')::bigint
           ELSE private.setting_int('order_rules', 'shipping_fee', 0) END,
      p ->> 'note', CASE WHEN p_is_staff THEN 'confirmed' ELSE 'pending' END,
      now() + make_interval(hours => CASE WHEN p_is_staff THEN private.setting_int('order_rules', 'hold_confirmed_hours', 24)
                                         ELSE private.setting_int('order_rules', 'hold_pending_hours', 2) END))
  RETURNING * INTO o;

  -- khóa hàng theo thứ tự cố định để hai đơn không chờ lẫn nhau
  FOR it IN
    SELECT i.variant_id, i.device_id, coalesce(i.quantity, 1) AS quantity, p_is_staff AND coalesce(i.is_gift, false) AS is_gift
    FROM jsonb_to_recordset(p -> 'items') AS i(variant_id uuid, device_id uuid, quantity int, is_gift boolean)
    ORDER BY i.device_id NULLS LAST, i.variant_id
  LOOP
    IF it.quantity NOT BETWEEN 1 AND 10 THEN RAISE EXCEPTION 'Số lượng mỗi món từ 1 đến 10'; END IF;
    IF it.device_id IS NOT NULL THEN
      SELECT dv.id, dv.variant_id, dv.condition, dv.status, coalesce(dv.price, v.price) AS price, v.is_active AND pr.is_active AS active
      INTO d FROM public.devices dv JOIN public.product_variants v ON v.id = dv.variant_id
      JOIN public.products pr ON pr.id = v.product_id WHERE dv.id = it.device_id FOR UPDATE OF dv;
      IF NOT FOUND OR d.status <> 'available' OR NOT d.active THEN
        RAISE EXCEPTION 'Máy này vừa có người đặt hoặc không còn bán'; END IF;
      UPDATE public.devices SET status = 'reserved' WHERE id = d.id;
      v_sub := v_sub + private.add_item(o.id, d.variant_id, d.id, d.condition, d.price, 1, it.is_gift);
    ELSE
      SELECT v.id, v.price, pr.name, pr.tracking INTO x FROM public.product_variants v
      JOIN public.products pr ON pr.id = v.product_id WHERE v.id = it.variant_id AND v.is_active AND pr.is_active;
      IF NOT FOUND THEN RAISE EXCEPTION 'Sản phẩm không tồn tại hoặc đã ngừng bán'; END IF;
      IF x.tracking = 'serial' THEN
        v_got := 0;
        FOR d IN SELECT id, coalesce(price, x.price) AS price FROM public.devices
                 WHERE variant_id = x.id AND condition = 'new' AND status = 'available'
                 ORDER BY created_at, id LIMIT it.quantity FOR UPDATE SKIP LOCKED
        LOOP
          UPDATE public.devices SET status = 'reserved' WHERE id = d.id;
          v_sub := v_sub + private.add_item(o.id, x.id, d.id, 'new', d.price, 1, it.is_gift);
          v_got := v_got + 1;
        END LOOP;
        IF v_got < it.quantity THEN RAISE EXCEPTION '% không đủ hàng', x.name; END IF;
      ELSE
        UPDATE public.product_variants SET reserved = reserved + it.quantity
        WHERE id = x.id AND stock - reserved >= it.quantity;
        IF NOT FOUND THEN RAISE EXCEPTION '% không đủ hàng', x.name; END IF;
        v_sub := v_sub + private.add_item(o.id, x.id, NULL, 'new', x.price, it.quantity, it.is_gift);
      END IF;
    END IF;
  END LOOP;

  IF nullif(btrim(p ->> 'voucher_code'), '') IS NOT NULL THEN
    SELECT * INTO vc FROM private.voucher_for(p ->> 'voucher_code', v_phone, v_sub);
    v_vid := vc.voucher_id; v_vdisc := vc.discount;
  END IF;
  IF p_is_staff THEN v_manual := coalesce((p ->> 'manual_discount')::bigint, 0); END IF;
  IF v_manual < 0 OR v_vdisc + v_manual > v_sub THEN RAISE EXCEPTION 'Số tiền giảm không hợp lệ'; END IF;

  UPDATE public.orders SET subtotal = v_sub, voucher_id = v_vid, voucher_discount = v_vdisc, manual_discount = v_manual,
         voucher_code = CASE WHEN v_vid IS NOT NULL THEN upper(btrim(p ->> 'voucher_code')) END
  WHERE id = o.id RETURNING * INTO o;
  RETURN o;
END $$;

-- Khách đặt trên web (chỉ server Nuxt gọi, sau khi đã chống spam)
CREATE FUNCTION public.place_order(p jsonb) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE o public.orders;
BEGIN
  o := private.create_order(p, false);
  RETURN jsonb_build_object('id', o.id, 'code', o.code, 'total', o.total, 'status', o.status, 'hold_expires_at', o.hold_expires_at);
END $$;

-- Nhân viên tạo đơn tại shop / Zalo / Facebook
CREATE FUNCTION public.staff_create_order(p jsonb) RETURNS public.orders
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN PERFORM private.require_staff(); RETURN private.create_order(p, true); END $$;

CREATE FUNCTION private.lock_order(p_order uuid, p_allowed text[]) RETURNS public.orders
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE o public.orders;
BEGIN
  SELECT * INTO o FROM public.orders WHERE id = p_order FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Không tìm thấy đơn hàng'; END IF;
  IF o.status <> ALL (p_allowed) THEN RAISE EXCEPTION 'Đơn % đang ở trạng thái "%", không làm được bước này', o.code, o.status; END IF;
  RETURN o;
END $$;

CREATE FUNCTION private.order_paid(p_order uuid) RETURNS bigint
LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT coalesce(sum(CASE kind WHEN 'refund' THEN -amount ELSE amount END), 0)::bigint
  FROM public.payments WHERE order_id = p_order
$$;

CREATE FUNCTION public.confirm_order(p_order uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM private.require_staff();
  PERFORM private.lock_order(p_order, ARRAY['pending']);
  UPDATE public.orders SET status = 'confirmed', hold_expires_at = CASE WHEN private.order_paid(p_order) > 0 THEN NULL
    ELSE now() + make_interval(hours => private.setting_int('order_rules', 'hold_confirmed_hours', 24)) END
  WHERE id = p_order;
END $$;

CREATE FUNCTION public.ship_order(p_order uuid, p_carrier text DEFAULT NULL, p_tracking text DEFAULT NULL) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE o public.orders;
BEGIN
  PERFORM private.require_staff();
  o := private.lock_order(p_order, ARRAY['confirmed']);
  IF o.fulfillment <> 'delivery' THEN RAISE EXCEPTION 'Đơn này khách nhận tại shop'; END IF;
  UPDATE public.orders SET status = 'shipping', hold_expires_at = NULL, carrier = p_carrier, tracking_code = p_tracking
  WHERE id = p_order;
END $$;

CREATE FUNCTION public.complete_order(p_order uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE it record; v_today date := (now() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date;
BEGIN
  PERFORM private.require_staff();
  PERFORM private.lock_order(p_order, ARRAY['confirmed', 'shipping']);
  UPDATE public.devices SET status = 'sold', sold_at = now()
  WHERE id IN (SELECT device_id FROM public.order_items WHERE order_id = p_order);
  INSERT INTO public.warranties (order_item_id, device_id, type, start_date, end_date)
  SELECT i.id, d.id, d.warranty_type, v_today, (v_today + make_interval(months => d.warranty_months))::date
  FROM public.order_items i JOIN public.devices d ON d.id = i.device_id
  WHERE i.order_id = p_order AND d.warranty_months > 0;
  FOR it IN SELECT * FROM public.order_items WHERE order_id = p_order AND device_id IS NULL ORDER BY variant_id LOOP
    UPDATE public.product_variants SET stock = stock - it.quantity, reserved = reserved - it.quantity WHERE id = it.variant_id;
    INSERT INTO public.stock_movements (variant_id, quantity, reason, order_item_id, unit_cost)
    SELECT it.variant_id, -it.quantity, 'sale', it.id,
           (SELECT round(sum(quantity * unit_cost)::numeric / sum(quantity)) FROM public.stock_movements
            WHERE variant_id = it.variant_id AND reason = 'purchase'); -- giá nhập bình quân
  END LOOP;
  UPDATE public.orders SET status = 'completed', completed_at = now(), hold_expires_at = NULL WHERE id = p_order;
END $$;

CREATE FUNCTION private.cancel_order(o public.orders, p_reason text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE it record;
BEGIN
  -- hàng đã gửi đi thì phải kiểm tra lại trước khi bán tiếp
  UPDATE public.devices SET status = CASE WHEN o.status = 'shipping' THEN 'inspecting' ELSE 'available' END
  WHERE id IN (SELECT device_id FROM public.order_items WHERE order_id = o.id) AND status = 'reserved';
  FOR it IN SELECT variant_id, quantity FROM public.order_items WHERE order_id = o.id AND device_id IS NULL ORDER BY variant_id LOOP
    UPDATE public.product_variants SET reserved = reserved - it.quantity WHERE id = it.variant_id;
  END LOOP;
  UPDATE public.orders SET status = 'cancelled', cancel_reason = p_reason, hold_expires_at = NULL WHERE id = o.id;
END $$;

CREATE FUNCTION public.cancel_order(p_order uuid, p_reason text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM private.require_staff();
  PERFORM private.cancel_order(private.lock_order(p_order, ARRAY['pending', 'confirmed', 'shipping']), p_reason);
END $$;

-- Hủy đơn quá hạn giữ chỗ mà chưa cọc. Trả về số đơn đã hủy.
CREATE FUNCTION public.expire_orders() RETURNS int
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE o public.orders; n int := 0;
BEGIN
  FOR o IN SELECT * FROM public.orders WHERE status IN ('pending', 'confirmed') AND hold_expires_at < now()
           ORDER BY hold_expires_at LIMIT 200 FOR UPDATE SKIP LOCKED LOOP
    CONTINUE WHEN private.order_paid(o.id) > 0;
    PERFORM private.cancel_order(o, 'Hết hạn giữ chỗ');
    n := n + 1;
  END LOOP;
  RETURN n;
END $$;

-- Khách trả hàng: p_items trống = trả cả đơn. Tiền hoàn ghi riêng bằng add_payment(..., 'refund', ...)
CREATE FUNCTION public.return_items(p_order uuid, p_items uuid[] DEFAULT NULL) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE it record; n int := 0;
BEGIN
  PERFORM private.require_staff();
  PERFORM private.lock_order(p_order, ARRAY['completed']);
  FOR it IN SELECT * FROM public.order_items WHERE order_id = p_order AND returned_at IS NULL
            AND (p_items IS NULL OR id = ANY (p_items)) ORDER BY variant_id LOOP
    n := n + 1;
    UPDATE public.order_items SET returned_at = now() WHERE id = it.id;
    IF it.device_id IS NOT NULL THEN
      UPDATE public.devices SET status = 'inspecting', sold_at = NULL WHERE id = it.device_id;
      UPDATE public.warranties SET voided_at = now() WHERE order_item_id = it.id;
    ELSE
      UPDATE public.product_variants SET stock = stock + it.quantity WHERE id = it.variant_id;
      INSERT INTO public.stock_movements (variant_id, quantity, reason, order_item_id)
      VALUES (it.variant_id, it.quantity, 'return', it.id);
    END IF;
  END LOOP;
  IF n = 0 THEN RAISE EXCEPTION 'Không có món nào để trả'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.order_items WHERE order_id = p_order AND returned_at IS NULL) THEN
    UPDATE public.orders SET status = 'returned' WHERE id = p_order;
  END IF;
END $$;

-- Đổi sang máy khác cùng phiên bản trước khi giao (giá trên đơn giữ nguyên)
CREATE FUNCTION public.swap_order_device(p_item uuid, p_new_device uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE it public.order_items;
BEGIN
  PERFORM private.require_staff();
  PERFORM private.lock_order((SELECT order_id FROM public.order_items WHERE id = p_item), ARRAY['pending', 'confirmed']);
  SELECT * INTO it FROM public.order_items WHERE id = p_item;
  UPDATE public.devices n SET status = 'reserved' FROM public.devices c
  WHERE n.id = p_new_device AND n.status = 'available' AND c.id = it.device_id
    AND n.variant_id = c.variant_id AND n.condition = c.condition;
  IF NOT FOUND THEN RAISE EXCEPTION 'Máy thay thế phải cùng phiên bản và đang còn hàng'; END IF;
  UPDATE public.devices SET status = 'available' WHERE id = it.device_id;
  UPDATE public.order_items SET device_id = p_new_device WHERE id = p_item;
END $$;

CREATE FUNCTION public.add_payment(p_order uuid, p_kind text, p_method text, p_amount bigint, p_note text DEFAULT NULL) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE o public.orders; v_paid bigint;
BEGIN
  PERFORM private.require_staff();
  o := private.lock_order(p_order, ARRAY['pending', 'confirmed', 'shipping', 'completed', 'cancelled', 'returned']);
  v_paid := private.order_paid(p_order);
  IF p_kind = 'refund' THEN
    IF p_amount > v_paid THEN RAISE EXCEPTION 'Hoàn tiền nhiều hơn số đã thu'; END IF;
  ELSE
    IF o.status IN ('cancelled', 'returned') THEN RAISE EXCEPTION 'Đơn đã hủy hoặc đã trả, chỉ hoàn tiền được'; END IF;
    IF p_amount > o.total - v_paid THEN RAISE EXCEPTION 'Thu nhiều hơn số còn thiếu'; END IF;
    UPDATE public.orders SET hold_expires_at = NULL WHERE id = p_order; -- đã có tiền thì giữ hàng luôn
  END IF;
  INSERT INTO public.payments (order_id, kind, method, amount, note) VALUES (p_order, p_kind, p_method, p_amount, p_note);
END $$;

-- ============ THU MUA ============
CREATE FUNCTION public.submit_buyback(p jsonb) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.buyback_requests; v_phone text := private.normalize_phone(p ->> 'customer_phone');
BEGIN
  IF nullif(btrim(p ->> 'customer_name'), '') IS NULL THEN RAISE EXCEPTION 'Cần nhập tên khách'; END IF;
  INSERT INTO public.buyback_requests (customer_name, customer_phone, variant_id, device_description, declared_grade,
      declared_battery, declared_condition, expected_price, wanted_variant_id, note)
  VALUES (btrim(p ->> 'customer_name'), v_phone, (p ->> 'variant_id')::uuid, nullif(p ->> 'device_description', ''),
      p ->> 'declared_grade', (p ->> 'declared_battery')::int, coalesce(p -> 'declared_condition', '{}'),
      (p ->> 'expected_price')::bigint, (p ->> 'wanted_variant_id')::uuid, p ->> 'note')
  RETURNING * INTO r;
  RETURN jsonb_build_object('id', r.id, 'code', r.code);
END $$;

-- Chốt mua: tạo máy trong kho, giá chốt thành giá nhập. Có p_order thì trừ vào đơn (thu cũ đổi mới).
CREATE FUNCTION public.complete_buyback(p_request uuid, p_final_price bigint, p_device jsonb, p_order uuid DEFAULT NULL) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE r public.buyback_requests; o public.orders; v_device uuid; v_due bigint;
BEGIN
  PERFORM private.require_staff();
  IF p_order IS NOT NULL THEN o := private.lock_order(p_order, ARRAY['pending', 'confirmed']); END IF;
  SELECT * INTO r FROM public.buyback_requests WHERE id = p_request FOR UPDATE;
  IF NOT FOUND OR r.status IN ('purchased', 'rejected', 'cancelled') THEN RAISE EXCEPTION 'Yêu cầu thu mua không còn xử lý được'; END IF;
  IF p_final_price IS NULL THEN RAISE EXCEPTION 'Cần nhập giá chốt'; END IF;
  UPDATE public.buyback_requests SET status = 'purchased', final_price = p_final_price, order_id = p_order WHERE id = p_request;
  v_device := private.insert_device(jsonb_build_object('variant_id', r.variant_id) || p_device
    || jsonb_build_object('condition', 'used', 'cost_price', p_final_price, 'buyback_request_id', p_request, 'supplier_id', NULL));
  IF p_order IS NOT NULL THEN
    v_due := o.total - private.order_paid(p_order);
    IF least(p_final_price, v_due) > 0 THEN
      INSERT INTO public.payments (order_id, kind, method, amount, buyback_request_id, note)
      VALUES (p_order, 'payment', 'trade_in', least(p_final_price, v_due), p_request,
              CASE WHEN p_final_price > v_due THEN 'Shop trả lại khách ' || (p_final_price - v_due) || ' đồng' END);
      UPDATE public.orders SET hold_expires_at = NULL WHERE id = p_order;
    END IF;
  END IF;
  RETURN v_device;
END $$;

-- ============ KHÁCH TRA CỨU (chỉ server Nuxt gọi) ============
CREATE FUNCTION public.track_order(p_code text, p_phone text) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT jsonb_build_object('code', o.code, 'status', o.status, 'total', o.total, 'paid', private.order_paid(o.id),
    'carrier', o.carrier, 'tracking_code', o.tracking_code, 'created_at', o.created_at,
    'items', (SELECT jsonb_agg(jsonb_build_object('name', product_name, 'variant', variant_name, 'quantity', quantity,
                                                  'unit_price', unit_price)) FROM public.order_items WHERE order_id = o.id))
  FROM public.orders o WHERE o.code = upper(btrim(p_code)) AND o.customer_phone = private.normalize_phone(p_phone)
$$;

CREATE FUNCTION public.lookup_warranty(p_imei text, p_phone text)
RETURNS TABLE (product_name text, variant_name text, type text, start_date date, end_date date, is_valid boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT i.product_name, i.variant_name, w.type, w.start_date, w.end_date,
         w.voided_at IS NULL AND w.end_date >= (now() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date
  FROM public.device_private d
  JOIN public.warranties w ON w.device_id = d.device_id
  JOIN public.order_items i ON i.id = w.order_item_id
  JOIN public.orders o ON o.id = i.order_id
  WHERE btrim(p_imei) IN (d.imei, d.imei2, d.serial) AND o.customer_phone = private.normalize_phone(p_phone)
$$;

-- ============ VIEW ============
-- Phiên bản cho trang khách: giá sau sale và còn hàng hay không
CREATE VIEW public.v_variants WITH (security_invoker = true) AS
SELECT v.id AS variant_id, v.product_id, p.name AS product_name, p.slug, p.category_id, p.brand_id, p.tracking, p.thumbnail_url,
       v.sku, v.color, v.ram_gb, v.storage_gb, v.attributes,
       v.price AS list_price, v.price - coalesce(pr.discount, 0) AS sale_price, pr.name AS promotion_name, pr.ends_at AS promotion_ends_at,
       CASE p.tracking WHEN 'quantity' THEN v.stock - v.reserved ELSE n.new_count END AS available_qty,
       CASE p.tracking WHEN 'quantity' THEN v.stock - v.reserved ELSE n.new_count END > 0 AS in_stock,
       n.used_count, n.used_from_price
FROM public.product_variants v
JOIN public.products p ON p.id = v.product_id
LEFT JOIN LATERAL private.best_promo(v.id, NULL, 'new', v.price) pr ON true
CROSS JOIN LATERAL (
  SELECT count(*) FILTER (WHERE d.condition = 'new')::int AS new_count,
         count(*) FILTER (WHERE d.condition = 'used')::int AS used_count,
         min(d.price) FILTER (WHERE d.condition = 'used') AS used_from_price
  FROM public.devices d WHERE d.variant_id = v.id AND d.status = 'available') n
WHERE v.is_active AND p.is_active;

-- Từng máy cũ cho trang khách
CREATE VIEW public.v_used_devices WITH (security_invoker = true) AS
SELECT d.id AS device_id, d.code, d.variant_id, v.product_id, p.name AS product_name, p.slug, p.category_id, p.brand_id, p.thumbnail_url,
       v.color, v.ram_gb, v.storage_gb, d.grade, d.battery_percent, d.region, d.network, d.inspection, d.defect_note,
       d.included_accessories, d.warranty_type, d.warranty_months, d.store_id, d.status, d.created_at,
       d.price AS list_price, d.price - coalesce(pr.discount, 0) AS sale_price, pr.name AS promotion_name, pr.ends_at AS promotion_ends_at
FROM public.devices d
JOIN public.product_variants v ON v.id = d.variant_id
JOIN public.products p ON p.id = v.product_id
LEFT JOIN LATERAL private.best_promo(d.variant_id, d.id, 'used', d.price) pr ON true
WHERE d.condition = 'used' AND d.status IN ('available', 'reserved', 'sold') AND v.is_active AND p.is_active;

-- Số đã thu và còn thiếu của từng đơn
CREATE VIEW public.v_order_balance WITH (security_invoker = true) AS
SELECT o.id AS order_id, o.code, o.status, o.total, private.order_paid(o.id) AS paid, o.total - private.order_paid(o.id) AS due
FROM public.orders o;

-- Giá vốn và lãi dự kiến của máy trong kho (admin)
CREATE VIEW public.v_device_margin WITH (security_invoker = true) AS
SELECT d.id AS device_id, d.code, d.status, d.created_at, c.cost, x.price - coalesce(pr.discount, 0) AS sale_price,
       x.price - coalesce(pr.discount, 0) - c.cost AS margin,
       x.price - coalesce(pr.discount, 0) < c.cost AS below_cost
FROM public.devices d
JOIN public.product_variants v ON v.id = d.variant_id
CROSS JOIN LATERAL (SELECT coalesce(d.price, v.price) AS price) x
LEFT JOIN LATERAL private.best_promo(d.variant_id, d.id, d.condition, x.price) pr ON true
LEFT JOIN LATERAL (SELECT sum(amount)::bigint AS cost FROM public.device_costs WHERE device_id = d.id) c ON true
WHERE d.status IN ('inspecting', 'available', 'reserved') AND private.is_admin();

-- Lãi từng đơn đã hoàn thành (admin): không tính món đã trả, chưa trừ phí ship shop chịu.
-- has_missing_cost = true: có món chưa nhập giá vốn, số lãi đang cao hơn thực tế.
CREATE VIEW public.v_order_profit WITH (security_invoker = true) AS
SELECT o.id AS order_id, o.code, o.channel, o.created_by, o.completed_at, r.revenue, i.cost, r.revenue - i.cost AS profit, i.has_missing_cost
FROM public.orders o
CROSS JOIN LATERAL (
  SELECT coalesce(sum(coalesce(k.cost, 0)), 0)::bigint AS cost, bool_or(k.cost IS NULL) AS has_missing_cost,
         coalesce(sum(it.unit_price * it.quantity), 0) AS kept
  FROM public.order_items it
  CROSS JOIN LATERAL (SELECT CASE WHEN it.device_id IS NOT NULL
      THEN (SELECT sum(amount) FROM public.device_costs WHERE device_id = it.device_id)
      ELSE (SELECT -sum(quantity * unit_cost) FROM public.stock_movements WHERE order_item_id = it.id AND reason = 'sale') END AS cost) k
  WHERE it.order_id = o.id AND it.returned_at IS NULL) i
CROSS JOIN LATERAL (
  SELECT coalesce(round((o.subtotal - o.voucher_discount - o.manual_discount) * i.kept / nullif(o.subtotal, 0)), 0)::bigint AS revenue) r
WHERE o.status = 'completed' AND private.is_admin();

COMMIT;
