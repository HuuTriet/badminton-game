# Badminton Mobile 2.5D — Architecture & Operations

- **Engine**: Godot 4.8 (`GL Compatibility / GLES3`, landscape mobile + desktop).
- **Gameplay Style**: 2.5D Side-View Arcade Badminton (`Badminton League` perspective) with Chibi Anime-Toon cel shading + thick black ink outlines (`chibi_toon.gdshader`, `ink_outline.gdshader`), exponential aerodynamic shuttlecock drag (`ShuttleSolver`), 4 unique heroes (lead starter: **Sunny Yuna** `#11` with `⚡ SOLAR METEOR`), 4 unlockable rackets, 3 arenas, `1v1 Đơn`, `2v2 Đôi`, and `Practice` mode.
- **Isolated Docker Compose Stack** (zero port conflict with `D:\volleyball-game`):
  - `badminton-postgres` (`postgres:16-alpine`) — host `:5434` -> `:5432`
  - `badminton-redis` (`redis:7-alpine`) — host `:6380` -> `:6379`
  - `badminton-api` (`FastAPI + psycopg3 + JWT`) — host `:8001` -> `:8000` (`http://localhost:8001/docs`)
  - `badminton-game-server` (`Godot 4.8 Linux headless ENet 60Hz`) — host UDP `:7778`
  - `badminton-adminer` — host `:8090` -> `:8080`
