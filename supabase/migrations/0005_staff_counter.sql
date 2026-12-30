-- THAIVUMOBILE 5: việc tại quầy cho nhân viên
-- Tạo phiếu thu mua cho khách đến shop, chụp ảnh máy, xem trước mã giảm giá.
BEGIN;

CREATE FUNCTION public.staff_create_buyback(p jsonb) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN PERFORM private.require_staff(); RETURN public.submit_buyback(p); END $$;

CREATE FUNCTION public.staff_check_voucher(p_code text, p_phone text, p_subtotal bigint) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN PERFORM private.require_staff(); RETURN public.check_voucher(p_code, p_phone, p_subtotal); END $$;

REVOKE ALL ON FUNCTION public.staff_create_buyback(jsonb), public.staff_check_voucher(text, text, bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.staff_create_buyback(jsonb), public.staff_check_voucher(text, text, bigint) TO authenticated;

GRANT INSERT (request_id, storage_path), DELETE ON public.buyback_images TO authenticated;
CREATE POLICY staff_write ON public.buyback_images FOR ALL TO authenticated
  USING ((SELECT private.is_staff())) WITH CHECK ((SELECT private.is_staff()));

COMMIT;
