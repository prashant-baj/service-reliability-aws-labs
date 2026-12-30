"""Core business app: staff process customer requests (orders, payments, inventory) during the day."""
import random, time
from flask import Flask, jsonify, request
from common import connect, emit, logger, param

app = Flask(__name__)
log = logger("web")


def db():
    return connect(app_name="refapp-web")


@app.get("/health")
def health():
    return "ok"


@app.get("/")
def home():
    return ("<h1>Core business application</h1><p>Customer requests: orders, payments, inventory.</p>"
            "<p>Try <a href='/orders'>/orders</a> or <a href='/inventory'>/inventory</a>.</p>")


@app.get("/orders")
def list_orders():
    t0 = time.time()
    customer = request.args.get("customer", str(random.randint(1, 20000)))
    with db() as c, c.cursor() as cur:
        if param("incident", "off") == "slow-queries" and random.random() < 0.2:
            cur.execute("SELECT pg_sleep(1.5)")
        cur.execute("SELECT id, country, amount, status, created_at FROM orders "
                    "WHERE customer_id = %s ORDER BY created_at DESC LIMIT 20", (customer,))
        rows = cur.fetchall()
    emit(log, "request", path="/orders", ms=int((time.time() - t0) * 1000), status=200)
    return jsonify([{"id": r[0], "country": r[1], "amount": float(r[2]), "status": r[3], "created": str(r[4])} for r in rows])


@app.post("/orders")
def create_order():
    t0 = time.time()
    body = request.get_json(silent=True) or {}
    customer = int(body.get("customer", random.randint(1, 20000)))
    amount = float(body.get("amount", round(random.uniform(100, 50000), 2)))
    with db() as c, c.cursor() as cur:
        cur.execute("INSERT INTO orders (customer_id, country, amount, status) "
                    "SELECT id, country, %s, 'open' FROM customers WHERE id = %s RETURNING id", (amount, customer))
        oid = cur.fetchone()[0]
        cur.execute("INSERT INTO payments (order_id, amount, method) VALUES (%s, %s, %s)",
                    (oid, amount, random.choice(["card", "bank", "wallet"])))
    emit(log, "request", path="POST /orders", ms=int((time.time() - t0) * 1000), status=201)
    return jsonify({"id": oid}), 201


@app.get("/inventory")
def inventory():
    t0 = time.time()
    with db() as c, c.cursor() as cur:
        cur.execute("SELECT warehouse, count(*), sum(qty) FROM inventory GROUP BY warehouse ORDER BY warehouse")
        rows = cur.fetchall()
    emit(log, "request", path="/inventory", ms=int((time.time() - t0) * 1000), status=200)
    return jsonify([{"warehouse": r[0], "skus": r[1], "units": int(r[2])} for r in rows])


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080, threaded=True)
