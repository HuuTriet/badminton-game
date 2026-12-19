import json
import urllib.request
import uuid

BASE = "http://127.0.0.1:8001"


def call(method: str, path: str, body=None, token: str = ""):
    data = None if body is None else json.dumps(body).encode("utf-8")
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    with urllib.request.urlopen(req, timeout=5) as r:
        return json.loads(r.read().decode("utf-8"))


h = call("GET", "/health")
assert h["postgres"] and h["redis"], h
print("[OK] /health ->", h)

cat = call("GET", "/v1/catalog")
assert len(cat["outfits"]) == 4 and len(cat["rackets"]) == 4 and len(cat["courts"]) == 3 and len(cat["modes"]) == 2
assert cat["outfits"][0]["id"] == "blaze_red"  # Sunny Yuna is #1 lead hero!
print("[OK] /v1/catalog -> 4 heroes (lead: Sunny Yuna), 4 rackets, 3 courts, 2 modes")

auth = call("POST", "/v1/auth/guest", {"device_id": f"bm-smoke-{uuid.uuid4().hex[:10]}", "display_name": "YunaTester"})
tok = auth["access_token"]
assert auth["profile"]["equipped"]["outfit_id"] == "blaze_red"
assert auth["profile"]["equipped"]["racket_id"] == "solar_flame"
print("[OK] /v1/auth/guest -> created player with Sunny Yuna + Solar Flame Pro")

p2 = call("POST", "/v1/locker/purchase", {"category": "rackets", "item_id": "phantom_carbon"}, tok)
assert p2["coins"] == 400 and p2["equipped"]["racket_id"] == "phantom_carbon"
print("[OK] /v1/locker/purchase -> transactional FOR UPDATE deducted 200 -> coins=400")

p3 = call("POST", "/v1/matches/report", {"mode_id": "1v1", "court_id": "indoor_maple", "score_team_a": 11, "score_team_b": 6, "won": True, "smashes": 5, "drops": 3, "duration_sec": 78}, tok)
assert p3["coins"] == 475 and p3["mmr"] == 1024
print("[OK] /v1/matches/report -> persisted match row, coins=475, mmr=1024")

print("[BADMINTON LIVE STACK SMOKE TEST] ALL PASSED")
