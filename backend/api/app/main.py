"""Badminton Mobile Backend API — FastAPI + PostgreSQL 16 (psycopg3 pool) + Redis 7 + JWT."""
from contextlib import asynccontextmanager
from datetime import datetime, timedelta, timezone
import json
import os
from typing import Literal

from fastapi import Depends, FastAPI, Header, HTTPException, Query
import jwt
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool
from pydantic import BaseModel, Field
import redis

DB_URL = os.getenv("BADMINTON_DATABASE_URL", "postgresql://badminton:badminton_dev_pass@localhost:5434/badminton_db")
REDIS_URL = os.getenv("BADMINTON_REDIS_URL", "redis://localhost:6380/0")
JWT_SECRET = os.getenv("BADMINTON_JWT_SECRET", "change-me-in-prod-badminton-mobile-secret")

_pool: ConnectionPool | None = None
_redis: redis.Redis | None = None


@asynccontextmanager
async def lifespan(_app: FastAPI):
    global _pool, _redis
    _pool = ConnectionPool(conninfo=DB_URL, min_size=2, max_size=12, kwargs={"row_factory": dict_row})
    _redis = redis.Redis.from_url(REDIS_URL, decode_responses=True)
    try:
        yield
    finally:
        if _pool:
            _pool.close()
        if _redis:
            _redis.close()


app = FastAPI(title="Badminton Mobile API", version="1.0.0", lifespan=lifespan)


class GuestAuthRequest(BaseModel):
    device_id: str = Field(min_length=4, max_length=128)
    display_name: str = Field(default="YunaPlayer", min_length=1, max_length=32)


class LockerActionRequest(BaseModel):
    category: Literal["outfits", "rackets", "courts"]
    item_id: str = Field(min_length=1, max_length=64)


class MatchReportRequest(BaseModel):
    mode_id: Literal["1v1", "2v2"]
    court_id: str = Field(min_length=1, max_length=64)
    score_team_a: int = Field(ge=0, le=50)
    score_team_b: int = Field(ge=0, le=50)
    won: bool
    smashes: int = Field(default=0, ge=0, le=200)
    drops: int = Field(default=0, ge=0, le=200)
    duration_sec: int = Field(default=60, ge=1, le=7200)


def _create_token(player_id: str, device_id: str) -> str:
    payload = {"sub": player_id, "dev": device_id, "exp": datetime.now(timezone.utc) + timedelta(days=30)}
    return jwt.encode(payload, JWT_SECRET, algorithm="HS256")


def _get_current_player(authorization: str = Header(default="")) -> str:
    if not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Missing Bearer token")
    try:
        data = jwt.decode(authorization[7:], JWT_SECRET, algorithms=["HS256"])
        return str(data["sub"])
    except Exception:
        raise HTTPException(status_code=401, detail="Invalid token")


def _fetch_profile(conn, player_id: str) -> dict:
    with conn.cursor() as cur:
        cur.execute("SELECT * FROM players WHERE id = %s", (player_id,))
        p = cur.fetchone()
        if not p:
            raise HTTPException(status_code=404, detail="Player not found")
        cur.execute("SELECT outfit_id, racket_id, court_id FROM player_loadouts WHERE player_id = %s", (player_id,))
        lo = cur.fetchone() or {"outfit_id": "blaze_red", "racket_id": "solar_flame", "court_id": "indoor_maple"}
        cur.execute("SELECT item_type, item_id FROM player_inventory WHERE player_id = %s", (player_id,))
        unlocked = {"outfits": [], "rackets": [], "courts": []}
        for row in cur.fetchall():
            if row["item_type"] in unlocked:
                unlocked[row["item_type"]].append(row["item_id"])
    return {
        "player_id": str(p["id"]),
        "display_name": p["display_name"],
        "level": p["level"],
        "xp": p["xp"],
        "coins": p["coins"],
        "mmr": p["mmr_1v1"],
        "stats": {
            "matches_played": p["matches_played"],
            "wins": p["wins"],
            "losses": p["losses"],
            "smashes": p["smashes_landed"],
            "drops": p["drops_landed"],
        },
        "equipped": lo,
        "unlocked": unlocked,
    }


@app.get("/health")
def health() -> dict:
    with _pool.connection() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT 1 AS ok")
            pg_ok = cur.fetchone()["ok"] == 1
    rd_ok = bool(_redis.ping())
    return {"status": "ok" if (pg_ok and rd_ok) else "degraded", "postgres": pg_ok, "redis": rd_ok}


@app.get("/v1/catalog")
def get_catalog() -> dict:
    key = "badminton:catalog:v1"
    cached = _redis.get(key)
    if cached:
        return json.loads(cached)
    with _pool.connection() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM catalog_outfits ORDER BY sort_order")
            outfits = cur.fetchall()
            cur.execute("SELECT * FROM catalog_rackets ORDER BY sort_order")
            rackets = cur.fetchall()
            cur.execute("SELECT * FROM catalog_courts ORDER BY sort_order")
            courts = cur.fetchall()
            cur.execute("SELECT * FROM catalog_modes ORDER BY sort_order")
            modes = cur.fetchall()
    data = {"outfits": outfits, "rackets": rackets, "courts": courts, "modes": modes}
    _redis.setex(key, 300, json.dumps(data))
    return data


@app.post("/v1/auth/guest")
def auth_guest(req: GuestAuthRequest) -> dict:
    with _pool.connection() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT id FROM players WHERE device_id = %s", (req.device_id,))
            row = cur.fetchone()
            if row:
                pid = str(row["id"])
            else:
                cur.execute(
                    "INSERT INTO players (device_id, display_name) VALUES (%s, %s) RETURNING id",
                    (req.device_id, req.display_name),
                )
                pid = str(cur.fetchone()["id"])
                cur.execute(
                    "INSERT INTO player_loadouts (player_id, outfit_id, racket_id, court_id) VALUES (%s, 'blaze_red', 'solar_flame', 'indoor_maple')",
                    (pid,),
                )
                for itype, iid in [
                    ("outfits", "blaze_red"), ("outfits", "striker_blue"),
                    ("rackets", "solar_flame"), ("rackets", "aero_swift"),
                    ("courts", "indoor_maple"), ("courts", "sunset_beach"),
                ]:
                    cur.execute(
                        "INSERT INTO player_inventory (player_id, item_type, item_id) VALUES (%s, %s, %s) ON CONFLICT DO NOTHING",
                        (pid, itype, iid),
                    )
        conn.commit()
        profile = _fetch_profile(conn, pid)
    return {"access_token": _create_token(pid, req.device_id), "token_type": "bearer", "profile": profile}


@app.post("/v1/locker/purchase")
def purchase_item(req: LockerActionRequest, player_id: str = Depends(_get_current_player)) -> dict:
    table_map = {"outfits": "catalog_outfits", "rackets": "catalog_rackets", "courts": "catalog_courts"}
    col_map = {"outfits": "outfit_id", "rackets": "racket_id", "courts": "court_id"}
    tbl = table_map[req.category]
    col = col_map[req.category]
    with _pool.connection() as conn:
        with conn.cursor() as cur:
            cur.execute(f"SELECT price_coins FROM {tbl} WHERE id = %s", (req.item_id,))
            item = cur.fetchone()
            if not item:
                raise HTTPException(status_code=404, detail="Item not found")
            price = int(item["price_coins"])
            cur.execute("SELECT coins FROM players WHERE id = %s FOR UPDATE", (player_id,))
            p = cur.fetchone()
            if not p or int(p["coins"]) < price:
                raise HTTPException(status_code=400, detail="Insufficient coins")
            cur.execute(
                "INSERT INTO player_inventory (player_id, item_type, item_id) VALUES (%s, %s, %s) ON CONFLICT DO NOTHING",
                (player_id, req.category, req.item_id),
            )
            if cur.rowcount > 0 and price > 0:
                cur.execute("UPDATE players SET coins = coins - %s, updated_at = NOW() WHERE id = %s", (price, player_id))
            cur.execute(f"UPDATE player_loadouts SET {col} = %s, updated_at = NOW() WHERE player_id = %s", (req.item_id, player_id))
        conn.commit()
        return _fetch_profile(conn, player_id)


@app.post("/v1/locker/equip")
def equip_item(req: LockerActionRequest, player_id: str = Depends(_get_current_player)) -> dict:
    col_map = {"outfits": "outfit_id", "rackets": "racket_id", "courts": "court_id"}
    col = col_map[req.category]
    with _pool.connection() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT 1 FROM player_inventory WHERE player_id = %s AND item_type = %s AND item_id = %s",
                (player_id, req.category, req.item_id),
            )
            if not cur.fetchone():
                raise HTTPException(status_code=403, detail="Item not owned")
            cur.execute(f"UPDATE player_loadouts SET {col} = %s, updated_at = NOW() WHERE player_id = %s", (req.item_id, player_id))
        conn.commit()
        return _fetch_profile(conn, player_id)


@app.post("/v1/matches/report")
def report_match(req: MatchReportRequest, player_id: str = Depends(_get_current_player)) -> dict:
    coins_gain = 75 if req.won else 25
    xp_gain = 95 if req.won else 35
    mmr_delta = 24 if req.won else -14
    mmr_col = "mmr_1v1" if req.mode_id == "1v1" else "mmr_2v2"
    with _pool.connection() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "INSERT INTO matches (mode_id, court_id, score_team_a, score_team_b, winner_team, duration_sec) VALUES (%s,%s,%s,%s,%s,%s) RETURNING id",
                (req.mode_id, req.court_id, req.score_team_a, req.score_team_b, 0 if req.won else 1, req.duration_sec),
            )
            mid = cur.fetchone()["id"]
            cur.execute(
                "INSERT INTO match_participants (match_id, player_id, team, smashes, drops, mmr_delta) VALUES (%s,%s,0,%s,%s,%s)",
                (mid, player_id, req.smashes, req.drops, mmr_delta),
            )
            cur.execute(
                f"""
                UPDATE players
                SET coins = coins + %s,
                    xp = xp + %s,
                    level = 1 + ((xp + %s) / 200),
                    {mmr_col} = GREATEST(0, {mmr_col} + %s),
                    matches_played = matches_played + 1,
                    wins = wins + %s,
                    losses = losses + %s,
                    smashes_landed = smashes_landed + %s,
                    drops_landed = drops_landed + %s,
                    updated_at = NOW()
                WHERE id = %s
                """,
                (coins_gain, xp_gain, xp_gain, mmr_delta, 1 if req.won else 0, 0 if req.won else 1, req.smashes, req.drops, player_id),
            )
        conn.commit()
        _redis.delete(f"badminton:lb:{req.mode_id}")
        return _fetch_profile(conn, player_id)


@app.get("/v1/leaderboard")
def get_leaderboard(mode_id: Literal["1v1", "2v2"] = Query(default="1v1"), limit: int = Query(default=20, ge=1, le=100)) -> dict:
    mmr_col = "mmr_1v1" if mode_id == "1v1" else "mmr_2v2"
    with _pool.connection() as conn:
        with conn.cursor() as cur:
            cur.execute(f"SELECT display_name, level, {mmr_col} AS mmr, wins, losses FROM players ORDER BY {mmr_col} DESC LIMIT %s", (limit,))
            rows = cur.fetchall()
    return {"mode_id": mode_id, "entries": rows}
