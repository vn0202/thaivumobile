#!/usr/bin/env bash
# Chạy toàn bộ migration và kiểm thử trên một Postgres tạm. Cần Postgres 15+.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=${PG_BIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}
DIR=$(mktemp -d /var/tmp/thaivu.XXXXXX); PORT=${PORT:-5498}
as_pg() { if [ "$(id -u)" = 0 ]; then su postgres -c "$1"; else bash -c "$1"; fi; }
[ "$(id -u)" = 0 ] && chown postgres "$DIR"
cleanup() { as_pg "$BIN/pg_ctl -D $DIR/d -m immediate stop" >/dev/null 2>&1 || true; rm -rf "$DIR"; }
trap cleanup EXIT
as_pg "$BIN/initdb -D $DIR/d -U postgres -A trust -E UTF8 --locale=C.UTF-8" >/dev/null 2>&1
as_pg "$BIN/pg_ctl -D $DIR/d -o '-p $PORT -k $DIR' -l $DIR/log -w start" >/dev/null
P="psql -X -q -h $DIR -p $PORT -U postgres -v ON_ERROR_STOP=1"
$P -f tests/supabase_stub.sql
# bỏ 0004_cron.sql: pg_cron chỉ có trên Supabase
for f in supabase/migrations/000[1235]*.sql; do $P -f "$f"; done
$P -f supabase/seed.sql; $P -f supabase/seed.sql
$P -f tests/scenarios.sql | grep -E '^✓|đạt$'

# Hai chục khách đặt cùng một chiếc máy + 20 người mua phụ kiện còn 2 cái
$P <<'SQL'
UPDATE product_variants SET stock = 2, reserved = 0 WHERE sku = 'OP';
UPDATE devices SET status = 'available', account_cleared = true, price = 6000000 WHERE id = (SELECT id FROM t.v WHERE k = 'used2');
SQL
USED=$($P -At -c "SELECT id FROM t.v WHERE k='used2'"); OP=$($P -At -c "SELECT id FROM t.v WHERE k='OP'")
for i in $(seq 10 29); do for item in "\"device_id\":\"$USED\"" "\"variant_id\":\"$OP\""; do
  $P -c "SELECT place_order('{\"customer_name\":\"K\",\"customer_phone\":\"09000000$i\",\"fulfillment\":\"pickup\",\"payment_method\":\"cash\",\"items\":[{$item}]}')" >/dev/null 2>>"$DIR/err" &
done; done; wait
R=$($P -At -c "SELECT (SELECT count(*) FROM order_items i JOIN orders o ON o.id=i.order_id WHERE o.customer_phone LIKE '09000000%' AND device_id='$USED') || '/' || (SELECT reserved FROM product_variants WHERE id='$OP')")
[ "$R" = "1/2" ] || { echo "FAIL đặt cùng lúc: $R"; exit 1; }
grep -qi deadlock "$DIR/err" && { echo "FAIL: deadlock"; exit 1; }
echo "✓ 40 lượt đặt cùng lúc: máy cũ chỉ 1 đơn, phụ kiện đúng 2 đơn, không kẹt khóa"
