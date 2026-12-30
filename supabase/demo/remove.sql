-- Xóa hàng mẫu của add.sql cùng các đơn, phiếu thu mua và bảo hành thử trên hàng mẫu.
-- Chỉ động vào SKU bắt đầu bằng DEMO-. Gặp đơn vừa có hàng mẫu vừa có hàng thật thì dừng lại, không xóa gì.
BEGIN;
CREATE TEMP TABLE rv ON COMMIT DROP AS SELECT id, product_id FROM public.product_variants WHERE sku LIKE 'DEMO-%';
CREATE TEMP TABLE ro ON COMMIT DROP AS SELECT DISTINCT order_id AS id FROM public.order_items WHERE variant_id IN (SELECT id FROM rv);
CREATE TEMP TABLE rd ON COMMIT DROP AS SELECT id FROM public.devices WHERE variant_id IN (SELECT id FROM rv);
CREATE TEMP TABLE rb ON COMMIT DROP AS SELECT id FROM public.buyback_requests WHERE variant_id IN (SELECT id FROM rv);
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM public.order_items WHERE order_id IN (SELECT id FROM ro) AND variant_id NOT IN (SELECT id FROM rv))
    THEN RAISE EXCEPTION 'Có đơn chứa cả hàng thật và hàng mẫu, cần xem lại trước khi xóa'; END IF;
  IF EXISTS (SELECT 1 FROM public.product_variants WHERE product_id IN (SELECT product_id FROM rv) AND id NOT IN (SELECT id FROM rv))
    THEN RAISE EXCEPTION 'Có phiên bản thật nằm trong sản phẩm mẫu, cần xem lại trước khi xóa'; END IF;
  IF EXISTS (SELECT 1 FROM public.payments WHERE (order_id IN (SELECT id FROM ro)) <> (buyback_request_id IN (SELECT id FROM rb)))
     OR EXISTS (SELECT 1 FROM public.device_private WHERE buyback_request_id IN (SELECT id FROM rb) AND device_id NOT IN (SELECT id FROM rd))
    THEN RAISE EXCEPTION 'Có phiếu thu máy cũ dính tới cả hàng thật và hàng mẫu, cần xem lại trước khi xóa'; END IF;
END $$;
DELETE FROM public.warranty_claims WHERE warranty_id IN (SELECT id FROM public.warranties WHERE device_id IN (SELECT id FROM rd));
DELETE FROM public.warranties WHERE device_id IN (SELECT id FROM rd);
DELETE FROM public.payments WHERE order_id IN (SELECT id FROM ro);
DELETE FROM public.stock_movements WHERE variant_id IN (SELECT id FROM rv);
DELETE FROM public.order_items WHERE order_id IN (SELECT id FROM ro);
UPDATE public.buyback_requests SET order_id = NULL WHERE order_id IN (SELECT id FROM ro);
DELETE FROM public.orders WHERE id IN (SELECT id FROM ro);
DELETE FROM public.devices WHERE id IN (SELECT id FROM rd);
DELETE FROM public.buyback_requests WHERE id IN (SELECT id FROM rb);
DELETE FROM public.promotions WHERE name = 'DEMO Sale thử';
DELETE FROM public.vouchers WHERE code = 'DEMO100';
DELETE FROM public.product_variants WHERE id IN (SELECT id FROM rv);
DELETE FROM public.products WHERE id IN (SELECT product_id FROM rv);
COMMIT;
