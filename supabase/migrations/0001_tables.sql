-- THAIVUMOBILE 1/4: BẢNG DỮ LIỆU (30 bảng)
-- Tiền lưu bằng số nguyên VNĐ (bigint).
BEGIN;

CREATE SCHEMA IF NOT EXISTS private; -- hàm nội bộ, không lộ ra API

CREATE SEQUENCE public.device_code_seq;
CREATE SEQUENCE public.order_code_seq;
CREATE SEQUENCE public.buyback_code_seq;

CREATE FUNCTION private.make_code(prefix text, n bigint) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = '' AS
$$ SELECT prefix || CASE WHEN n < 1000000 THEN lpad(n::text, 6, '0') ELSE n::text END $$;

-- ============ HỆ THỐNG ============
CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email text,
  full_name text,
  phone text,
  role text NOT NULL DEFAULT 'customer' CHECK (role IN ('admin', 'staff', 'customer')),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.stores (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  address text NOT NULL,
  phone text,
  map_url text,
  opening_hours text,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.settings (
  key text PRIMARY KEY,
  value jsonb NOT NULL,
  description text,
  is_public boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.post_categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  slug text NOT NULL UNIQUE,
  description text,
  parent_id uuid REFERENCES public.post_categories(id) ON DELETE SET NULL,
  sort_order int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.posts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  slug text NOT NULL UNIQUE,
  excerpt text,
  content text NOT NULL,
  thumbnail_url text,
  category_id uuid REFERENCES public.post_categories(id) ON DELETE SET NULL,
  is_published boolean NOT NULL DEFAULT false,
  published_at timestamptz,
  seo_title text,
  seo_description text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- ============ SẢN PHẨM ============
CREATE TABLE public.brands (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL UNIQUE,
  slug text NOT NULL UNIQUE,
  logo_url text,
  sort_order int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  slug text NOT NULL UNIQUE,
  parent_id uuid REFERENCES public.categories(id) ON DELETE RESTRICT,
  sort_order int NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  show_on_homepage boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (parent_id IS DISTINCT FROM id)
);

CREATE TABLE public.products (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  slug text NOT NULL UNIQUE,
  brand_id uuid REFERENCES public.brands(id) ON DELETE RESTRICT,
  category_id uuid NOT NULL REFERENCES public.categories(id) ON DELETE RESTRICT,
  -- serial: quản lý từng máy theo IMEI; quantity: phụ kiện, chỉ đếm số lượng
  tracking text NOT NULL DEFAULT 'serial' CHECK (tracking IN ('serial', 'quantity')),
  description text,
  specifications jsonb NOT NULL DEFAULT '{}',
  thumbnail_url text,
  is_active boolean NOT NULL DEFAULT true,
  seo_title text,
  seo_description text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.products (category_id);
CREATE INDEX ON public.products (brand_id);

CREATE TABLE public.product_variants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id uuid NOT NULL REFERENCES public.products(id) ON DELETE RESTRICT,
  sku text NOT NULL UNIQUE,
  color text,
  ram_gb int CHECK (ram_gb > 0),
  storage_gb int CHECK (storage_gb > 0),
  attributes jsonb NOT NULL DEFAULT '{}',        -- chip, Wi-Fi/4G, kích thước màn...
  price bigint NOT NULL CHECK (price >= 0),      -- giá hàng mới
  stock int NOT NULL DEFAULT 0,                  -- chỉ dùng cho phụ kiện
  reserved int NOT NULL DEFAULT 0,               -- đang giữ cho đơn chưa hoàn thành
  low_stock_threshold int NOT NULL DEFAULT 3,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (reserved >= 0 AND stock >= reserved)
);
CREATE INDEX ON public.product_variants (product_id);

CREATE TABLE public.product_images (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id uuid NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  color text,
  image_url text NOT NULL,
  alt_text text,
  sort_order int NOT NULL DEFAULT 0
);
CREATE INDEX ON public.product_images (product_id);

-- ============ KHÁCH, THU MUA ============
CREATE TABLE public.customers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  phone text NOT NULL UNIQUE CHECK (phone ~ '^0[0-9]{9,10}$'),
  name text NOT NULL,
  email text,
  address text,
  note text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.buyback_prices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  variant_id uuid NOT NULL REFERENCES public.product_variants(id) ON DELETE CASCADE,
  grade text NOT NULL CHECK (grade IN ('99', 'A', 'B', 'C')),
  min_price bigint NOT NULL CHECK (min_price >= 0),
  max_price bigint NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (variant_id, grade),
  CHECK (max_price >= min_price)
);

CREATE TABLE public.buyback_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL UNIQUE DEFAULT private.make_code('TM-', nextval('public.buyback_code_seq')),
  customer_name text NOT NULL,
  customer_phone text NOT NULL,
  variant_id uuid REFERENCES public.product_variants(id) ON DELETE RESTRICT,
  device_description text,                       -- khi máy không có trong danh sách
  declared_grade text CHECK (declared_grade IN ('99', 'A', 'B', 'C')),
  declared_battery int CHECK (declared_battery BETWEEN 1 AND 100),
  declared_condition jsonb NOT NULL DEFAULT '{}',
  expected_price bigint CHECK (expected_price >= 0),
  quoted_price bigint CHECK (quoted_price >= 0),
  final_price bigint CHECK (final_price >= 0),
  wanted_variant_id uuid REFERENCES public.product_variants(id) ON DELETE SET NULL, -- máy muốn đổi lên
  order_id uuid,                                 -- đơn được trừ tiền máy cũ
  status text NOT NULL DEFAULT 'new'
    CHECK (status IN ('new', 'quoted', 'scheduled', 'purchased', 'rejected', 'cancelled')),
  appointment_at timestamptz,
  note text,
  staff_note text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (variant_id IS NOT NULL OR device_description IS NOT NULL),
  CHECK (status <> 'purchased' OR final_price IS NOT NULL)
);
CREATE INDEX ON public.buyback_requests (status, created_at DESC);
CREATE INDEX ON public.buyback_requests (customer_phone);

CREATE TABLE public.buyback_images (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES public.buyback_requests(id) ON DELETE CASCADE,
  storage_path text NOT NULL,                    -- file trong bucket riêng tư "buyback"
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.buyback_images (request_id);

-- ============ KHO ============
CREATE TABLE public.suppliers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  phone text,
  address text,
  note text,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Từng máy cụ thể. Khách đọc được bảng này: KHÔNG thêm IMEI, giá nhập vào đây.
CREATE TABLE public.devices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL UNIQUE DEFAULT private.make_code('M', nextval('public.device_code_seq')),
  variant_id uuid NOT NULL REFERENCES public.product_variants(id) ON DELETE RESTRICT,
  store_id uuid REFERENCES public.stores(id) ON DELETE RESTRICT,
  condition text NOT NULL CHECK (condition IN ('new', 'used')),
  grade text CHECK (grade IN ('99', 'A', 'B', 'C')),
  battery_percent int CHECK (battery_percent BETWEEN 1 AND 100),
  region text,                                   -- VN/A, LL/A, J/A...
  network text NOT NULL DEFAULT 'unlocked' CHECK (network IN ('unlocked', 'locked')),
  account_cleared boolean NOT NULL DEFAULT false, -- đã thoát iCloud / tài khoản Google
  inspection jsonb NOT NULL DEFAULT '{}',        -- {"screen":"zin","camera":"tốt","face_id":"tốt",...}
  defect_note text,
  included_accessories text,
  price bigint CHECK (price >= 0),               -- máy mới để trống = lấy giá phiên bản
  warranty_type text NOT NULL DEFAULT 'shop' CHECK (warranty_type IN ('shop', 'manufacturer')),
  warranty_months int NOT NULL DEFAULT 6 CHECK (warranty_months >= 0),
  status text NOT NULL DEFAULT 'inspecting'
    CHECK (status IN ('inspecting', 'available', 'reserved', 'sold', 'broken', 'supplier_returned')),
  sold_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  -- máy cũ phải đủ loại, giá và đã thoát tài khoản mới được bán
  CHECK (condition = 'new' OR status NOT IN ('available', 'reserved', 'sold')
         OR (grade IS NOT NULL AND price IS NOT NULL AND account_cleared))
);
CREATE INDEX ON public.devices (variant_id, status);
CREATE INDEX ON public.devices (status, created_at DESC);

CREATE TABLE public.device_private (
  device_id uuid PRIMARY KEY REFERENCES public.devices(id) ON DELETE CASCADE,
  imei text CHECK (imei ~ '^[0-9]{15}$'),
  imei2 text CHECK (imei2 ~ '^[0-9]{15}$'),
  serial text CHECK (serial <> ''),
  supplier_id uuid REFERENCES public.suppliers(id) ON DELETE RESTRICT,
  buyback_request_id uuid UNIQUE REFERENCES public.buyback_requests(id) ON DELETE RESTRICT,
  in_stock boolean NOT NULL DEFAULT true,        -- trigger tự cập nhật theo devices.status
  note text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (imei IS NOT NULL OR serial IS NOT NULL),
  CHECK (imei2 IS NULL OR imei2 <> imei)
);
-- Chỉ cấm trùng giữa các máy đang trong kho, để mua lại được máy từng bán ra
CREATE UNIQUE INDEX device_private_imei_uq ON public.device_private (imei) WHERE in_stock;
CREATE UNIQUE INDEX device_private_serial_uq ON public.device_private (serial) WHERE in_stock;
CREATE INDEX ON public.device_private (imei);
CREATE INDEX ON public.device_private (imei2);
CREATE INDEX ON public.device_private (serial);

CREATE TABLE public.device_images (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  device_id uuid NOT NULL REFERENCES public.devices(id) ON DELETE CASCADE,
  image_url text NOT NULL,
  sort_order int NOT NULL DEFAULT 0
);
CREATE INDEX ON public.device_images (device_id);

-- Giá vốn = tổng các dòng: tiền mua máy + sửa chữa + linh kiện. Chỉ admin xem.
CREATE TABLE public.device_costs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  device_id uuid NOT NULL REFERENCES public.devices(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('purchase', 'repair', 'other')),
  amount bigint NOT NULL CHECK (amount >= 0),
  note text,
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.device_costs (device_id);
CREATE UNIQUE INDEX device_costs_one_purchase ON public.device_costs (device_id) WHERE kind = 'purchase';

-- ============ ƯU ĐÃI ============
CREATE TABLE public.promotions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  discount_type text NOT NULL CHECK (discount_type IN ('percent', 'amount')),
  value bigint NOT NULL CHECK (value > 0),
  max_discount bigint CHECK (max_discount > 0),
  applies_to text NOT NULL DEFAULT 'all' CHECK (applies_to IN ('all', 'new', 'used')),
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (ends_at > starts_at),
  CHECK (discount_type <> 'percent' OR value <= 100)
);

CREATE TABLE public.promotion_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  promotion_id uuid NOT NULL REFERENCES public.promotions(id) ON DELETE CASCADE,
  category_id uuid REFERENCES public.categories(id) ON DELETE CASCADE, -- gồm cả danh mục con
  product_id uuid REFERENCES public.products(id) ON DELETE CASCADE,
  variant_id uuid REFERENCES public.product_variants(id) ON DELETE CASCADE,
  device_id uuid REFERENCES public.devices(id) ON DELETE CASCADE,
  CHECK (num_nonnulls(category_id, product_id, variant_id, device_id) = 1)
);
CREATE INDEX ON public.promotion_items (promotion_id);

CREATE TABLE public.vouchers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL UNIQUE CHECK (code = upper(code) AND code ~ '^[A-Z0-9_-]{3,30}$'),
  discount_type text NOT NULL CHECK (discount_type IN ('percent', 'amount')),
  value bigint NOT NULL CHECK (value > 0),
  max_discount bigint CHECK (max_discount > 0),
  min_order bigint NOT NULL DEFAULT 0 CHECK (min_order >= 0),
  usage_limit int CHECK (usage_limit > 0),       -- trống = không giới hạn
  per_phone_limit int DEFAULT 1 CHECK (per_phone_limit > 0),
  starts_at timestamptz NOT NULL DEFAULT now(),
  ends_at timestamptz NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (ends_at > starts_at),
  CHECK (discount_type <> 'percent' OR value <= 100)
);

-- ============ BÁN HÀNG ============
CREATE TABLE public.orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL UNIQUE DEFAULT private.make_code('TV-', nextval('public.order_code_seq')),
  client_token uuid UNIQUE,                      -- chống bấm đặt hàng hai lần
  channel text NOT NULL CHECK (channel IN ('web', 'store', 'zalo', 'facebook', 'phone')),
  customer_id uuid NOT NULL REFERENCES public.customers(id) ON DELETE RESTRICT,
  customer_name text NOT NULL,
  customer_phone text NOT NULL,
  customer_email text,
  fulfillment text NOT NULL CHECK (fulfillment IN ('pickup', 'delivery')),
  store_id uuid REFERENCES public.stores(id) ON DELETE RESTRICT,
  recipient_name text,
  recipient_phone text,
  shipping_address text,
  carrier text,
  tracking_code text,
  payment_method text NOT NULL CHECK (payment_method IN ('cod', 'bank_transfer', 'cash', 'card')),
  subtotal bigint NOT NULL DEFAULT 0 CHECK (subtotal >= 0), -- đã trừ sale
  voucher_id uuid REFERENCES public.vouchers(id) ON DELETE RESTRICT,
  voucher_code text,
  voucher_discount bigint NOT NULL DEFAULT 0 CHECK (voucher_discount >= 0),
  manual_discount bigint NOT NULL DEFAULT 0 CHECK (manual_discount >= 0),
  shipping_fee bigint NOT NULL DEFAULT 0 CHECK (shipping_fee >= 0),
  total bigint GENERATED ALWAYS AS (subtotal - voucher_discount - manual_discount + shipping_fee) STORED,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'confirmed', 'shipping', 'completed', 'cancelled', 'returned')),
  hold_expires_at timestamptz,                   -- trống = giữ không thời hạn
  cancel_reason text,
  note text,
  created_by uuid DEFAULT auth.uid(),
  completed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (voucher_discount + manual_discount <= subtotal),
  CHECK (fulfillment = 'pickup' OR nullif(btrim(shipping_address), '') IS NOT NULL)
);
CREATE INDEX ON public.orders (status, created_at DESC);
CREATE INDEX ON public.orders (customer_phone);
CREATE INDEX ON public.orders (customer_id);
CREATE INDEX ON public.orders (voucher_id);
CREATE INDEX ON public.orders (hold_expires_at) WHERE status IN ('pending', 'confirmed');

ALTER TABLE public.buyback_requests
  ADD FOREIGN KEY (order_id) REFERENCES public.orders(id) ON DELETE RESTRICT;

CREATE TABLE public.order_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE RESTRICT,
  variant_id uuid NOT NULL REFERENCES public.product_variants(id) ON DELETE RESTRICT,
  device_id uuid REFERENCES public.devices(id) ON DELETE RESTRICT,
  product_name text NOT NULL,                    -- tên và giá lưu lại lúc mua
  variant_name text NOT NULL,
  list_price bigint NOT NULL CHECK (list_price >= 0),
  discount bigint NOT NULL DEFAULT 0 CHECK (discount >= 0),
  unit_price bigint GENERATED ALWAYS AS (list_price - discount) STORED,
  quantity int NOT NULL DEFAULT 1 CHECK (quantity > 0),
  promotion_id uuid REFERENCES public.promotions(id) ON DELETE SET NULL,
  is_gift boolean NOT NULL DEFAULT false,
  returned_at timestamptz,
  CHECK (discount <= list_price),
  CHECK (device_id IS NULL OR quantity = 1)
);
CREATE INDEX ON public.order_items (order_id);
CREATE INDEX ON public.order_items (device_id);
CREATE INDEX ON public.order_items (variant_id);

CREATE TABLE public.payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE RESTRICT,
  kind text NOT NULL CHECK (kind IN ('deposit', 'payment', 'refund')),
  method text NOT NULL CHECK (method IN ('cash', 'bank_transfer', 'cod', 'card', 'trade_in')),
  amount bigint NOT NULL CHECK (amount > 0),
  buyback_request_id uuid UNIQUE REFERENCES public.buyback_requests(id) ON DELETE RESTRICT,
  note text,
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((method = 'trade_in') = (buyback_request_id IS NOT NULL))
);
CREATE INDEX ON public.payments (order_id);

CREATE TABLE public.order_logs (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  from_status text,
  to_status text NOT NULL,
  note text,
  actor_id uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.order_logs (order_id);

-- Mọi lần nhập / bán / trả / chỉnh số lượng phụ kiện. Chỉ admin xem (có giá nhập).
CREATE TABLE public.stock_movements (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  variant_id uuid NOT NULL REFERENCES public.product_variants(id) ON DELETE RESTRICT,
  quantity int NOT NULL CHECK (quantity <> 0),   -- dương: vào kho, âm: ra kho
  reason text NOT NULL CHECK (reason IN ('purchase', 'sale', 'return', 'adjust')),
  unit_cost bigint CHECK (unit_cost >= 0),
  supplier_id uuid REFERENCES public.suppliers(id) ON DELETE RESTRICT,
  order_item_id uuid REFERENCES public.order_items(id) ON DELETE RESTRICT,
  note text,
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.stock_movements (variant_id, created_at);
CREATE INDEX ON public.stock_movements (order_item_id);

CREATE TABLE public.warranties (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_item_id uuid NOT NULL UNIQUE REFERENCES public.order_items(id) ON DELETE RESTRICT,
  device_id uuid NOT NULL REFERENCES public.devices(id) ON DELETE RESTRICT,
  type text NOT NULL CHECK (type IN ('shop', 'manufacturer')),
  start_date date NOT NULL,
  end_date date NOT NULL CHECK (end_date >= start_date),
  voided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.warranties (device_id);

CREATE TABLE public.warranty_claims (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  warranty_id uuid NOT NULL REFERENCES public.warranties(id) ON DELETE RESTRICT,
  issue text NOT NULL,
  resolution text,
  status text NOT NULL DEFAULT 'received'
    CHECK (status IN ('received', 'processing', 'done', 'rejected')),
  created_by uuid DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.warranty_claims (warranty_id);

CREATE TABLE public.audit_logs (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  table_name text NOT NULL,
  record_id text NOT NULL,
  action text NOT NULL,
  old_data jsonb,
  new_data jsonb,
  actor_id uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON public.audit_logs (table_name, record_id);
CREATE INDEX ON public.audit_logs (created_at DESC);

COMMIT;
