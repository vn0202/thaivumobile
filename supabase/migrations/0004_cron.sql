-- THAIVUMOBILE 4/4: 5 phút một lần, tự hủy đơn quá hạn giữ chỗ và mở bán lại hàng
CREATE EXTENSION IF NOT EXISTS pg_cron;
SELECT cron.schedule('expire-orders', '*/5 * * * *', 'SELECT public.expire_orders()');
