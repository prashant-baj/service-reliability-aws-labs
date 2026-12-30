"""Simulated staff traffic through the load balancer. Rate follows /refapp/<group>/load: low, normal or peak."""
import random, threading, time
import requests
from common import ALB_DNS, emit, logger, param

log = logger("loadgen")
RATE = {"low": 1, "normal": 5, "peak": 20, "off": 0}
BASE = f"http://{ALB_DNS}"


def hit():
    try:
        r = random.random()
        if r < 0.6:
            resp = requests.get(f"{BASE}/orders", params={"customer": random.randint(1, 20000)}, timeout=10)
        elif r < 0.85:
            resp = requests.post(f"{BASE}/orders", json={}, timeout=10)
        else:
            resp = requests.get(f"{BASE}/inventory", timeout=10)
        if resp.status_code >= 500:
            emit(log, "error", status=resp.status_code)
    except Exception as e:
        emit(log, "error", error=str(e)[:120])


while True:
    rps = RATE.get(param("load", "normal"), 5)
    for _ in range(rps):
        threading.Thread(target=hit, daemon=True).start()
    time.sleep(1)
