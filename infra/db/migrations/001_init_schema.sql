-- 001_init_schema.sql
-- Badminton Mobile — Relational PostgreSQL 16 Schema

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE TABLE IF NOT EXISTS catalog_outfits (
    id              VARCHAR(64) PRIMARY KEY,
    display_name    VARCHAR(64) NOT NULL,
    rarity          VARCHAR(24) NOT NULL CHECK (rarity IN ('starter', 'common', 'rare', 'epic', 'legendary')),
    price_coins     INTEGER NOT NULL CHECK (price_coins >= 0),
    model_path      TEXT NOT NULL,
    preview_texture TEXT NOT NULL,
    sort_order      SMALLINT NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS catalog_rackets (
    id              VARCHAR(64) PRIMARY KEY,
    display_name    VARCHAR(64) NOT NULL,
    rarity          VARCHAR(24) NOT NULL CHECK (rarity IN ('starter', 'common', 'rare', 'epic', 'legendary')),
    price_coins     INTEGER NOT NULL CHECK (price_coins >= 0),
    model_path      TEXT NOT NULL,
    preview_texture TEXT NOT NULL,
    frame_color     VARCHAR(16) NOT NULL,
    accent_color    VARCHAR(16) NOT NULL,
    trail_color     VARCHAR(16) NOT NULL,
    sort_order      SMALLINT NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS catalog_courts (
    id              VARCHAR(64) PRIMARY KEY,
    display_name    VARCHAR(64) NOT NULL,
    rarity          VARCHAR(24) NOT NULL CHECK (rarity IN ('starter', 'common', 'rare', 'epic', 'legendary')),
    price_coins     INTEGER NOT NULL CHECK (price_coins >= 0),
    floor_material  TEXT NOT NULL,
    net_material    TEXT NOT NULL,
    preview_texture TEXT NOT NULL,
    surround_color  VARCHAR(16) NOT NULL,
    line_color      VARCHAR(16) NOT NULL,
    ambient_energy  REAL NOT NULL DEFAULT 0.44,
    sun_energy      REAL NOT NULL DEFAULT 0.86,
    sort_order      SMALLINT NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS catalog_modes (
    id                VARCHAR(16) PRIMARY KEY CHECK (id IN ('1v1', '2v2')),
    display_name      VARCHAR(64) NOT NULL,
    players_per_team  SMALLINT NOT NULL CHECK (players_per_team BETWEEN 1 AND 2),
    court_half_length REAL NOT NULL,
    court_half_width  REAL NOT NULL,
    points_to_win     SMALLINT NOT NULL DEFAULT 11,
    win_by_margin     SMALLINT NOT NULL DEFAULT 2,
    win_coins         INTEGER NOT NULL DEFAULT 60,
    win_xp            INTEGER NOT NULL DEFAULT 80,
    sort_order        SMALLINT NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS players (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    device_id       VARCHAR(128) UNIQUE NOT NULL,
    display_name    VARCHAR(32) NOT NULL DEFAULT 'YunaPlayer',
    level           INTEGER NOT NULL DEFAULT 1 CHECK (level >= 1),
    xp              INTEGER NOT NULL DEFAULT 0 CHECK (xp >= 0),
    coins           INTEGER NOT NULL DEFAULT 600 CHECK (coins >= 0),
    mmr_1v1         INTEGER NOT NULL DEFAULT 1000 CHECK (mmr_1v1 >= 0),
    mmr_2v2         INTEGER NOT NULL DEFAULT 1000 CHECK (mmr_2v2 >= 0),
    matches_played  INTEGER NOT NULL DEFAULT 0,
    wins            INTEGER NOT NULL DEFAULT 0,
    losses          INTEGER NOT NULL DEFAULT 0,
    smashes_landed  INTEGER NOT NULL DEFAULT 0,
    drops_landed    INTEGER NOT NULL DEFAULT 0,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS player_loadouts (
    player_id       UUID PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
    outfit_id       VARCHAR(64) NOT NULL REFERENCES catalog_outfits(id),
    racket_id       VARCHAR(64) NOT NULL REFERENCES catalog_rackets(id),
    court_id        VARCHAR(64) NOT NULL REFERENCES catalog_courts(id),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS player_inventory (
    player_id       UUID NOT NULL REFERENCES players(id) ON DELETE CASCADE,
    item_type       VARCHAR(16) NOT NULL CHECK (item_type IN ('outfits', 'rackets', 'courts')),
    item_id         VARCHAR(64) NOT NULL,
    acquired_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (player_id, item_type, item_id)
);

CREATE TABLE IF NOT EXISTS matches (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    mode_id         VARCHAR(16) NOT NULL REFERENCES catalog_modes(id),
    court_id        VARCHAR(64) NOT NULL REFERENCES catalog_courts(id),
    score_team_a    SMALLINT NOT NULL CHECK (score_team_a >= 0),
    score_team_b    SMALLINT NOT NULL CHECK (score_team_b >= 0),
    winner_team     SMALLINT NOT NULL CHECK (winner_team IN (0, 1)),
    duration_sec    INTEGER NOT NULL DEFAULT 0,
    played_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS match_participants (
    match_id        UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
    player_id       UUID NOT NULL REFERENCES players(id) ON DELETE CASCADE,
    team            SMALLINT NOT NULL CHECK (team IN (0, 1)),
    smashes         SMALLINT NOT NULL DEFAULT 0,
    drops           SMALLINT NOT NULL DEFAULT 0,
    mmr_delta       SMALLINT NOT NULL DEFAULT 0,
    PRIMARY KEY (match_id, player_id)
);

CREATE INDEX IF NOT EXISTS idx_bm_players_mmr_1v1 ON players (mmr_1v1 DESC);
CREATE INDEX IF NOT EXISTS idx_bm_players_mmr_2v2 ON players (mmr_2v2 DESC);
CREATE INDEX IF NOT EXISTS idx_bm_matches_played_at ON matches (played_at DESC);
