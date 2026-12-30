"""Night jobs: the month-end report and the backup export.

While the month-end switch is on, a 'night' runs every CYCLE_SECONDS:
- backup window 23:00 (default): backup export and report start together on the master -> they clash;
- any other window: the report runs first, the backup after it.
The report reads from /refapp/<group>/report-db-host (master, or the replica after session 2).
"""
import gzip, os, tempfile, threading, time
import boto3
from common import (BACKUP_RPO_SECONDS, CYCLE_SECONDS, GROUP, REGION, REPORT_TARGET_SECONDS, REPORTS_BUCKET,
                    connect, emit, logger, metric, param)

try:
    from opentelemetry import trace
    tracer = trace.get_tracer("refapp.jobs")
except Exception:  # tracing is optional
    tracer = None

rlog, blog = logger("report-job"), logger("backup")
s3 = boto3.client("s3", region_name=REGION)

REPORT_QUERIES = {
    "payments_by_country": """SELECT o.country, date_trunc('month', p.created_at) m, p.method, count(*), sum(p.amount)
                               FROM payments p JOIN orders o ON o.id = p.order_id GROUP BY 1, 2, 3 ORDER BY 1, 2, 3""",
    "open_orders_aging": """SELECT country, status, width_bucket(extract(day FROM now() - created_at), 0, 400, 20) b,
                                   count(*), avg(amount), percentile_cont(0.9) WITHIN GROUP (ORDER BY amount)
                            FROM orders GROUP BY 1, 2, 3""",
    "inventory_valuation": """SELECT i.warehouse, o.country, sum(i.qty * i.unit_value) / greatest(count(DISTINCT o.id), 1)
                              FROM inventory i JOIN orders o ON (o.id % 5000) = (substr(i.sku, 5)::int % 5000)
                              GROUP BY 1, 2""",
}


def span(name):
    return tracer.start_as_current_span(name) if tracer else _Null()


class _Null:
    def __enter__(self): return self
    def __exit__(self, *a): return False


def run_report():
    host = param("report-db-host", "", ttl=5) or None
    source = "replica" if host and "replica" in host else "master"
    t0 = time.time()
    emit(rlog, "report_start", source=source)
    with span("month-end-report"):
        with connect(host, "refapp-report") as c, c.cursor() as cur:
            cur.execute("SET work_mem = '4MB'")  # force sorts to disk: a heavy job, as in real life
            for name, sql in REPORT_QUERIES.items():
                q0 = time.time()
                if param("incident", "off", ttl=5) == "slow-queries":
                    cur.execute("SELECT pg_sleep(20)")
                cur.execute(sql)
                rows = cur.fetchall()
                emit(rlog, "query", query=name, query_ms=int((time.time() - q0) * 1000), rows=len(rows), status="ok", source=source)
        body = f"Month-end report for {GROUP}, generated {time.strftime('%Y-%m-%d %H:%M:%S')}\n"
        s3.put_object(Bucket=REPORTS_BUCKET, Key=f"reports/{time.strftime('%Y%m%d-%H%M')}.txt", Body=body.encode())
    d = time.time() - t0
    on_time = 1 if d <= REPORT_TARGET_SECONDS else 0
    metric("ReportDurationSeconds", d, "Seconds")
    metric("ReportCompletedOnTime", on_time)
    emit(rlog, "report_end", seconds=int(d), on_time=bool(on_time), target=REPORT_TARGET_SECONDS, source=source)


def run_backup():
    t0 = time.time()
    rounds = 2 if param("incident", "off", ttl=5) == "backup-overrun" else 1
    emit(blog, "backup_start", window=param("backup-window", "23:00", ttl=5), rounds=rounds)
    with span("nightly-backup-export"):
        for r in range(rounds):
            for table in ("orders", "payments"):
                with tempfile.NamedTemporaryFile(suffix=".csv.gz", delete=False) as tmp:
                    path = tmp.name
                with connect(app_name="refapp-backup") as c, c.cursor() as cur, gzip.open(path, "wb") as gz:
                    cur.copy_expert(f"COPY (SELECT * FROM {table} ORDER BY id) TO STDOUT WITH CSV", gz)
                s3.upload_file(path, REPORTS_BUCKET, f"backups/{time.strftime('%Y%m%d-%H%M')}-{table}-{r}.csv.gz")
                os.remove(path)
                emit(blog, "table_exported", table=table, round=r)
    d = time.time() - t0
    within = 1 if d <= BACKUP_RPO_SECONDS else 0
    metric("BackupDurationSeconds", d, "Seconds")
    metric("BackupWithinRPO", within)
    emit(blog, "backup_end", seconds=int(d), within_rpo=bool(within), rpo=BACKUP_RPO_SECONDS)


def safe(fn):
    try:
        fn()
    except Exception as e:
        emit(rlog if fn is run_report else blog, "job_failed", job=fn.__name__, error=str(e)[:300])


def night():
    clash = param("backup-window", "23:00", ttl=5) == "23:00"
    emit(rlog, "night_start", clash=clash)
    if clash:
        b = threading.Thread(target=safe, args=(run_backup,)); b.start()
        safe(run_report); b.join()
    else:
        safe(run_report); safe(run_backup)


last = 0
while True:
    if param("month-end", "off") == "on" and time.time() - last >= CYCLE_SECONDS:
        last = time.time()
        night()
    time.sleep(30)
