"""Shared helpers: settings, lab switches, database connections, metrics and JSON logs."""
import json, logging, os, time
import boto3, psycopg2

GROUP = os.environ.get("REFAPP_GROUP", "G1")
REGION = os.environ.get("AWS_REGION", "ap-south-1")
DB_HOST = os.environ.get("DB_HOST", "localhost")
DB_SECRET_ARN = os.environ.get("DB_SECRET_ARN", "")
REPORTS_BUCKET = os.environ.get("REPORTS_BUCKET", "")
ALB_DNS = os.environ.get("ALB_DNS", "localhost")

# Lab timings, scaled down so a "night" fits inside a lab: the report must finish within
# REPORT_TARGET_SECONDS (stands for "by 6 am"), the backup within BACKUP_RPO_SECONDS (the 4-hour RPO).
REPORT_TARGET_SECONDS = int(os.environ.get("REPORT_TARGET_SECONDS", "240"))
BACKUP_RPO_SECONDS = int(os.environ.get("BACKUP_RPO_SECONDS", "300"))
CYCLE_SECONDS = int(os.environ.get("CYCLE_SECONDS", "600"))

_ssm = boto3.client("ssm", region_name=REGION)
_cw = boto3.client("cloudwatch", region_name=REGION)
_cache = {}


def param(name, default="", ttl=30):
    """Read a lab switch such as /refapp/G1/month-end, cached for ttl seconds."""
    key = f"/refapp/{GROUP}/{name}"
    hit = _cache.get(key)
    if hit and time.time() - hit[1] < ttl:
        return hit[0]
    try:
        value = _ssm.get_parameter(Name=key)["Parameter"]["Value"].strip()
    except Exception:
        value = hit[0] if hit else default
    _cache[key] = (value, time.time())
    return value


_creds = None


def connect(host=None, app_name="refapp"):
    global _creds
    if _creds is None:
        sm = boto3.client("secretsmanager", region_name=REGION)
        _creds = json.loads(sm.get_secret_value(SecretId=DB_SECRET_ARN)["SecretString"])
    return psycopg2.connect(host=host or DB_HOST, dbname="refapp", user=_creds["username"],
                            password=_creds["password"], sslmode="require", connect_timeout=5,
                            application_name=app_name)


def metric(name, value, unit="None"):
    try:
        _cw.put_metric_data(Namespace="RefApp", MetricData=[{
            "MetricName": name, "Value": value, "Unit": unit,
            "Dimensions": [{"Name": "Group", "Value": GROUP}]}])
    except Exception as e:  # metrics must never stop the app
        logging.getLogger("refapp").warning("metric failed: %s", e)


def logger(name):
    """JSON lines to /var/log/refapp/<name>.log; the CloudWatch agent ships them."""
    os.makedirs("/var/log/refapp", exist_ok=True)
    log = logging.getLogger(name)
    if not log.handlers:
        h = logging.FileHandler(f"/var/log/refapp/{name}.log")
        h.setFormatter(logging.Formatter("%(message)s"))
        log.addHandler(h)
        log.setLevel(logging.INFO)
    return log


def emit(log, event, **fields):
    log.info(json.dumps({"ts": time.strftime("%Y-%m-%dT%H:%M:%S"), "group": GROUP, "event": event, **fields}))
