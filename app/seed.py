"""Create the tables and invented data once. Safe to run again: it skips if data exists."""
import time
from common import connect, emit, logger

log = logger("seed")
SCHEMA = """
CREATE TABLE IF NOT EXISTS customers (id serial PRIMARY KEY, name text, country text);
CREATE TABLE IF NOT EXISTS orders (id bigserial PRIMARY KEY, customer_id int, country text, amount numeric(12,2),
                                   status text, created_at timestamptz DEFAULT now());
CREATE TABLE IF NOT EXISTS payments (id bigserial PRIMARY KEY, order_id bigint, amount numeric(12,2), method text,
                                     created_at timestamptz DEFAULT now());
CREATE TABLE IF NOT EXISTS inventory (sku text, warehouse text, qty int, unit_value numeric(10,2));
CREATE INDEX IF NOT EXISTS orders_customer ON orders (customer_id, created_at);
"""
COUNTRIES = "ARRAY['IN','SG','AE','GB','DE','FR','US','AU','JP']"
DATA = f"""
INSERT INTO customers (name, country)
  SELECT 'Customer ' || g, ({COUNTRIES})[1 + (g % 9)] FROM generate_series(1, 20000) g;
INSERT INTO orders (customer_id, country, amount, status, created_at)
  SELECT 1 + (g % 20000), ({COUNTRIES})[1 + (g % 9)], round((random() * 50000)::numeric, 2),
         (ARRAY['open','paid','shipped','closed'])[1 + (g % 4)], now() - (g % 400) * interval '1 day'
  FROM generate_series(1, 600000) g;
INSERT INTO payments (order_id, amount, method, created_at)
  SELECT id, amount, (ARRAY['card','bank','wallet'])[1 + (id % 3)::int], created_at FROM orders;
INSERT INTO inventory (sku, warehouse, qty, unit_value)
  SELECT 'SKU-' || g, 'WH-' || (1 + g % 12), (random() * 500)::int, round((random() * 2000)::numeric, 2)
  FROM generate_series(1, 5000) g;
ANALYZE;
"""

for attempt in range(30):  # the database may still be starting
    try:
        with connect(app_name="refapp-seed") as c, c.cursor() as cur:
            cur.execute(SCHEMA)
            cur.execute("SELECT count(*) FROM customers")
            if cur.fetchone()[0] == 0:
                t0 = time.time()
                cur.execute(DATA)
                emit(log, "seeded", seconds=int(time.time() - t0))
            else:
                emit(log, "seed_skipped")
        break
    except Exception as e:
        emit(log, "seed_wait", error=str(e)[:200])
        time.sleep(20)
